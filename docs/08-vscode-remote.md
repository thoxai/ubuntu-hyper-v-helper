# 08 — VS Code Remote-SSH von jedem Rechner aus

VS Code läuft auf dem Host (oder einem beliebigen anderen Rechner im LAN), bearbeitet, startet, debuggt und öffnet Terminals aber **in der VM**. Das gesamte Projekt – inklusive Claude Code, falls du die Erweiterung nutzt – läuft in der VM, nicht auf deinem Host.

## Warum das der richtige Ansatz ist

- **Keine Kopie des Arbeitsbereichs.** Die Dateien liegen in der VM. Klappst du den Laptop zu, bleiben sie, wo sie sind. Mehrere Clients können sich mit derselben VM verbinden.
- **Dieselben Isolationsgarantien.** Die IDE ist nur ein schlanker Client; Agent und Werkzeuge laufen vollständig entfernt. Allein durch das Öffnen des Editors gelangen keine Host-Zugangsdaten nach außen.
- **Einmal einrichten, jeder Rechner funktioniert.** Dieselbe SSH-Konfiguration funktioniert auf jedem Client.

## Voraussetzungen

Das Bootstrap-Skript ([`scripts/guest/01-bootstrap.sh`](../scripts/guest/01-bootstrap.sh)) installiert bereits `openssh-server`. Führe in der VM [`scripts/guest/04-prepare-vscode-remote.sh`](../scripts/guest/04-prepare-vscode-remote.sh) aus, um sshd zu härten (nur Public Key, kein root, kein Passwort) und `~/projects` anzulegen. Am Ende gibt es außerdem einen fertigen SSH-Konfigurationsausschnitt zum Einfügen aus.

Die Härtung landet in `/etc/ssh/sshd_config.d/00-sandbox-hardening.conf`. Diese Datei wird vor allen anderen Drop-ins gelesen und kann deshalb nicht von einer Datei wie `50-cloud-init.conf` überstimmt werden. Damit du dich nicht aussperrst, schaltet das Skript die Passwortanmeldung erst ab, wenn in `~/.ssh/authorized_keys` mindestens ein Schlüssel steht. Die Reihenfolge ist also:

1. Skript ausführen (root-Anmeldung wird gesperrt, Passwortanmeldung bleibt vorerst an).
2. Schlüssel vom Client mit `ssh-copy-id` übertragen (Schritt 4 unten).
3. Skript **erneut** ausführen – jetzt wird die Passwortanmeldung abgeschaltet.

sshd prüfen:

```bash
sudo systemctl status ssh         # active (running)
ss -tlnp | grep ':22 '            # sshd lauscht
```

Ubuntu 24.04 bringt glibc 2.39 mit – deutlich über der Mindestversion 2.28 von VS Code.

## Einmalige Einrichtung (auf jedem Client-Rechner)

1. **VS Code** installieren (oder VS Code Insiders / VSCodium / Cursor – alle unterstützen Remote-SSH).
2. Die Erweiterung **Remote-SSH** (`ms-vscode-remote.remote-ssh`) installieren. Das Erweiterungspaket „Remote Development“ bringt zusätzlich Unterstützung für Container und WSL mit, falls gewünscht.
3. Einen **ed25519-SSH-Schlüssel** erzeugen, falls noch keiner vorhanden ist:

   ```bash
   ssh-keygen -t ed25519 -C "$(hostname)-to-ubuntu-sandbox" -f ~/.ssh/ubuntu_sandbox_ed25519
   ```

4. Den öffentlichen Schlüssel in die VM kopieren (`<LAN-IP-der-VM>` durch die Adresse ersetzen, die dein Router vergeben bzw. du reserviert hast):

   ```bash
   ssh-copy-id -i ~/.ssh/ubuntu_sandbox_ed25519.pub deinbenutzer@<LAN-IP-der-VM>
   ```

5. Einen Eintrag in `~/.ssh/config` ergänzen, damit VS Code (und tmux) wissen, wie die VM zu erreichen ist:

   ```sshconfig
   Host ubuntu-sandbox
       HostName <LAN-IP-der-VM>
       User deinbenutzer
       IdentityFile ~/.ssh/ubuntu_sandbox_ed25519
       IdentitiesOnly yes
       ServerAliveInterval 30
       ServerAliveCountMax 6
   ```

