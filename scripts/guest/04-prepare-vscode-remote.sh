#!/usr/bin/env bash
# Die VM als komfortables Ziel für VS Code Remote-SSH vorbereiten.
# Härtet sshd (kein root; Passwortanmeldung aus, sobald ein Schlüssel hinterlegt ist), legt ~/projects an und
# gibt den SSH-Konfigurationsausschnitt aus, der auf jedem Client-Rechner ergänzt wird.
# Idempotent.

set -euo pipefail

if [[ $EUID -eq 0 ]]; then
    echo "Bitte mit dem normalen Benutzerkonto ausführen, nicht als root. Das Skript verwendet sudo, wo nötig." >&2
    exit 1
fi

echo "==> Sicherstellen, dass openssh-server installiert ist und läuft"
sudo apt-get update
sudo apt-get install -y openssh-server
sudo systemctl enable --now ssh

echo "==> Sicherstellen, dass ~/.ssh existiert und authorized_keys eingerichtet ist"
mkdir -p "$HOME/.ssh"
chmod 700 "$HOME/.ssh"
touch "$HOME/.ssh/authorized_keys"
chmod 600 "$HOME/.ssh/authorized_keys"

# Die Passwortanmeldung erst abschalten, wenn mindestens ein öffentlicher Schlüssel hinterlegt ist.
# Sonst könnte ssh-copy-id den Schlüssel nicht mehr übertragen, und man wäre per SSH ausgesperrt.
if grep -qE '^(ssh-|ecdsa-|sk-)' "$HOME/.ssh/authorized_keys"; then
    PASSWORD_AUTH=no
else
    PASSWORD_AUTH=yes
fi

# Eigene Drop-in-Datei statt sed auf sshd_config: Unter Ubuntu 24.04 bindet sshd_config
# /etc/ssh/sshd_config.d/*.conf ganz am Anfang ein, und bei sshd gilt der erste Wert.
# Eine Datei wie 50-cloud-init.conf mit "PasswordAuthentication yes" würde Änderungen weiter
# unten in sshd_config daher stillschweigend aushebeln. 00-… wird zuerst gelesen und gewinnt.
HARDEN_CONF=/etc/ssh/sshd_config.d/00-sandbox-hardening.conf
echo "==> sshd härten über $HARDEN_CONF (PasswordAuthentication $PASSWORD_AUTH)"
sudo install -d -m 0755 /etc/ssh/sshd_config.d
sudo tee "$HARDEN_CONF" >/dev/null <<EOF
# Verwaltet von scripts/guest/04-prepare-vscode-remote.sh -- wird bei jedem Lauf überschrieben.
PermitRootLogin no
PubkeyAuthentication yes
PasswordAuthentication $PASSWORD_AUTH
KbdInteractiveAuthentication no
PermitEmptyPasswords no
# Keepalive, damit VS Code Remote-SSH kurze WLAN-Aussetzer übersteht
ClientAliveInterval 30
ClientAliveCountMax 6
EOF
sudo chmod 0644 "$HARDEN_CONF"

# Konfiguration prüfen, bevor sshd neu startet -- ein Syntaxfehler würde sonst den Zugang kappen.
sudo sshd -t
sudo systemctl restart ssh

echo "==> Wirksame sshd-Einstellungen:"
sudo sshd -T 2>/dev/null | grep -Ei '^(permitrootlogin|passwordauthentication|pubkeyauthentication|kbdinteractiveauthentication) ' | sed 's/^/    /' || true

echo "==> ~/projects anlegen (übliches Verzeichnis für VS-Code-Arbeitsbereiche)"
mkdir -p "$HOME/projects"

# Primäre LAN-IP der VM ermitteln, um sie im SSH-Konfigurationsausschnitt auszugeben
# (|| true: ohne Netzwerk schlägt "ip route get" fehl -- dann soll der Platzhalter greifen
# statt dass set -e das Skript vor der Anleitung abbricht.)
LAN_IP="$(ip -4 -o route get 1 2>/dev/null | awk '{print $7; exit}' || true)"
LAN_IP="${LAN_IP:-<LAN-IP-der-VM>}"

if [[ "$PASSWORD_AUTH" == "no" ]]; then
    SSH_STATUS="SSH in der VM ist gehärtet: nur Public Key, kein Passwort, keine root-Anmeldung."
else
    SSH_STATUS="ACHTUNG: In ~/.ssh/authorized_keys ist noch kein Schlüssel hinterlegt.
Die Passwortanmeldung bleibt deshalb VORERST aktiv (root-Anmeldung ist gesperrt).
Nach Schritt 2 dieses Skript ERNEUT ausführen -- erst dann wird die
Passwortanmeldung abgeschaltet."
fi

cat <<EOF

---------------------------------------------------------------------
$SSH_STATUS

NÄCHSTER SCHRITT (auf JEDEM Client-Rechner, von dem aus du dich verbinden willst):

1) Einen ed25519-Schlüssel erzeugen (überspringen, falls schon vorhanden):
       ssh-keygen -t ed25519 -C "\$(hostname)-to-ubuntu-sandbox" -f ~/.ssh/ubuntu_sandbox_ed25519

2) Den öffentlichen Schlüssel in diese VM kopieren:
       ssh-copy-id -i ~/.ssh/ubuntu_sandbox_ed25519.pub $USER@$LAN_IP

   (Ist die Passwortanmeldung schon deaktiviert, den öffentlichen Schlüssel (.pub)
    über die lokale Konsole direkt in ~/.ssh/authorized_keys einfügen.)

   Danach in der VM dieses Skript erneut ausführen, damit die Passwortanmeldung
   abgeschaltet wird (falls oben ACHTUNG stand).

3) In ~/.ssh/config auf dem Client ergänzen:
       Host ubuntu-sandbox
           HostName $LAN_IP
           User $USER
           IdentityFile ~/.ssh/ubuntu_sandbox_ed25519
           IdentitiesOnly yes
           ServerAliveInterval 30
           ServerAliveCountMax 6

4) Verbinden:
       ssh ubuntu-sandbox

5) In VS Code auf dem Client:
       - Die Erweiterung "Remote - SSH" installieren.
       - F1 -> Remote-SSH: Connect to Host... -> ubuntu-sandbox
       - Datei -> Ordner öffnen -> /home/$USER/projects (oder wo auch immer dein Code liegt)

Die aktuelle LAN-IP dieser VM ist $LAN_IP. Reserviere diese IP in den DHCP-Einstellungen
deines Heimrouters für die MAC-Adresse der VM, wenn sie stabil bleiben soll.
---------------------------------------------------------------------
EOF
