# 10 — Sandbox-Härtung

Der eigentliche Grund, warum es diese VM gibt. Ziel: Selbst wenn Claude Code mit `--dangerously-skip-permissions` völlig aus dem Ruder läuft, bleibt der Schaden auf die VM beschränkt.

## Bedrohungsmodell

- **Nicht vertrauenswürdig:** der Agent, der in der VM läuft.
- **Vertrauenswürdig (mehr als der Agent):** der Windows-Host, andere Geräte in deinem Heimnetz, das Internet.
- **Im Rahmen:** Der Agent zerstört Dateien in der VM oder lässt sie nach außen gelangen.
- **Außerhalb des Rahmens (soll unmöglich sein):** Der Agent liest irgendetwas auf dem Windows-Host, nutzt die GitHub-Anmeldung deines Hosts, die Cloud-Zugangsdaten deines Hosts, die Browser-Cookies deines Hosts oder deine echten SSH-Schlüssel.

Die Schutzmaßnahmen sind:

1. **Isolation zwischen Host und VM** – der Agent kann auf der Windows-Seite nichts sehen oder verändern (Regeln siehe unten).
2. **Keine hostgleichwertigen Zugangsdaten in der VM** – selbst wenn der Agent Daten abziehen will, gibt es nichts Lohnendes.
3. **Snapshots** – ein missglückter Lauf lässt sich auf dem Host in Sekunden rückgängig machen.

## Was ausdrücklich *keine* Schutzmaßnahme ist

- **Keine Allowlist per Gast-Firewall.** Die VM soll in deinem LAN vollständig erreichbar sein (SSH, RDP und jeder Port eines Entwicklungsservers, an den sich eine Anwendung gerade bindet). Ubuntu liefert `ufw` standardmäßig inaktiv aus, und dabei bleibt es. Hältst du einen bestimmten Lauf für so riskant, dass der Agent nicht ins Internet soll, trenne den vSwitch der VM im Hyper-V-Manager – das ist ein saubererer und ehrlicherer Notausschalter als eine Port-/Protokoll-Allowlist, die sich leicht umgehen lässt und im Entwicklungsalltag nervt.
- **Keine LAN-Segmentierung in diesem Repo.** Weil die VM in deinem Heimnetz hängt, kann sie grundsätzlich die Verwaltungsseite deines Routers, dein NAS, IoT-Geräte usw. erreichen. Ist dir das wichtig, segmentiere am Router (VLAN / Gastnetz) und stelle den Windows-Host auf die abgetrennte Seite. Das ist eine einmalige Netzwerkänderung, nichts, was dieses Repo per Skript erledigt.

## Regeln für die Trennung von Host und VM

- ❌ **Keine freigegebenen Laufwerke in Hyper-V aktivieren** (die Integrationsoption, die Host-Ordner im Gast einbindet).
- ❌ **Den Integrationsdienst „Gastdienste“ nicht aktivieren** (Hyper-V-Manager → VM → Einstellungen → Verwaltung → Integrationsdienste). Er ist der Dateikopierkanal vom Host zum Gast hinter `Copy-VMFile` / `hv_fcopy_daemon` und gehört zur selben Klasse von Isolationslecks wie freigegebene Laufwerke. Ist er aus, bleibt `hv-fcopy-daemon.service` planmäßig `inactive`.
- ❌ **„Laufwerke“ im Dialog „Lokale Ressourcen“ der erweiterten Sitzung nicht anhaken.** (In unserem Aufbau standardmäßig aus; zur Sicherheit nachprüfen.)
- ❌ **Die Zwischenablage bei langen unbeaufsichtigten Läufen nicht teilen.** Bei spontanen Sitzungen die Zwischenablage als Einbahnstraße behandeln (nur bei Bedarf vom Host in die VM) und niemals Geheimnisse darüber einfügen.
- ❌ **Kein echtes `~/.ssh`, `~/.aws`, `~/.config/gcloud`, keine Browser-Cookies, keine Exporte aus dem Passwortmanager und keine `.env`-Dateien in die VM übertragen.** Die VM als frische Benutzeridentität behandeln.

## Isolation der Identität

Die eine Regel: Nichts, dessen Schadensradius über die VM hinausreicht, gehört in die VM.

