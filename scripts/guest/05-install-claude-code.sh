#!/usr/bin/env bash
# Node.js 22 LTS + Claude Code global installieren, mit einer für die Sandbox passenden
# Start-~/.claude/settings.json (Audit-Hook an, automatische Aktualisierungen an).
# Idempotent.

set -euo pipefail

if [[ $EUID -eq 0 ]]; then
    echo "Bitte mit dem normalen Benutzerkonto ausführen, nicht als root. Das Skript verwendet sudo, wo nötig." >&2
    exit 1
fi

NODE_MAJOR="${NODE_MAJOR:-22}"

# 1. Node.js
if ! command -v node >/dev/null || [[ "$(node -v | sed 's/^v\([0-9]*\).*/\1/')" -lt "$NODE_MAJOR" ]]; then
    echo "==> Node.js $NODE_MAJOR LTS von NodeSource installieren"
    sudo apt-get update
    sudo apt-get install -y ca-certificates curl gnupg
    sudo install -m 0755 -d /etc/apt/keyrings
    if [[ ! -f /etc/apt/keyrings/nodesource.gpg ]]; then
        curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key | \
            sudo gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg
    fi
    echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_${NODE_MAJOR}.x nodistro main" | \
        sudo tee /etc/apt/sources.list.d/nodesource.list >/dev/null
    sudo apt-get update
    sudo apt-get install -y nodejs
else
    echo "==> Node $(node -v) bereits installiert, NodeSource-Einrichtung wird übersprungen"
fi

echo "==> jq installieren (wird vom Audit-Hook weiter unten verwendet)"
sudo apt-get install -y jq

# 2. Claude Code
# Globale npm-Installationen ohne sudo ermöglichen, indem der Benutzer ein eigenes Präfix erhält.
NPM_PREFIX="$HOME/.npm-global"
mkdir -p "$NPM_PREFIX"
npm config set prefix "$NPM_PREFIX"

if ! grep -q "$NPM_PREFIX/bin" "$HOME/.bashrc" 2>/dev/null; then
    echo "export PATH=\"$NPM_PREFIX/bin:\$PATH\"" >> "$HOME/.bashrc"
fi
export PATH="$NPM_PREFIX/bin:$PATH"

echo "==> @anthropic-ai/claude-code installieren (neueste Version)"
npm install -g @anthropic-ai/claude-code

# 3. Start-~/.claude/settings.json
mkdir -p "$HOME/.claude"
SETTINGS="$HOME/.claude/settings.json"

if [[ -f "$SETTINGS" ]]; then
    echo "==> $SETTINGS existiert bereits - wird nicht verändert"
else
    echo "==> Start-$SETTINGS schreiben"
    cat > "$SETTINGS" <<'JSON'
{
  "autoUpdates": true,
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
JSON
fi

# 4. Praktischer Alias
if ! grep -q "alias cc=" "$HOME/.bashrc" 2>/dev/null; then
    echo "alias cc='claude --dangerously-skip-permissions'" >> "$HOME/.bashrc"
fi

# 5. ~/projects existiert
mkdir -p "$HOME/projects"

cat <<EOM

Claude Code installiert:  $(command -v claude || echo '(noch nicht im PATH - neue Shell öffnen)')
Version:                  $(claude --version 2>/dev/null || echo '(neue Shell öffnen, dann erneut ausführen: claude --version)')

NÄCHSTE SCHRITTE:

1) Eine neue Shell öffnen (oder 'source ~/.bashrc'), damit das npm-bin-Verzeichnis im PATH ist:
       source ~/.bashrc

2) Anmelden. Eine Variante wählen:

   a) EMPFOHLEN: in der Anthropic Console einen SEPARATEN API-Schlüssel
      namens 'sandbox-vm' anlegen (damit du ihn unabhängig von deinem
      persönlichen Schlüssel widerrufen kannst) und dann exportieren:
          echo 'export ANTHROPIC_API_KEY="sk-ant-..."' >> ~/.bashrc
          source ~/.bashrc

   b) Interaktive Anmeldung (falls deine CLI-Version das unterstützt):
          claude auth login

3) Funktionstest:
       cd ~/projects && mkdir hello && cd hello && git init
       claude "Erstelle eine hello.py, die Hallo aus der Sandbox ausgibt"

4) Für lange unbeaufsichtigte Läufe tmux + den Alias verwenden:
       tmux new -As claude
       cc "Setze den nächsten Punkt aus TODO.md um"
       # Strg-b d zum Abhängen; später von jedem Client wieder anhängen

Das Audit-Log aller Bash-Befehle, die Claude ausführt, liegt unter:  ~/.claude/audit-bash.log

Den vollständigen täglichen Ablauf beschreibt docs/13-claude-code-in-the-vm.md.
EOM
