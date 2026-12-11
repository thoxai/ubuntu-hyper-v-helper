# 06 — Erweiterter Sitzungsmodus (xrdp über hv_sock)

Mit dem erweiterten Sitzungsmodus spricht `vmconnect` (und jeder RDP-Client) über den Hardware-Socket-Transport von Hyper-V (`hv_sock`) mit der VM, statt den Umweg über das Netzwerk zu nehmen. Vorteile: bessere Skalierung der Auflösung, Audio, Zwischenablage und die Möglichkeit, sich zu verbinden, *bevor* die VM ein funktionierendes Netzwerk hat.

## Hilfsskript ausführen

```bash
./scripts/guest/02-install-xrdp.sh
```

Was es tut:

1. Installiert `xrdp`, `tigervnc-standalone-server` und `tigervnc-xorg-extension`.
2. Konfiguriert xrdp so, dass es sowohl auf **TCP 3389** als auch auf **`vsock://-1:3389`** lauscht (der hv_sock-Transport für die erweiterte Sitzung).
3. **Entfernt den Sitzungsblock `[Xorg]` aus `/etc/xrdp/xrdp.ini`**, damit das fehlerhafte Xorg-Backend nicht mehr der Standard ist.
4. **Ergänzt Tuning-Parameter im Abschnitt `[Xvnc]` von `/etc/xrdp/sesman.ini`** (`-CompareFB 1`, `-ZlibLevel 0`, `-geometry 1920x1080`), damit das TigerVNC-Backend eine brauchbare Bildrate liefert.
5. Erzwingt über ein kleines Wrapper-Skript `startubuntu.sh` eine GNOME-Sitzung.
6. Installiert einen PAM-Abschnitt, der den GNOME-Schlüsselbund bei der xrdp-Anmeldung entsperrt (keine Passwortabfrage pro Sitzung).
7. Setzt `vmw_vsock_vmci_transport` auf die Blacklist (vermeidet eine bekannte Verzögerung bei der Anmeldung).
8. Fixiert `xrdp`, `xorgxrdp` und die TigerVNC-Pakete mit `apt-mark hold`, damit `unattended-upgrades` die Regression nicht wieder einschleppt. Wenn du Aktualisierungen willst, hebst du das mit `sudo apt-mark unhold xrdp xorgxrdp tigervnc-standalone-server tigervnc-xorg-extension` auf.

Nach Abschluss die VM **vollständig herunterfahren** (nicht nur neu starten):

```bash
sudo poweroff
```

Hyper-V handelt den hv_sock-Kanal beim Start aus – ein vollständiges Aus- und Einschalten ist der sauberste Weg, damit der neue Transport übernommen wird.

## Verbinden

- **Vom Hyper-V-Host aus:** Hyper-V-Manager öffnen → Rechtsklick auf die VM → Verbinden. In der Symbolleiste erscheint „Erweiterte Sitzung“ – darauf klicken. Es öffnet sich ein Dialog für Auflösung und Anzeigeoptionen.
- **Von anderen Rechnern im LAN (RDP):** `mstsc` unter Windows, *Microsoft Remote Desktop* unter macOS oder *Remmina* unter Linux, jeweils auf `<LAN-IP-der-VM>:3389`. Das läuft über TCP, nicht über hv_sock – gleiche Bedienung, etwas weniger ausgefeilte Integration (die Zwischenablage hängt vom Client ab).

## Sandbox-Hygiene

Im Dialog „Optionen einblenden → Lokale Ressourcen“ von `vmconnect` **vor dem Verbinden**:

- ❌ **Laufwerke** abwählen (Laufwerksumleitung – der größte Weg für Datenabfluss).
- ❌ **Drucker**, **Smartcards**, **Anschlüsse** abwählen, sofern du sie nicht aktiv brauchst.
- ✅ **Zwischenablage** aktiviert lassen, wenn du Kopieren/Einfügen willst, sie aber als möglichen Abflusskanal betrachten – niemals Zugangsdaten einfügen.

Serverseitiges Gegenstück (sämtliche umgeleiteten Kanäle auf xrdp-Ebene sperren):

```bash
sudo sed -i 's/^allow_channels=true/allow_channels=false/' /etc/xrdp/xrdp.ini
sudo systemctl restart xrdp
```

## Fehlerbehebung

- **Schaltfläche „Erweiterte Sitzung“ ausgegraut:** Im Hyper-V-Manager → Hyper-V-Einstellungen prüfen, ob unter Server und Benutzer jeweils der erweiterte Sitzungsmodus aktiviert ist (siehe [02-host-prereqs.md](02-host-prereqs.md)).
- **Nach der Anmeldung dauerhaft schwarzer Bildschirm:** In den ersten Sekunden nach Eingabe der Zugangsdaten die Maus nicht bewegen – bekannte Race-Condition bei der GNOME-Übergabe von xrdp.
- **„Verbindung nicht möglich“ direkt nach der Installation:** Prüfen, ob `Set-VM -Name ubuntu-sandbox -EnhancedSessionTransportType HvSocket` auf dem Host ausgeführt wurde (der PowerShell-Block in [03-create-vm.md](03-create-vm.md)).
- **Leerer Desktop / keine Remote-Anmeldung möglich, während du lokal angemeldet bist:** xrdp teilt keine Sitzungen mit der lokalen Konsole. Vor der Remote-Verbindung lokal abmelden. (Seit Langem bekannte Einschränkung von xrdp.)
- **Nach einem apt-Upgrade funktioniert nichts mehr:** Konfigurationen aus `/etc/xrdp/*.bak` wiederherstellen (das Installationsskript legt sie an) und die `vsock://`-Zeile erneut eintragen. Oder das Installationsskript erneut ausführen – es ist idempotent.

## Ganz auf xrdp verzichten?

Für reine Arbeit mit Claude Code brauchst du womöglich gar keinen Desktop. Einfaches SSH + tmux ([12-tmux-workflow.md](12-tmux-workflow.md)) plus VS Code Remote-SSH ([08-vscode-remote.md](08-vscode-remote.md)) decken ~95 % der Entwicklungsarbeit ab – schneller und mit kleinerer Angriffsfläche.
