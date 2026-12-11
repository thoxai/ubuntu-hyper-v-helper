# Installationsnotizen für disco-penguin

Test-VM für den ersten echten Durchlauf der Gast-Skripte von Anfang bis Ende. Die VM selbst wurde von Hand nach einer leicht fehlerhaften früheren Fassung der Dokumentation angelegt; jetzt führen wir die Gast-Skripte der Reihe nach aus und halten fest, was tatsächlich passiert.

## Vor dem Bootstrap

Von Hand installiert, bevor irgendein Skript aus dem Repo aufgerufen wurde:

```bash
sudo apt update && sudo apt-get full-upgrade

# Diese Befehle verhindern, dass der Desktop sich im Leerlauf automatisch sperrt.
gsettings set org.gnome.desktop.screensaver lock-enabled false
gsettings set org.gnome.desktop.session idle-delay 0
gsettings set org.gnome.settings-daemon.plugins.power sleep-inactive-ac-timeout 0
gsettings set org.gnome.settings-daemon.plugins.power sleep-inactive-battery-timeout 0

sudo apt install -y git
git clone https://github.com/Reliable-Collaboration/ubuntu-hyper-v-helper.git


sudo apt install curl -y
curl -fsSL https://claude.ai/install.sh | bash
```

Hinweise zu diesem Durchlauf:

- Ohne Bildschirmsperre ist die lokale VM-Konsole für jeden zugänglich, der den Host bedient. Das ist nur vertretbar, solange der Windows-Host selbst gesperrt wird.
- `curl … | bash` führt ein Skript ungeprüft aus. Wer vorsichtiger sein will, lädt es zuerst herunter, liest es und führt es dann aus.
- Hier wurde Claude Code über den nativen Installer installiert, `05-install-claude-code.sh` installiert es zusätzlich per npm. Dann gibt es zwei Installationen; welche startet, hängt von der Reihenfolge in `PATH` ab (`which -a claude`).

