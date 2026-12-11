# ubuntu-hyper-v-helper

Dokumentation und Hilfsskripte zum Aufbau einer **Ubuntu-24.04-Desktop-VM unter Hyper-V (Windows 11 Pro)**, die

- **Docker** zum Bauen und Testen containerisierter Anwendungen ausführt,
- **vom Windows-Host isoliert** ist (keine Host-Dateifreigaben, keine Host-Zugangsdaten),
- vom Host **und von jedem anderen Rechner in deinem Heimnetz** per SSH/tmux, RDP und VS Code Remote-SSH erreichbar ist,
- sich sicher als Sandbox für **Claude Code mit `--dangerously-skip-permissions`** nutzen lässt.

Vorausgesetzt wird, dass der Host per **kabelgebundenem Ethernet** mit dem Heimrouter verbunden ist. Die VM nutzt einen **externen Hyper-V-Switch**, erhält dadurch eine per DHCP vergebene IP-Adresse von deinem Router und ist direkt im LAN erreichbar – ganz ohne NAT, Portweiterleitung oder virtuellen Router.

## Schnellstart

1. **Voraussetzungen auf dem Host** – [docs/02-host-prereqs.md](docs/02-host-prereqs.md)
2. **VM anlegen** (manuell: Hyper-V-Manager-Oberfläche + einige PowerShell-Befehle) – [docs/03-create-vm.md](docs/03-create-vm.md)
3. **Ubuntu 24.04 Desktop installieren** – [docs/04-ubuntu-install.md](docs/04-ubuntu-install.md)
4. **Ersteinrichtung in der VM** – [`scripts/guest/01-bootstrap.sh`](scripts/guest/01-bootstrap.sh) ausführen
5. **Netzwerk** (manuell: externen vSwitch im Hyper-V-Manager anlegen, optional DHCP-IP reservieren) – [docs/05-networking.md](docs/05-networking.md)
6. **Erweiterter Sitzungsmodus (xrdp)** – [`scripts/guest/02-install-xrdp.sh`](scripts/guest/02-install-xrdp.sh) ausführen (siehe [docs/06-enhanced-session.md](docs/06-enhanced-session.md))
7. **Remotedesktop- und Überwachungsoptionen** – [docs/07-remote-desktop-options.md](docs/07-remote-desktop-options.md)
8. **VS Code Remote-SSH von jedem Rechner aus** – [docs/08-vscode-remote.md](docs/08-vscode-remote.md), dazu [`scripts/guest/04-prepare-vscode-remote.sh`](scripts/guest/04-prepare-vscode-remote.sh) ausführen
9. **Docker** – [`scripts/guest/03-install-docker.sh`](scripts/guest/03-install-docker.sh) ausführen (siehe [docs/09-docker.md](docs/09-docker.md))
10. **Sandbox-Härtung** (nur lesen – kein Skript; eine Gast-Firewall gibt es bewusst nicht) – [docs/10-sandbox-hardening.md](docs/10-sandbox-hardening.md)
11. **Prüfpunkte / Backup-Disziplin** – [docs/11-checkpoints-backup.md](docs/11-checkpoints-backup.md)
12. **tmux-Arbeitsablauf** – [docs/12-tmux-workflow.md](docs/12-tmux-workflow.md)
13. **Claude Code in der Sandbox ausführen** – [`scripts/guest/05-install-claude-code.sh`](scripts/guest/05-install-claude-code.sh) ausführen (siehe [docs/13-claude-code-in-the-vm.md](docs/13-claude-code-in-the-vm.md))
14. **Optional: Windows-11-VM als zusätzliche Sandbox** für Windows-Software (manuell, kein Skript) – [docs/14-windows-vm.md](docs/14-windows-vm.md)

## Warum genau diese Entscheidungen

Die vollständige Entscheidungsmatrix (Generation 2, MS-UEFI-Zertifizierungsstelle, fester Arbeitsspeicher, keine verschachtelte Virtualisierung, externer Switch, xrdp mit TigerVNC-Backend, Docker CE) samt Begründung steht in [docs/01-architecture-decisions.md](docs/01-architecture-decisions.md).

## Aufbau des Repos

```
.
├── README.md
├── CLAUDE.md
├── docs/                       Markdown-Referenz für jeden Schritt
│   ├── 01-architecture-decisions.md
│   ├── 02-host-prereqs.md
│   ├── 03-create-vm.md
│   ├── 04-ubuntu-install.md
│   ├── 05-networking.md
│   ├── 06-enhanced-session.md
│   ├── 07-remote-desktop-options.md
│   ├── 08-vscode-remote.md
│   ├── 09-docker.md
│   ├── 10-sandbox-hardening.md
│   ├── 11-checkpoints-backup.md
│   ├── 12-tmux-workflow.md
│   ├── 13-claude-code-in-the-vm.md
│   └── 14-windows-vm.md            (optional: zusätzliche Windows-11-VM)
└── scripts/
    ├── host/                   PowerShell – auf dem Windows-11-Host als Administrator ausführen
    │   └── snapshot.ps1            (einziges Host-Skript; alles andere läuft manuell per GUI/PS)
    └── guest/                  bash – in der Ubuntu-VM ausführen
        ├── 01-bootstrap.sh
        ├── 02-install-xrdp.sh
        ├── 03-install-docker.sh
        ├── 04-prepare-vscode-remote.sh
        └── 05-install-claude-code.sh
```

## Konventionen

- **Aktionen auf dem Host** erfolgen überwiegend manuell: Hyper-V-Manager (GUI) zum Anlegen von VM und Switch, dazu ein kleiner PowerShell-Block für die wenigen Optionen, die die GUI nicht anbietet. Das einzige Host-Skript ist `snapshot.ps1` (für den Betrieb, nicht für die Konfiguration).
- **Gast-Skripte** sind bash-Skripte für die Ubuntu-VM. Sie verwenden intern `sudo` – führe sie nicht *als* root aus, sondern mit deinem normalen Benutzerkonto.
- Alle Skripte sind **wiederholt ausführbar** (wo möglich idempotent).
- Die Standardwerte entsprechen denen in `docs/01-architecture-decisions.md`. Überschreiben lassen sie sich über Parameter bzw. Umgebungsvariablen am Anfang jedes Skripts.
