# 04 — Ubuntu 24.04 Desktop installieren & Ersteinrichtung

## Während der Installation

- **Sprache / Tastatur** nach Wunsch.
- **Aktualisierungen und andere Software** → „Normale Installation“; „Aktualisierungen während der Installation herunterladen“ anhaken, wenn die Bandbreite es hergibt.
- **Installationsart** → „Festplatte löschen und Ubuntu installieren“. Das ist die 200-GB-VHDX, vollständig abgeschottet.
- **Wer sind Sie?**
  - Ein echtes Passwort wählen (nicht `password123`).
  - **„Automatisch anmelden“ NICHT anhaken.** xrdp funktioniert nicht sauber, wenn der Desktop-Benutzer lokal automatisch angemeldet wird.
- Bei Aufforderung neu starten. Danach das ISO auswerfen (Hyper-V-Manager → Einstellungen → DVD-Laufwerk → Keine) und in der Startreihenfolge unter Firmware die **Festplatte** über das **DVD-Laufwerk** schieben, damit künftige Starts nicht im Installer landen.

## Ersteinrichtung in der VM

In der VM ein Terminal öffnen und ausführen:

```bash
sudo apt update && sudo apt install -y git
git clone https://github.com/Reliable-Collaboration/ubuntu-hyper-v-helper.git
cd ubuntu-hyper-v-helper
./scripts/guest/01-bootstrap.sh
```

Das Skript:

1. Aktualisiert das System.
2. Installiert die **Hyper-V-Werkzeuge (virtual / cloud)** für den HWE-Kernel:
   - `linux-tools-virtual-hwe-24.04`
   - `linux-cloud-tools-virtual-hwe-24.04` (hier liegen unter 24.04 der KVP-Daemon und seine systemd-Unit – das eigenständige Paket `hv-kvp-daemon-init` aus Zeiten von 16.04 wird nicht mehr benötigt)
3. Verlinkt `hv_get_dhcp_info` / `hv_get_dns_info` von `/usr/sbin/` nach `/usr/libexec/hypervkvpd/`, um die journald-Fehlermeldungen des KVP-Daemons zu unterdrücken (nur, falls diese Programme vorhanden sind).
4. Installiert eine **udev-Regel**, die für virtuelle Festplatten den I/O-Scheduler `none` setzt (gemäß Microsofts Best-Practice-Leitfaden für Linux unter Hyper-V).
5. Installiert und aktiviert `openssh-server` (damit VS Code Remote-SSH und tmux über SSH funktionieren; siehe [08-vscode-remote.md](08-vscode-remote.md) und [12-tmux-workflow.md](12-tmux-workflow.md)).
6. Installiert grundlegende Entwicklerwerkzeuge: `git`, `curl`, `wget`, `tmux`, `htop`, `unzip`, `ca-certificates`, `jq`, `build-essential`.

Nach Abschluss des Skripts einmal neu starten. Die Hyper-V-Integrationsdienste (KVP, fcopy, VSS) starten direkt nach der Installation nicht – systemd hat die Geräte-Unit `vmbus!hv_kvp` noch nicht eingebunden –, beim nächsten Start laufen sie aber sauber an.

```bash
sudo reboot
```

Nach dem Neustart prüfen, ob die Dienste im erwarteten Zustand sind:

```bash
systemctl is-active hv-kvp-daemon hv-fcopy-daemon hv-vss-daemon
# erwartet: active / inactive / active
```

`hv-fcopy-daemon` bleibt `inactive`, weil wir den Integrationsdienst „Gastdienste“ auf dem Host deaktiviert lassen – siehe [10-sandbox-hardening.md](10-sandbox-hardening.md). Die Unit ist installiert und aktiviert; sie startet nur nicht, solange `/dev/vmbus/hv_fcopy` nicht auftaucht.
