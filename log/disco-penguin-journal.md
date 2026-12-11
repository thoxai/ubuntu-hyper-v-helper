# Installationsnotizen für disco-penguin

Test-VM für den ersten echten Durchlauf der Gast-Skripte von Anfang bis Ende. Die VM selbst wurde von Hand nach einer leicht fehlerhaften früheren Fassung der Dokumentation angelegt; jetzt führen wir die Gast-Skripte der Reihe nach aus und halten fest, was tatsächlich passiert.

## Vor dem Bootstrap

Von Hand installiert, bevor irgendein Skript aus dem Repo aufgerufen wurde:

```bash
sudo apt update && apt-get full-upgrade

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

