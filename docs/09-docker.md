# 09 — Docker (ohne verschachtelte Virtualisierung)

[`scripts/guest/03-install-docker.sh`](../scripts/guest/03-install-docker.sh) ausführen. Es installiert Docker CE aus dem **offiziellen apt-Repository von Docker** – nicht das Snap-Paket und nicht Docker Desktop.

## Warum nicht Docker Desktop?

Docker Desktop unter Linux betreibt Docker in einer eigenen VM über KVM/QEMU – dafür bräuchte unsere Hyper-V-VM **verschachtelte Virtualisierung**, die wir bewusst deaktiviert haben (siehe [01-architecture-decisions.md](01-architecture-decisions.md)). Docker CE (auch Docker Engine genannt) läuft nativ mit cgroups und Namespaces, ganz ohne Hypervisor.

## Was das Skript tut

1. Legt den apt-Signaturschlüssel von Docker unter `/etc/apt/keyrings/docker.asc` ab.
2. Trägt das Docker-Repository für `noble` (Codename von Ubuntu 24.04) in `/etc/apt/sources.list.d/docker.list` ein.
3. Installiert `docker-ce`, `docker-ce-cli`, `containerd.io`, `docker-buildx-plugin`, `docker-compose-plugin`.
4. Fügt deinen Benutzer der Gruppe `docker` hinzu.
5. Prüft die Installation mit `docker run --rm hello-world`.

**Sicherheitshinweis:** Mitglieder der Gruppe `docker` haben faktisch root-Rechte in der VM (z. B. über `docker run -v /:/host`). Für diese Sandbox ist das so gewollt – die Grenze ist die VM, nicht der Benutzer darin. Außerhalb einer Wegwerf-VM sollte man das nicht unbedacht übernehmen.

Damit die Gruppenmitgliedschaft in deiner Shell greift, musst du dich **ab- und wieder anmelden** (oder `newgrp docker` ausführen).

## Hinweise zum Speicher

- Docker legt Images und Volumes unter `/var/lib/docker` ab, das auf der Root-VHDX der VM liegt. Die dynamische 200-GB-VHDX wächst nach Bedarf.
- Belegt Docker den Großteil der Festplatte: Mit `docker system prune -a --volumes` ungenutzte Images und Volumes entfernen. (Vorsicht – das löscht *alles*, was gerade nicht verwendet wird.)

## Achtung bei der Snap-Version

Falls du jemals `sudo snap install docker` ausgeführt hast: Die Snap-Version legt ihre Daten unter `/var/snap/docker/common/var-lib-docker/` ab und kollidiert mit der apt-Version. Entferne sie mit `sudo snap remove docker`, *bevor* du das Installationsskript ausführst. (Das Skript erkennt das auch selbst und bricht ab, wenn es die Snap-Version findet.)

## Buildx & Multi-Arch

Das Skript installiert `docker-buildx-plugin`, daher funktioniert `docker buildx build --platform linux/amd64,linux/arm64` direkt. Praktisch, wenn Claude Code Images für den Einsatz auf ARM-Hosts baut.

## Containerisierte Apps aus dem LAN erreichen

Eine Web-App, die in einem Container in der VM auf `0.0.0.0:3000` läuft, ist von jedem Gerät in deinem LAN erreichbar:

- **Direkt im LAN:** `http://<vm-ip>:3000`. Die VM ist ein normales Gerät im LAN, also kann jeder andere Rechner im Heimnetz Container-Ports direkt ansprechen.
- **Über VS Code Remote-SSH:** automatisch auf `localhost:3000` deines Clients weitergeleitet (siehe [08-vscode-remote.md](08-vscode-remote.md)). Praktisch, wenn du an einer Web-App arbeitest und sie im lokalen Browser sehen willst.
