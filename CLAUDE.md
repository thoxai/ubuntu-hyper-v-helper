# CLAUDE.md

Konventionen für die Arbeit an diesem Repo mit Claude Code.

## Worum es in diesem Repo geht

Dokumentation und Hilfsskripte zum Aufbau einer Ubuntu-24.04-Desktop-VM unter Hyper-V (Windows 11 Pro) als Sandbox für Claude Code mit `--dangerously-skip-permissions`. Es ist eine Einrichtungshilfe – hier gibt es **keinen Anwendungscode**. Füge keinen hinzu.

## Dateistruktur

- `README.md` – Einstieg, nummerierter Schnellstart, Übersicht über das Repo. Aktualisieren, wenn ein Dokument oder Skript hinzukommt oder entfernt wird.
- `docs/NN-thema.md` – ein nummeriertes Markdown-Dokument pro Thema. Die Nummern legen die Lesereihenfolge fest. Querverweise mit relativen Pfaden.
- `scripts/host/*.ps1` – PowerShell, auf dem Windows-Host **als Administrator** ausführen. Nur für den Betrieb – keine Skripte zur Host-*Konfiguration* (diese Schritte sind als Hyper-V-Manager-Anleitung plus kleine PowerShell-Blöcke dokumentiert, die der Benutzer selbst ausführt).
- `scripts/guest/*.sh` – bash, in der Ubuntu-VM **mit dem normalen Benutzerkonto** ausführen (nicht als root).
- Die **einzige maßgebliche Quelle** für Standardwerte (VM-Name, Arbeitsspeicher, Festplatte usw.) ist `docs/01-architecture-decisions.md`. Wer Standardwerte ändert, passt dieses Dokument und alle Verweise in Dokumenten und Skripten im selben Commit an.

## Architekturregeln (nicht ohne Rücksprache brechen)

- **Generation 2 + Secure-Boot-Vorlage „Microsoft UEFI Certificate Authority“.**
- **Statischer Arbeitsspeicher, dynamischer Arbeitsspeicher aus, verschachtelte Virtualisierung aus.** Die Linux-Docker-Engine braucht keine verschachtelte Virtualisierung; bleibt sie aus, sind dynamischer Arbeitsspeicher und Größenänderungen zur Laufzeit weiterhin möglich.
- **Netzwerk: externer Switch auf der kabelgebundenen Netzwerkkarte des Hosts.** Der Host ist per Kabel angebunden; die VM bezieht DHCP vom Heimrouter und hängt direkt im LAN. **Kein NAT-Switch, keine Portweiterleitung, kein Tailscale, kein virtueller Router** – diese Varianten wurden geprüft und der Einfachheit halber gestrichen.
- **Host-Aktionen bleiben manuell.** Anlegen von VM und Switch sowie Firewall-Änderungen auf dem Host werden als Hyper-V-Manager-Anleitung plus kleiner PowerShell-Block dokumentiert – nicht als Host-Skripte. Das einzige Host-Skript ist `snapshot.ps1`, und das dient dem Betrieb, nicht der Konfiguration.
- **Die Isolation zwischen Host und VM ist der eigentliche Zweck.** Keine Dokumente oder Skripte hinzufügen, die Host-Ordner einbinden, die Host-Zwischenablage in lang laufenden Sitzungen teilen oder Host-Zugangsdaten in die VM kopieren. Wenn eine Funktion die Isolation schwächen würde, ausdrücklich darauf hinweisen.
- **xrdp nutzt das TigerVNC-Backend**, nicht Xorg (das Xorg-Backend hat seit Februar 2025 eine Regression). Das Installationsskript muss `/etc/xrdp/xrdp.ini` und `/etc/xrdp/sesman.ini` tatsächlich bearbeiten, um das Backend umzustellen – es reicht nicht, nur die TigerVNC-Pakete zu installieren.
- **Docker ist Docker CE aus dem offiziellen apt-Repository**, nicht das Snap-Paket und nicht Docker Desktop.
- **Optionale Windows-11-VM (`docs/14-windows-vm.md`) ist eine Ergänzung, kein Ersatz** für die Ubuntu-VM. Abweichend gelten dort: Secure-Boot-Vorlage „Microsoft Windows“, vTPM an, Windows-Firewall bleibt an (gezielte Port-Freigaben statt abschalten), der Agent läuft unter einem Standardbenutzer ohne Administratorrechte. Für Windows gibt es keine Gast-Skripte – nur dokumentierte PowerShell-Blöcke. Die übrigen Isolationsregeln gelten unverändert.

## Skriptkonventionen

