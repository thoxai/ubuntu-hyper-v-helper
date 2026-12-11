#!/usr/bin/env bash
# Ersteinrichtung in der Ubuntu-24.04-VM.
# Installiert die Hyper-V-Integrationspakete, beseitigt Journal-Fehlermeldungen, setzt den I/O-Scheduler,
# installiert den OpenSSH-Server und grundlegende Entwicklerwerkzeuge.
# Idempotent. Mit dem normalen Benutzerkonto ausführen (verwendet intern sudo).

set -euo pipefail

if [[ $EUID -eq 0 ]]; then
    echo "Bitte mit dem normalen Benutzerkonto ausführen, nicht als root. Das Skript verwendet sudo, wo nötig." >&2
    exit 1
fi

echo "==> apt-Cache aktualisieren und installierte Pakete upgraden"
sudo apt-get update
sudo apt-get -y full-upgrade

echo "==> Hyper-V-Integrationswerkzeuge installieren (HWE-Kernel)"
# Der KVP-Daemon und die systemd-Units sind unter 24.04 in linux-cloud-tools-virtual-* enthalten.
# (Das eigenständige Paket hv-kvp-daemon-init aus Zeiten von 16.04 wird nicht mehr benötigt.)
sudo apt-get install -y \
    linux-tools-virtual-hwe-24.04 \
    linux-cloud-tools-virtual-hwe-24.04

echo "==> Hilfsprogramme von hv_kvp_daemon verlinken (unterdrückt journald-Fehler 'cannot find')"
# Der Daemon sucht diese Hilfsprogramme unter /usr/libexec/hypervkvpd/, sie liegen aber in /usr/sbin/.
if [[ -x /usr/sbin/hv_get_dhcp_info ]]; then
    sudo mkdir -p /usr/libexec/hypervkvpd
    sudo ln -sf /usr/sbin/hv_get_dhcp_info /usr/libexec/hypervkvpd/hv_get_dhcp_info
    sudo ln -sf /usr/sbin/hv_get_dns_info  /usr/libexec/hypervkvpd/hv_get_dns_info
else
    echo "  hv_get_dhcp_info nicht unter /usr/sbin/ gefunden -- Verlinkung übersprungen. Falls journald später meckert, 'dpkg -L linux-cloud-tools-virtual-hwe-24.04' prüfen."
fi

echo "==> udev-Regel für den I/O-Scheduler 'none' installieren (gemäß Microsofts Best Practice für Linux unter Hyper-V)"
sudo tee /etc/udev/rules.d/60-ioschedulers.rules >/dev/null <<'EOF'
# Die I/O-Planung dem Hyper-V-Hypervisor überlassen.
ACTION=="add|change", KERNEL=="sd[a-z]|nvme[0-9]n[0-9]", ATTR{queue/scheduler}="none"
EOF

echo "==> OpenSSH-Server installieren (für tmux + VS Code Remote-SSH)"
sudo apt-get install -y openssh-server
sudo systemctl enable --now ssh

echo "==> Grundlegende Entwicklerwerkzeuge installieren"
sudo apt-get install -y \
    git curl wget tmux htop unzip zip ca-certificates jq build-essential

echo ""
echo "Bootstrap abgeschlossen. Empfehlung: jetzt neu starten, damit die neue udev-Regel und die Kernelmodule greifen:"
echo "    sudo reboot"
