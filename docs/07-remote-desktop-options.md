# 07 — Remotedesktop- und Überwachungsoptionen

Neben `vmconnect` (der eingebauten Konsole des Hyper-V-Managers) die Optionen, die du für diese Sandbox-VM von anderen Geräten im LAN aus tatsächlich nutzen wirst.

## Kurzfassung

- **xrdp** für den eigentlichen Remotedesktop (installiert in [06-enhanced-session.md](06-enhanced-session.md)).
- **Ein beliebiger RDP-Client**, um ihn zu erreichen: `mstsc` unter Windows, *Microsoft Remote Desktop* unter macOS, *Remmina* unter Linux, *RD Client* unter iOS/Android. Auf `<LAN-IP-der-VM>:3389` richten.
- **VS Code Remote-SSH** zum Bearbeiten von Dateien und Ausführen von Befehlen ([08-vscode-remote.md](08-vscode-remote.md)) – meist schneller als die Bedienung einer grafischen Oberfläche.

Du wählst nicht eines davon aus – du kombinierst sie: xrdp + beliebiger RDP-Client für „Desktop sehen“, VS Code Remote-SSH für „bearbeiten und ausführen“, tmux + SSH für „lang laufende Shells“.

## Warum xrdp statt GNOME Remote Desktop unter Ubuntu 24.04

Der eingebaute RDP-Server von GNOME hängt sich an die *aktuell angemeldete Konsolensitzung* – in der VM müsste also jemand lokal angemeldet sein, und es ist nur eine Sitzung möglich. Für eine weitgehend kopflose Sandbox-VM ist xrdp die richtige Wahl; es startet für jede RDP-Anmeldung eine eigene Sitzung.

## Zugriffsmuster in Schichten

```
   ┌─────────────────┐   ┌─────────────────┐   ┌─────────────────┐
   │ Host (Kabel)    │   │ Laptop (WLAN)   │   │ Handy / Tablet  │
   │ Hyper-V-Manager │   │ mstsc / Remmina │   │ RD Client       │
   │ + VS Code RSH   │   │ + VS Code RSH   │   │                 │
   └────────┬────────┘   └────────┬────────┘   └────────┬────────┘
            │                     │                     │
            └─────────────────────┼─────────────────────┘
                     Heimnetz (ein Subnetz)
                                  │
                                  ▼
                   ┌──────────────────────────┐
                   │ Ubuntu-24.04-VM          │
                   │ <IP vom Router>          │
                   │ vSwitch External-Wired   │ ◀─ xrdp (3389)
                   │                          │ ◀─ openssh (22)
                   │                          │ ◀─ beliebiger App-Port
                   └──────────────────────────┘
```

Die VM ist einfach ein weiteres Gerät im LAN. Clients sprechen sie über ihre LAN-IP an (oder über ihren Hostnamen, falls dein Router lokales DNS bereitstellt).

## Überwachung vom Host aus, ohne einen Desktop zu öffnen

- `ssh deinbenutzer@<vm-ip> 'top -b -n1'` von überall im LAN.
- `Get-VM ubuntu-sandbox | Select State,Uptime` auf dem Host, um zu sehen, ob sie läuft.
