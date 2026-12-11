#!/usr/bin/env bash
# Docker CE (Engine) aus dem offiziellen apt-Repository von Docker installieren.
# Idempotent.

set -euo pipefail

if [[ $EUID -eq 0 ]]; then
    echo "Bitte mit dem normalen Benutzerkonto ausführen, nicht als root. Das Skript verwendet sudo, wo nötig." >&2
    exit 1
fi

if command -v snap >/dev/null && snap list 2>/dev/null | grep -q '^docker '; then
    echo "Per Snap installiertes Docker gefunden. Bitte zuerst entfernen, um Konflikte zu vermeiden:" >&2
    echo "    sudo snap remove docker" >&2
    exit 1
fi

echo "==> Signaturschlüssel des Docker-apt-Repositorys installieren"
sudo apt-get update
sudo apt-get install -y ca-certificates curl
sudo install -m 0755 -d /etc/apt/keyrings
if [[ ! -f /etc/apt/keyrings/docker.asc ]]; then
    sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
        -o /etc/apt/keyrings/docker.asc
    sudo chmod a+r /etc/apt/keyrings/docker.asc
fi

echo "==> Docker-apt-Repository hinzufügen (noble = Ubuntu 24.04)"
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] \
https://download.docker.com/linux/ubuntu noble stable" | \
    sudo tee /etc/apt/sources.list.d/docker.list >/dev/null

echo "==> Docker Engine + CLI + buildx + compose installieren"
sudo apt-get update
sudo apt-get install -y \
    docker-ce docker-ce-cli containerd.io \
    docker-buildx-plugin docker-compose-plugin

echo "==> $USER zur Gruppe docker hinzufügen"
sudo usermod -aG docker "$USER"

echo "==> Prüfung mit hello-world (mit sudo, da die Gruppenmitgliedschaft in dieser Shell noch nicht aktiv ist)"
sudo docker run --rm hello-world

cat <<EOM

Docker ist installiert. Um es ohne sudo zu nutzen, eine NEUE Shell starten (oder 'newgrp docker' ausführen).

Kurze Funktionsprüfung nach erneuter Anmeldung:
    docker version
    docker compose version
    docker buildx version
    docker run --rm hello-world

Die Daten liegen unter /var/lib/docker auf der Root-VHDX.
Ungenutzte Images/Volumes entfernen, wenn die Festplatte voll wird:
    docker system prune -a --volumes
EOM