- **Git / GitHub:** eine eigene Anmeldung pro VM verwenden – entweder einen in der VM erzeugten ed25519-SSH-Schlüssel oder die Gerätecode-Anmeldung der GitHub CLI (`gh auth login -w`), die ein OAuth-Token pro VM speichert, das du unabhängig widerrufen kannst. Weder deinen persönlichen SSH-Schlüssel noch das `gh`-Token deines Hosts in die VM kopieren.
- **NPM / PyPI / cargo:** Für Installationen genügt anonymer Lesezugriff. Brauchst du Veröffentlichungsrechte, ein auf ein einzelnes Paket beschränktes Token verwenden.
- **Cloud-Zugangsdaten:** Braucht eine Aufgabe sie wirklich, für genau diese Aufgabe ein *fein granuliertes, eingeschränktes, kurzlebiges* Token erzeugen, als Umgebungsvariable setzen und danach widerrufen.
- **Docker Hub:** Musst du Images hochladen, ein persönliches Zugriffstoken verwenden, das auf das betreffende Repository beschränkt ist.
- **Anthropic-API-Schlüssel:** einen *separaten* Sandbox-API-Schlüssel verwenden (siehe [13-claude-code-in-the-vm.md](13-claude-code-in-the-vm.md)). Die Regel „keine echten Zugangsdaten in der VM“ bedeutet eigentlich „keine Zugangsdaten, deren Schadensradius über die Sandbox hinausreicht“ – ein auf die Sandbox beschränkter API-Schlüssel ist die Ausnahme, die die Regel bestätigt.

## Host-Firewall (Windows-Seite)

Um die VM vom Host abzuschirmen, brauchst du keine Anpassungen an der Host-Firewall – die VM ist ein normales Gerät im LAN, und die Windows-Firewall behandelt sie genauso wie jedes andere Gerät im LAN. Zwei Prüfungen lohnen sich einmalig:

1. **Das Netzwerkprofil der LAN-Verbindung auf „Privat“ setzen** (`Get-NetConnectionProfile`). „Öffentlich“ ist so restriktiv, dass es Dinge blockiert, die du eigentlich willst (z. B. ICMP, mDNS).
2. **Auf dem Windows-Host keine Entwicklungsserver an `0.0.0.0` binden** – stattdessen an `127.0.0.1`, damit nur der Host sie erreicht. So kann die VM nicht versehentlich (oder absichtlich) auf hostlokale Dienste zugreifen.

## Snapshot vor jedem langen unbeaufsichtigten Lauf

```powershell
.\scripts\host\snapshot.ps1 -VMName ubuntu-sandbox -Note "before-claude-task-FOO"
```

Später wiederherstellen mit `Restore-VMSnapshot -VMName ubuntu-sandbox -Name <name> -Confirm:$false`. Mit **Git-Commits in der VM** kombinieren, damit ein Zurücksetzen keine Arbeit verliert, die du behalten wolltest. Siehe [11-checkpoints-backup.md](11-checkpoints-backup.md).

## Checkliste zur Hygiene der Zwischenablage

- Nach dem Einfügen eines Tokens: `echo -n '' | xclip -selection clipboard` (oder das Terminal schließen und neu öffnen). `xclip` ist nicht vorinstalliert (`sudo apt install -y xclip`) und funktioniert nur in einer X11-Sitzung wie der von xrdp.
- Tokens nicht direkt auf der Kommandozeile eingeben (`export TOKEN=…`) – sie landen sonst in `~/.bash_history`. Stattdessen in eine Datei mit Rechten 600 schreiben und einlesen (siehe [13-claude-code-in-the-vm.md](13-claude-code-in-the-vm.md)).
- `.env`-Dateien nicht länger als nötig im Editor geöffnet lassen.
- Geheime Dateien nicht im Terminal mit `cat` ausgeben – sie bleiben im Scrollback und in den tmux-Puffern stehen.

## Wenn du mit der VM wirklich fertig bist

- Die VM anhalten und einen sauberen Stand exportieren (`Export-VM -Name ubuntu-sandbox -Path D:\backups\`) – das ist dein „Golden Image“.
- Im Alltag kannst du die laufende VM verwerfen und den Snapshot wiederherstellen – so hast du für die nächste Agenten-Aufgabe eine bekannt saubere Basis.
