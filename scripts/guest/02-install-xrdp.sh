#!/usr/bin/env bash
# xrdp für den erweiterten Sitzungsmodus von Hyper-V installieren und dabei das Backend
# von Xorg (seit Februar 2025 mit Regression) auf TigerVNC umstellen.
# Konfiguriert den hv_sock-Listener, damit die "Erweiterte Sitzung" von vmconnect funktioniert.
# Idempotent.

set -euo pipefail

if [[ $EUID -eq 0 ]]; then
    echo "Bitte mit dem normalen Benutzerkonto ausführen, nicht als root. Das Skript verwendet sudo, wo nötig." >&2
    exit 1
fi

echo "==> xrdp + TigerVNC-Backend installieren"
sudo apt-get update
sudo apt-get install -y xrdp tigervnc-standalone-server tigervnc-xorg-extension

echo "==> Vorhandene xrdp-Konfigurationen sichern (.bak)"
for f in /etc/xrdp/xrdp.ini /etc/xrdp/sesman.ini; do
    if [[ -f "$f" && ! -f "${f}.bak" ]]; then
        sudo cp -p "$f" "${f}.bak"
    fi
done

echo "==> hv_sock-Listener in xrdp.ini ergänzen (damit der erweiterte Sitzungsmodus funktioniert)"
if ! grep -q 'vsock://' /etc/xrdp/xrdp.ini; then
    sudo sed -i 's|^port=3389$|port=3389 vsock://-1:3389|' /etc/xrdp/xrdp.ini
fi

echo "==> Sitzungseintrag [Xorg] aus xrdp.ini entfernen (das seit Februar 2025 fehlerhafte Backend)"
# Den Block [Xorg] (samt nachfolgender Leerzeile) aus xrdp.ini entfernen, falls vorhanden.
sudo python3 - <<'PY'
import re, pathlib
p = pathlib.Path('/etc/xrdp/xrdp.ini')
text = p.read_text()
# Einen Block [Xorg] ... entfernen, der direkt vor dem nächsten [Abschnitt] oder am Dateiende endet.
new = re.sub(r'(?ms)^\[Xorg\].*?(?=^\[|\Z)', '', text)
if new != text:
    p.write_text(new)
    print("  Block [Xorg] entfernt")
else:
    print("  Block [Xorg] bereits nicht vorhanden")
PY

echo "==> Parameter für [Xvnc] (TigerVNC) in sesman.ini für eine brauchbare Bildrate anpassen"
sudo python3 - <<'PY'
import re, pathlib
p = pathlib.Path('/etc/xrdp/sesman.ini')
text = p.read_text()
# Den Abschnitt [Xvnc] suchen und sicherstellen, dass unsere Tuning-Parameter vorhanden sind.
m = re.search(r'(?ms)^\[Xvnc\].*?(?=^\[|\Z)', text)
if not m:
    raise SystemExit("Abschnitt [Xvnc] in sesman.ini nicht gefunden -- Abbruch")
section = m.group(0)
extra_params = [
    "param=-CompareFB",
    "param=1",
    "param=-ZlibLevel",
    "param=0",
    "param=-geometry",
    "param=1920x1080",
]
to_add = [p for p in extra_params if p not in section]
if to_add:
    section_new = section.rstrip() + "\n" + "\n".join(to_add) + "\n\n"
    text = text[:m.start()] + section_new + text[m.end():]
    p.write_text(text)
    print(f"  {len(to_add)} Parameterzeile(n) zu [Xvnc] hinzugefügt")
else:
    print("  Parameter in [Xvnc] bereits angepasst")
PY

echo "==> Fuse-Mount umbenennen (vermeidet Merkwürdigkeiten mit 'thinclient_drives')"
sudo sed -i 's|^FuseMountName=thinclient_drives|FuseMountName=shared-drives|' /etc/xrdp/sesman.ini || true

echo "==> GNOME-Sitzung (ubuntu) über /etc/xrdp/startubuntu.sh erzwingen"
sudo tee /etc/xrdp/startubuntu.sh >/dev/null <<'EOF'
#!/bin/sh
export GNOME_SHELL_SESSION_MODE=ubuntu
export XDG_CURRENT_DESKTOP=ubuntu:GNOME
exec /etc/xrdp/startwm.sh
EOF
sudo chmod a+x /etc/xrdp/startubuntu.sh
sudo sed -i 's|startwm|startubuntu|g' /etc/xrdp/sesman.ini

# Zeilen mit vorangestelltem "-" überspringt PAM stillschweigend, wenn das Modul fehlt
# (z. B. pam_kwallet5 ohne KDE oder pam_lastlog, das neuere PAM-Versionen nicht mehr mitliefern).
echo "==> PAM-Abschnitt installieren, damit der GNOME-Schlüsselbund bei der xrdp-Anmeldung entsperrt wird (keine Abfrage pro Sitzung)"
sudo tee /etc/pam.d/xrdp-sesman >/dev/null <<'EOT'
#%PAM-1.0
auth     required  pam_env.so readenv=1
auth     required  pam_env.so readenv=1 envfile=/etc/default/locale
@include common-auth
-auth    optional  pam_gnome_keyring.so
-auth    optional  pam_kwallet5.so
@include common-account
@include common-password
session    required     pam_limits.so
session    required     pam_loginuid.so
-session   optional     pam_lastlog.so quiet
@include common-session
-session optional  pam_gnome_keyring.so auto_start
-session optional  pam_kwallet5.so auto_start
EOT

echo "==> vmw_vsock_vmci_transport auf die Blacklist setzen (vermeidet bekannte Anmeldeverzögerung)"
echo "blacklist vmw_vsock_vmci_transport" | \
    sudo tee /etc/modprobe.d/blacklist-vmw_vsock_vmci_transport.conf >/dev/null

echo "==> xrdp/xorgxrdp/tigervnc fixieren, um überraschende Regressionen bei apt upgrade zu vermeiden"
sudo apt-mark hold xrdp xorgxrdp tigervnc-standalone-server tigervnc-xorg-extension || true

echo "==> xrdp aktivieren und neu starten"
sudo systemctl enable --now xrdp
sudo systemctl restart xrdp

cat <<'EOM'

xrdp ist mit TigerVNC-Backend konfiguriert. Wichtiger nächster Schritt:

    sudo poweroff

Danach die VM vom Host aus wieder starten (nicht nur neu starten). Hyper-V handelt den
hv_sock-Kanal beim Start aus; ein vollständiges Aus- und Einschalten ist daher der sauberste
Weg, den erweiterten Sitzungsmodus zu aktivieren.

Sobald sie wieder läuft:
  - Vom Host:   Hyper-V-Manager -> Verbinden -> in der Symbolleiste auf "Erweiterte Sitzung" klicken.
  - Aus dem LAN: mstsc / Microsoft Remote Desktop / Remmina auf <LAN-IP-der-VM>:3389

Für den Sandbox-Einsatz:
  - In vmconnect unter "Optionen einblenden -> Lokale Ressourcen" die Laufwerke ABWÄHLEN.
  - Um Laufwerks-/Zwischenablage-Umleitung auf RDP-Seite komplett zu deaktivieren:
        sudo sed -i 's/^allow_channels=true/allow_channels=false/' /etc/xrdp/xrdp.ini
        sudo systemctl restart xrdp
EOM
