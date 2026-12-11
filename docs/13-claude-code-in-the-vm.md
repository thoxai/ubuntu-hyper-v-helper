# 13 — Claude Code in der Sandbox-VM ausführen

Hier zahlt sich der Rest dieses Repos aus. Die VM ist so gebaut, dass du Claude Code mit `--dangerously-skip-permissions` laufen lassen kannst, ohne dir nachts Sorgen um deinen Host zu machen.

## Kurzfassung: täglicher Ablauf

```bash
# von einem beliebigen Client im LAN (Host / WLAN-Laptop / usw.)
ssh ubuntu-sandbox

# in der VM
tmux new -As claude            # benannte Sitzung, an die du dich von überall wieder anhängen kannst
cd ~/projects/some-repo
claude --dangerously-skip-permissions
```

Vor jeder größeren Aufgabe: auf dem Host einen Snapshot anlegen (`scripts/host/snapshot.ps1`). Danach: den Diff in VS Code Remote-SSH prüfen, Tests ausführen und entscheiden, ob du behältst, committest oder den Snapshot zurückspielst.

## 1. Installation

[`scripts/guest/05-install-claude-code.sh`](../scripts/guest/05-install-claude-code.sh) ausführen. Es:

1. Installiert **Node.js 22 LTS** von NodeSource (das `nodejs`-Paket von Ubuntu 24.04 ist älter, als Claude Code es erwartet).
2. Installiert `@anthropic-ai/claude-code` global mit `npm`, und zwar mit einem benutzereigenen npm-Präfix unter `~/.npm-global`, damit globale Installationen kein `sudo` brauchen.
3. Legt eine Start-`~/.claude/settings.json` mit für die Sandbox passenden Standardwerten an (automatische Aktualisierungen an, Audit-Hook an). `~/.claude` erhält die Rechte 700, das Audit-Log 600.
4. Legt `~/projects/` an, falls es fehlt.
5. Legt `~/.config/anthropic.env` (Rechte 600) für den API-Schlüssel an und lässt `~/.bashrc` diese Datei einlesen.
6. Gibt die Anleitung zur Anmeldung aus.

Prüfen (in einer neuen Shell, nachdem das Skript fertig ist):

```bash
claude --version
which claude
```

## 2. Anmelden

Es gibt mehrere Möglichkeiten – wähle, was zu deiner Abrechnung passt:

- **Anthropic-API-Schlüssel (empfohlen für die Sandbox):** In der Anthropic Console einen *separaten* API-Schlüssel anlegen, etwa mit dem Namen `sandbox-vm`, damit du ihn unabhängig von deinem persönlichen Schlüssel widerrufen kannst. Mit einem Editor in `~/.config/anthropic.env` eintragen (vom Installationsskript mit Rechten 600 angelegt und von `~/.bashrc` eingelesen):

  ```bash
  nano ~/.config/anthropic.env
  # Inhalt:
  export ANTHROPIC_API_KEY="sk-ant-..."
  ```

  Den Schlüssel nicht per `echo … >> ~/.bashrc` oder `export …` direkt auf der Kommandozeile setzen – sonst steht er im Klartext in `~/.bash_history`. Die Datei nie in ein Git-Repository committen.

- **Interaktive Anmeldung über `claude`:** siehe `claude --help` / `claude /login` – die CLI entwickelt sich schnell weiter.

**Warum ein separater Schlüssel:** Stellt Claude Code in der Sandbox etwas Dummes an (oder gelangt ein Token per Prompt-Injection nach außen), widerrufst du den Sandbox-Schlüssel mit einem Klick, und dein Arbeitsablauf auf dem Host bleibt unberührt.

> **Abgleich mit [10-sandbox-hardening.md](10-sandbox-hardening.md):** Dort heißt es „keine echten Zugangsdaten in der VM“. Der Anthropic-API-Schlüssel hier ist ein *separater, auf die Sandbox beschränkter* Zugang, dessen einziger Zweck es ist, in der VM zu liegen – die Ausnahme, die die Regel bestätigt. Eigentlich lautet die Regel: „Keine Zugangsdaten in die VM, deren Schadensradius über die Sandbox hinausreicht.“ Dein *persönlicher* API-Schlüssel, dein echter GitHub-SSH-Schlüssel, deine AWS-Zugangsdaten – die bleiben draußen. Ein Wegwerf-Schlüssel für die Sandbox ist in Ordnung.

## 3. Einstellungen: `~/.claude/settings.json`

Das Installationsskript schreibt eine Startdatei. Mit Anmerkungen:

```jsonc
{
  // Claude aktuell halten - eine manuelle Aufgabe weniger auf einer Sandbox, die du oft zurücksetzt.
  "autoUpdates": true,

  // Mit Hooks kannst du Tool-Aufrufe beobachten und eingreifen. Wir nutzen einen, um
  // jeden Bash-Befehl, den Claude ausführt, in eine Logdatei zu schreiben, die du später durchsuchen kannst.
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Bash",
        "hooks": [
          {
            "type": "command",
            "command": "jq -r --arg ts \"$(date -Iseconds)\" '\"\\($ts) \\(.tool_input.command)\"' >> ~/.claude/audit-bash.log"
          }
        ]
      }
    ]
  }
}
```

Passe sie nach und nach an. Nützliche Ergänzungen:

- **Modellwahl:** ein Feld `"model"` hinzufügen, wenn du dich auf ein bestimmtes Claude-Modell festlegen willst, statt dass sich der Standard der CLI unbemerkt ändert.
- **Berechtigungs-Allowlist:** Auch wenn du hier meist mit `--dangerously-skip-permissions` arbeitest, kann der Block `permissions` festhalten, was du ohne Nachfrage *erlauben würdest* – für die seltenen Fälle, in denen du ohne dieses Flag arbeitest. Das aktuelle Schema steht in der offiziellen Dokumentation von Claude Code.
- **Stop- / SubagentStop-Hooks:** Desktop-Benachrichtigungen auslösen, in Slack posten usw., wenn ein lang laufender Agent fertig ist.

Für alles über einfache Anpassungen hinaus frag Claude Code selbst (`/config` oder `/help`) – das Schema entwickelt sich weiter.

Das Audit-Log enthält jeden Befehl im Klartext – also auch Tokens, die in einem Befehl vorkommen. Es ist deshalb nur für deinen Benutzer lesbar; gib es nicht ungeprüft weiter. Es wächst endlos; rotiere es gelegentlich:

```bash
mv ~/.claude/audit-bash.log ~/.claude/audit-bash.log.$(date +%Y%m%d)
gzip ~/.claude/audit-bash.log.*
install -m 600 /dev/null ~/.claude/audit-bash.log
```

## 4. Gedächtnis auf Projektebene: `CLAUDE.md`

Claude Code lädt automatisch eine `CLAUDE.md` im Projektwurzelverzeichnis (und durchsucht die übergeordneten Verzeichnisse). Halte darin die Projektkonventionen fest, die Claude nicht allein aus dem Code ableiten kann:

```markdown
# CLAUDE.md

## Ausführen / Bauen / Testen
- Installieren: `pnpm install`
- Entwickeln:   `pnpm dev` (läuft auf localhost:3000)
- Bauen:        `pnpm build`
- Testen:       `pnpm test` (vitest, im CI ohne Watch-Modus)
- Linten:       `pnpm lint --fix`

## Konventionen
- Überall TypeScript im Strict-Modus.
- Alle API-Routen unter `src/app/api/`.
- DB-Migrationen liegen in `db/migrations/` - bestehende Migrationen nie bearbeiten, sondern eine neue anlegen.
- Offensichtlichen Code nicht kommentieren; nur das nicht offensichtliche *Warum* dokumentieren.

## Außerhalb des Umfangs
- Verzeichnisse `vendor/` und `generated/` nicht anfassen.
- Keine neuen npm-Abhängigkeiten hinzufügen, ohne in der Antwort darauf hinzuweisen.
```

Halte sie kurz. Lange Prompts verwässern die Aufmerksamkeit.

## 5. Das Muster für selbstständige Läufe

Für lange unbeaufsichtigte Aufgaben (der eigentliche Grund für die Sandbox):

```bash
ssh ubuntu-sandbox
tmux new -As claude
cd ~/projects/the-repo
git status                                    # sauberen Arbeitsbaum prüfen
git checkout -b experiment/$(date +%s)        # damit du ihn leicht verwerfen kannst
claude --dangerously-skip-permissions \
  "Lies TODO.md und setze die erste Aufgabe vollständig um, einschließlich Tests."
# Strg-b d        # abhängen -- die Sitzung läuft weiter
```

Von jedem anderen Rechner im LAN wieder anhängen: `ssh ubuntu-sandbox` → `tmux attach -t claude`.

Für *wiederkehrende* selbstständige Läufe kann der Agent mit dem Befehl `/loop` von Claude Code einen Prompt nach Zeitplan erneut ausführen, und mit `/schedule` legst du cron-ähnliche Auslöser an. Praktisch für Dinge wie „prüfe alle 4 Stunden offene PRs und antworte auf Review-Kommentare“. Beides sollte nur in dieser Sandbox-VM genutzt werden.

## 6. Arbeiten mit VS Code Remote-SSH