6. In jeder Shell sollte `ssh ubuntu-sandbox` dich nun ohne Passwort in die VM bringen.
7. Jetzt in der VM `./scripts/guest/04-prepare-vscode-remote.sh` noch einmal ausführen, damit die Passwortanmeldung abgeschaltet wird. Prüfen mit `sudo sshd -T | grep -i passwordauthentication` (erwartet: `passwordauthentication no`).

Verwendest du einen mit Passphrase geschützten Schlüssel (empfohlen), sorge dafür, dass auf dem Client `ssh-agent` läuft, damit VS Code Remote-SSH nicht bei jeder Verbindung nachfragt.

## VS Code verbinden

- `F1` (oder Cmd/Strg-Umschalt-P) → **Remote-SSH: Connect to Host…** → `ubuntu-sandbox` wählen.
- Beim ersten Mal installiert VS Code `vscode-server` in der VM unter `~/.vscode-server/`. Das dauert ein bis zwei Minuten, dann bist du drin.
- Datei → Ordner öffnen → einen Pfad **in der VM** wählen (z. B. `/home/deinbenutzer/projects/`). Alle Terminals, Tasks, Debug-Sitzungen und weitergeleiteten Ports laufen nun in der VM.

## Nutzung von mehreren Rechnern

Derselbe Eintrag in `~/.ssh/config` funktioniert auf jedem Client. VS Code installiert auf jedem Rechner einmalig seinen eigenen `vscode-server` und verwendet ihn danach wieder. Zwei Clients, die gleichzeitig denselben Arbeitsbereich bearbeiten, sind kein Problem – es ist ein ganz normales gemeinsames Dateisystem.

## Weitergeleitete Ports für die Web-Vorschau

Startest du in der VM eine Web-App (z. B. `npm run dev` auf `localhost:3000`), **leitet VS Code Remote-SSH diesen Port automatisch** an deinen Client weiter. Einfach mit `Cmd/Strg-Klick` auf die URL im VS-Code-Terminal klicken – sie öffnet sich im lokalen Browser und wird aus der VM ausgeliefert. Für die Entwicklungsvorschau ist keine weitere Einrichtung nötig.

## Wo Erweiterungen hingehören: Arbeitsbereich oder UI

Installierst du in einem Remote-SSH-Fenster eine Erweiterung, fragt VS Code, wo sie laufen soll:

- **Arbeitsbereich (remote)** – Language Server, Linter, Debugger, **Claude Code**, alles, was Dateien anfasst oder Befehle ausführt.
- **UI (lokal)** – Farbschemata, Tastenbelegungen, Vim-Emulation, alles rein Kosmetische.

Für Claude Code mit `--dangerously-skip-permissions` gilt: **als Arbeitsbereichserweiterung installieren**, damit der Agent in der VM-Sandbox läuft. Installierst du sie lokal, greift sie auf das Dateisystem deines Hosts zu – und der ganze Zweck ist dahin.

## Alternative IDEs

- **JetBrains Gateway** (kostenlos) → dasselbe Prinzip für IntelliJ / PyCharm / WebStorm. Mit derselben SSH-Konfiguration funktioniert es genauso.
- **Cursor** nutzt dasselbe Remote-SSH-Protokoll; die obige Konfiguration funktioniert unverändert.
- **Zed** hat seit Ende 2025 einen Remote-Entwicklungsmodus in der Beta – über denselben SSH-Weg.

## Fehlerbehebung

- **„Could not establish connection“** → in einer Shell `ssh -v ubuntu-sandbox` ausführen und die ausführliche Ausgabe lesen. Fast immer: falsche IP, falscher Schlüssel oder sshd läuft in der VM nicht.
- **Installation von `vscode-server` hängt** → Speicherplatz in der VM prüfen (`df -h ~`). Der Server selbst hat ~200 MB, beim ersten Installieren von Erweiterungen kommt aber mehr dazu.
- **Verbindung bricht alle paar Minuten ab** → `ServerAliveInterval` in der SSH-Konfiguration verringern (z. B. auf 15) oder in der VM `ClientAliveInterval 30` setzen (das Vorbereitungsskript erledigt das bereits in `/etc/ssh/sshd_config.d/00-sandbox-hardening.conf`).
- **Hohe CPU-Last durch `node` von VS Code** → meist eine Arbeitsbereichserweiterung, die ein riesiges `node_modules` durchsucht. `**/node_modules` in den Arbeitsbereichseinstellungen zu `files.watcherExclude` hinzufügen.
