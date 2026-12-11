#!/usr/bin/env bash
# Die VM als komfortables Ziel für VS Code Remote-SSH vorbereiten.
# Härtet sshd (nur Public Key, kein root, kein Passwort), legt ~/projects an und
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

echo "==> sshd härten: root-Anmeldung und Passwortanmeldung deaktivieren"
sudo sed -i 's/^#\?PermitRootLogin .*/PermitRootLogin no/'           /etc/ssh/sshd_config
sudo sed -i 's/^#\?PasswordAuthentication .*/PasswordAuthentication no/' /etc/ssh/sshd_config
sudo sed -i 's/^#\?ChallengeResponseAuthentication .*/ChallengeResponseAuthentication no/' /etc/ssh/sshd_config
sudo sed -i 's/^#\?KbdInteractiveAuthentication .*/KbdInteractiveAuthentication no/' /etc/ssh/sshd_config

# Sicherstellen, dass die Public-Key-Anmeldung aktiv ist (Standard ist yes, aber ausdrücklich ist besser)
sudo sed -i 's/^#\?PubkeyAuthentication .*/PubkeyAuthentication yes/'  /etc/ssh/sshd_config

# Keepalive, damit VS Code Remote-SSH kurze WLAN-Aussetzer übersteht
if ! grep -q '^ClientAliveInterval' /etc/ssh/sshd_config; then
    echo "ClientAliveInterval 30" | sudo tee -a /etc/ssh/sshd_config >/dev/null
    echo "ClientAliveCountMax 6"  | sudo tee -a /etc/ssh/sshd_config >/dev/null
fi

sudo systemctl restart ssh

echo "==> Sicherstellen, dass ~/.ssh existiert und authorized_keys eingerichtet ist"
mkdir -p "$HOME/.ssh"
chmod 700 "$HOME/.ssh"
touch "$HOME/.ssh/authorized_keys"
chmod 600 "$HOME/.ssh/authorized_keys"

echo "==> ~/projects anlegen (übliches Verzeichnis für VS-Code-Arbeitsbereiche)"
mkdir -p "$HOME/projects"

# Primäre LAN-IP der VM ermitteln, um sie im SSH-Konfigurationsausschnitt auszugeben
LAN_IP="$(ip -4 -o route get 1 2>/dev/null | awk '{print $7; exit}')"
LAN_IP="${LAN_IP:-<LAN-IP-der-VM>}"

cat <<EOF

---------------------------------------------------------------------
SSH in der VM ist gehärtet: nur Public Key, kein Passwort, keine root-Anmeldung.

NÄCHSTER SCHRITT (auf JEDEM Client-Rechner, von dem aus du dich verbinden willst):

1) Einen ed25519-Schlüssel erzeugen (überspringen, falls schon vorhanden):
       ssh-keygen -t ed25519 -C "\$(hostname)-to-ubuntu-sandbox" -f ~/.ssh/ubuntu_sandbox_ed25519

2) Den öffentlichen Schlüssel in diese VM kopieren:
       ssh-copy-id -i ~/.ssh/ubuntu_sandbox_ed25519.pub $USER@$LAN_IP

   (Oder, falls die Passwortanmeldung schon deaktiviert ist und du ausgesperrt bist, den
    öffentlichen Schlüssel über die lokale Konsole direkt in ~/.ssh/authorized_keys einfügen.)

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