PowerShell (`scripts/host/*.ps1`):
- Am Dateianfang `#Requires -RunAsAdministrator` und ein kommentarbasierter `.SYNOPSIS`-/`.EXAMPLE`-Block.
- `param(...)`-Block am Anfang mit sinnvollen Standardwerten.
- `$ErrorActionPreference = "Stop"`.
- **Idempotent.**

Bash (`scripts/guest/*.sh`):
- Shebang `#!/usr/bin/env bash` und `set -euo pipefail`.
- Ausführung als root verweigern (`if [[ $EUID -eq 0 ]]; then ... exit 1; fi`); intern `sudo` verwenden.
- Idempotent: `apt-get install -y` ist in Ordnung, `sed -i`-Muster dürfen nicht doppelt greifen, für Konfigurationsdateien, die uns gehören, `tee >` schreiben (nicht `tee -a`). Für nicht triviale Eingriffe in Konfigurationsdateien Python-Heredocs (`sudo python3 - <<'PY'`) statt fehleranfälliger mehrzeiliger `sed`-Aufrufe verwenden.
- Das Skript im selben Commit, in dem es hinzukommt, mit `chmod +x` ausführbar machen.

Beide:
- Am Ende eine kurze Meldung „wie geht es weiter“ auf stdout ausgeben.

## Dokumentationskonventionen

- Dateinamen in Kleinbuchstaben mit Bindestrichen (`07-remote-desktop-options.md`).
- Überschrift im Format `# NN — Thema`.
- Mit einem kurzen Satz zum Zweck beginnen, dann die praktischen Schritte. Ausführliche Begründungen gehören in einen Abschnitt „## Warum“ oder eine Vergleichstabelle gegen Ende.
- Auf andere Dokumente mit Pfaden relativ zum Speicherort der Datei verlinken (z. B. innerhalb von `docs/`: `[06-enhanced-session.md](06-enhanced-session.md)`; vom Repo-Wurzelverzeichnis aus: `[06-enhanced-session.md](docs/06-enhanced-session.md)`).
- Für Vergleiche Tabellen verwenden.
- Keine Emojis außer sparsam in Tabellen (✅/❌/⚠️), wo sie die Übersicht verbessern.

## Commit-Stil

- Betreffzeile ≤ 70 Zeichen, im Imperativ, ohne Punkt am Ende.
- Der Text erklärt das *Warum* und wesentliche Entscheidungen, keine Dateiliste (die zeigt der Diff).
- Zusammengehörige Ergänzungen in einem Commit bündeln. Zwei klare Commits sind besser als ein gemischter.
- Bei eigenen Commits immer den Trailer `Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>` angeben.

## Wann eine Änderung „fertig“ ist

- Schnellstart und Repo-Übersicht in der README spiegeln die neuen bzw. geänderten Dateien wider.
- Die Nummerierung bleibt erhalten (nur neu nummerieren, wenn ein neues Dokument die Lesereihenfolge tatsächlich ändert).
- Skripte laufen zweimal hintereinander fehlerfrei durch (Idempotenz).
- Querverweise zwischen Dokumenten sind korrekt und relativ.

## Außerhalb des Umfangs

- Kein CI/CD, keine Tests, keine Build-Werkzeuge hinzufügen – es gibt keinen Code zu bauen.
- Kein Paketmanifest hinzufügen (`package.json` usw.).
- Keine Binärdateien hinzufügen (Screenshots, ISOs, VHDX-Vorlagen).
- Ohne Rücksprache keine weiteren Unterverzeichnisse außer `docs/` und `scripts/{host,guest}/` einführen.
- NAT-Switch, Portweiterleitung oder Tailscale nicht wieder einführen – sie wurden im Zuge der Verschlankung bewusst entfernt. Vor einer Wiedereinführung Rücksprache halten.
- Kein Firewall-Skript für den Ubuntu-Gast und keine `ufw`-Allowlist wieder einführen. Die VM soll im LAN auf jedem Port, an den sich eine Anwendung bindet, vollständig erreichbar sein; ausgehende Filterung nach Protokoll/Port ist für das Bedrohungsmodell der Agenten-Isolation nicht die richtige Ebene (wer einen Notausschalter will, trennt den vSwitch). Das wurde geprüft und bewusst entfernt.
- Keine Mobilitätsszenarien oder Szenarien außerhalb des LANs erfinden („Laptop im Café“, Roaming usw.). Der Host ist ein stationärer Windows-11-Pro-Desktop-PC am kabelgebundenen Ethernet; alles zum Thema „was, wenn die VM in ein anderes Netz umzieht“ liegt außerhalb des Umfangs.