Zwei Muster funktionieren gut:

### A. Claude Code als VS-Code-Erweiterung (Installation im Arbeitsbereich)

- In einem VS-Code-Remote-SSH-Fenster in der VM die Erweiterung Claude Code installieren.
- Bei der Nachfrage als **Arbeitsbereich** (nicht UI) installieren – für das Sandbox-Modell ist das nicht verhandelbar. Eine UI-Installation würde den Agenten auf deinem Host ausführen.
- Über das Chat-Panel steuern; die Erweiterung liest `CLAUDE.md` und `.claude/settings.json` aus dem Arbeitsbereich.

### B. Claude Code im integrierten Terminal

- Ein Remote-SSH-Terminal öffnen (es läuft in der VM).
- Direkt `claude --dangerously-skip-permissions` ausführen.
- Die Ausgabe im Terminal verfolgen, während du in benachbarten Tabs Dateien liest und bearbeitest.

Bei beiden bleiben die Dateien in der VM, der Agent läuft in der VM, und nur die Editor-Oberfläche liegt auf deinem Client. Diffs, Terminals, Debug-Sitzungen und weitergeleitete Ports laufen alle in der VM.

## 7. Arbeiten mit tmux + SSH (ohne GUI)

Für die reine Terminalnutzung reicht der obige Ablauf. Ein paar Annehmlichkeiten dazu:

- Ein Shell-Alias für den üblichen Aufruf: `alias cc='claude --dangerously-skip-permissions'` (das Installationsskript legt ihn bereits an).
- Eine tmux-Konfiguration, die Neustarts übersteht ([12-tmux-workflow.md](12-tmux-workflow.md) behandelt `tmux-resurrect`).

## 8. Wiederherstellung: wenn etwas schiefgeht

Der Schadensradius ist planmäßig **die VM**. Wiederherstellungsoptionen, vom günstigsten zum aufwendigsten:

1. **Den Experiment-Branch zurücksetzen:** `git reset --hard origin/main && git clean -fd` – schnell, installierte Abhängigkeiten bleiben erhalten.
2. **Den Arbeitsstand auf den Snapshot zurücksetzen, den du vor dem Lauf angelegt hast:** siehe [11-checkpoints-backup.md](11-checkpoints-backup.md). Alles seit dem Snapshot nicht Committete geht verloren.
3. **Den Projekt-Klon löschen und neu klonen:** `rm -rf ~/projects/the-repo && git clone …`.
4. **Die gesamte VM auf einen sauberen Basis-Snapshot zurücksetzen** (das Muster „Golden Export“).

Der Agent **kann nicht** auf die Dateien deines Hosts, deine echten SSH-Schlüssel, deine Browser-Cookies oder deine Cloud-Zugangsdaten zugreifen – *vorausgesetzt, du hast die Regel „keine echten Zugangsdaten in die VM“* aus [10-sandbox-hardening.md](10-sandbox-hardening.md) befolgt und einen separaten Sandbox-API-Schlüssel von Anthropic verwendet. Andere Geräte in deinem Heimnetz *kann* er erreichen; ist dir das wichtig, segmentiere am Router (VLAN / Gastnetz).

## 9. Was du in der Sandbox-VM vermeiden solltest

- ❌ Kein `gh auth login` mit deinem echten GitHub-Benutzer in der VM. Stattdessen ein eigenes Konto `du-sandbox`, ein fein granuliertes PAT oder die Gerätecode-Anmeldung pro VM (`gh auth login -w`) verwenden, die ein unabhängig widerrufbares Token speichert.
- ❌ Deine `~/.ssh/id_*`-Schlüssel nicht „nur der Bequemlichkeit halber“ in die VM kopieren.
- ❌ Kein `gcloud auth application-default login` mit deinem echten Konto.
- ❌ Keine freigegebenen Hyper-V-Laufwerke und keine Laufwerksumleitung in der erweiterten Sitzung aktivieren.
- ❌ `claude` nach Tests in der VM nicht *auf dem Host* ausführen – ein typischer Fehler aus Gewohnheit. Wer eine Absicherung will, legt auf dem Host einen Alias `claude` an, der den Hinweis „nutze die VM“ ausgibt.

## 10. Weiterführendes

- Dokumentation von Claude Code: https://docs.claude.com/en/docs/claude-code (das aktuelle Schema für Einstellungen und Berechtigungen steht auf der offiziellen Website)
- Härtungs-Checkliste dieses Repos: [10-sandbox-hardening.md](10-sandbox-hardening.md)
- Funktionsweise von Snapshots und Wiederherstellung: [11-checkpoints-backup.md](11-checkpoints-backup.md)
