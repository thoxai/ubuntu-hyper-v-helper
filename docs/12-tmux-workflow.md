# 12 — tmux-Arbeitsablauf

Das Prinzip: **ein dauerhaft laufender tmux-Server in der VM**, an den du dich von jedem Rechner in deinem LAN per SSH anhängst.

## Einmalige Einrichtung

- Das Bootstrap-Skript installiert `tmux` bereits.
- Die SSH-Konfiguration aus [08-vscode-remote.md](08-vscode-remote.md) ermöglicht `ssh ubuntu-sandbox` von jedem Client.

## Täglicher Ablauf

```bash
# Von einem beliebigen Rechner im LAN:
ssh ubuntu-sandbox

# In der VM:
tmux new -s work          # beim ersten Mal
# ... arbeiten ...
# Strg-b d                # abhängen (die Sitzung läuft weiter)
exit                      # SSH-Verbindung schließen

# Später, von einem anderen Rechner:
ssh ubuntu-sandbox
tmux ls                   # Sitzungen auflisten
tmux attach -t work       # wieder anhängen
```

Die VM hält die Sitzung über SSH-Abbrüche und Neustarts *deines Clients* hinweg am Leben – mit `tmux-resurrect` (siehe unten) sogar über Neustarts der VM.

## Nützliche Aliase (`~/.bashrc` in der VM)

```bash
alias tn='tmux new -s'
alias ta='tmux attach -t'
alias tl='tmux ls'
alias td='tmux detach'
```

## Eine angenehmere Konfiguration (`~/.tmux.conf` in der VM)

```tmux
# Strg-a wie bei screen verwenden (optional)
set -g prefix C-a
unbind C-b
bind C-a send-prefix

# Maus, längerer Verlauf, True Color
set -g mouse on
set -g history-limit 100000
set -g default-terminal "tmux-256color"
set -ga terminal-overrides ",xterm-256color:Tc"

# Sinnvolle Tastenkürzel zum Teilen von Fenstern/Bereichen
bind | split-window -h
bind - split-window -v

# Statusleiste zeigt den Hostnamen, damit du weißt, wo du bist
set -g status-right "#h | %Y-%m-%d %H:%M"
```

## VM-Neustarts überstehen

`tmux-resurrect` + `tmux-continuum` ergänzen, damit Sitzungen alle 15 Minuten automatisch gespeichert und bei der nächsten Anmeldung automatisch wiederhergestellt werden:

```bash
git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm
cat >> ~/.tmux.conf <<'EOF'
set -g @plugin 'tmux-plugins/tpm'
set -g @plugin 'tmux-plugins/tmux-resurrect'
set -g @plugin 'tmux-plugins/tmux-continuum'
set -g @continuum-restore 'on'
set -g @continuum-save-interval '15'
run '~/.tmux/plugins/tpm/tpm'
EOF
# In tmux: Präfix + I, um die Plugins zu installieren
```

## Lang laufende Agenten-Läufe

Muster, um Claude Code eine Stunde lang selbstständig arbeiten zu lassen:

```bash
ssh ubuntu-sandbox
tmux new -s claude
cd ~/projects/whatever
claude --dangerously-skip-permissions "implement the feature in TODO.md"
# Strg-b d zum Abhängen -- es läuft weiter
```

Später von jedem Rechner im LAN wieder anhängen: `ssh ubuntu-sandbox` → `tmux attach -t claude`.

## Tipp für Zuverlässigkeit: die SSH-Verbindung gesprächig halten

Steht bereits im empfohlenen `~/.ssh/config`-Block (`ServerAliveInterval 30`). Ohne diese Einstellung bricht ein Laptop im Ruhezustand oder ein wackeliger Access Point die SSH-Verbindung stillschweigend ab – tmux läuft zwar weiter, aber das merkst du erst beim nächsten Anhängen.
