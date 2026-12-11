# 05 — Netzwerk: externer Switch auf der kabelgebundenen Netzwerkkarte des Hosts

Ziel: Die VM erscheint als normales Gerät in deinem Heimnetz und hat eine eigene, vom Router vergebene IP-Adresse. Von jedem anderen Rechner im Haus ist sie mit `ssh benutzer@<vm-ip>` erreichbar. Kein NAT, keine Portweiterleitung, kein virtueller Router.

## So funktioniert der externe Switch

Der externe vSwitch von Hyper-V verbindet die virtuelle Netzwerkkarte der VM per Bridge mit deinem physischen Ethernet. Dein Heimrouter sieht die VM als weiteres Gerät im LAN und vergibt ihr per DHCP eine Adresse. Für alle anderen Rechner im LAN ist die VM einfach eine IP-Adresse.

Das klappt reibungslos, weil der überbrückte Adapter auf dem Host **kabelgebundenes Ethernet** ist. Die berüchtigte Falle „WLAN blockiert überbrückte MAC-Adressen“, an der externe Switches auf WLAN-Hosts scheitern, greift hier nicht.

## A. Externen Switch anlegen (Hyper-V-Manager)

1. Hyper-V-Manager → rechter Bereich: **Manager für virtuelle Switches…**
2. **Neuer virtueller Netzwerkswitch** → **Extern** wählen → **Virtuellen Switch erstellen**.
3. Name: `External-Wired`.
4. Verbindungstyp: **Externes Netzwerk** → im Auswahlmenü den kabelgebundenen Ethernet-Adapter wählen.
5. **Gemeinsames Verwenden dieses Netzwerkadapters für das Verwaltungsbetriebssystem zulassen** anhaken (damit der Host sein Netzwerk behält).
6. **OK**.

Windows trennt kurz (~1–2 s) die Netzwerkverbindung des Hosts, während die Netzwerkkarte neu gebunden wird. Nicht von einem Rechner aus erledigen, auf den du per Remotezugriff verbunden bist.

## B. VM mit dem neuen Switch verbinden

Im Hyper-V-Manager → Rechtsklick auf die VM → **Einstellungen…** → **Netzwerkkarte** → Auswahlmenü „Virtueller Switch“ → **External-Wired** → **OK**.

(Alternativ als PowerShell-Einzeiler: `Get-VMNetworkAdapter -VMName ubuntu-sandbox | Connect-VMNetworkAdapter -SwitchName "External-Wired"`.)

## C. In der VM: DHCP-Adresse beziehen

Das erledigt NetworkManager automatisch, sobald der Adapter aktiv ist. Wenn die VM fertig gestartet ist, die IP-Adresse so prüfen:

```bash
ip -4 addr show | awk '/inet /{print $2}'
```

Du solltest etwas wie `192.168.1.42/24` sehen (je nach deinem Heimnetz-Subnetz).

## D. IP-Adresse stabil halten

Bei langer Laufzeit kann DHCP die Adresse neu vergeben. Lege die Adresse fest, damit SSH-Konfigurationen und Lesezeichen nicht brechen. **Eine** der folgenden Varianten:

- **DHCP-Reservierung im Router** (empfohlen): Auf der Verwaltungsseite des Routers → DHCP- bzw. LAN-Einstellungen → eine Reservierung für die MAC-Adresse der VM anlegen. Die MAC-Adresse erfährst du in der VM mit `ip link show | awk '/link\/ether/{print $2}'` (die der eth-artigen Schnittstelle).
- **Statische IP in NetworkManager**: Einstellungen → Netzwerk → kabelgebundener Adapter → ⚙ → IPv4 → Manuell. Eine IP **außerhalb** des DHCP-Bereichs deines Routers wählen, um Konflikte zu vermeiden. Gateway und DNS auf die IP des Routers setzen.

## E. Von jedem Gerät im LAN verbinden

```bash
ssh deinbenutzer@<vm-ip>
```

Das war's. Derselbe Weg funktioniert vom Host, vom WLAN-Laptop, vom Smartphone (Termius / iSH) usw. – von allem, was in deinem Heimnetz hängt.

## F. Anwendungen erreichen, die in der VM laufen

Jeder Entwicklungsserver und jeder Container-Port in der VM ist im LAN unter `http://<vm-ip>:<port>` (bzw. mit dem jeweiligen Protokoll) erreichbar, sofern zwei Bedingungen erfüllt sind:

1. **Der Dienst ist an `0.0.0.0` gebunden, nicht an `127.0.0.1`.** Viele Entwicklungsserver lauschen standardmäßig nur auf Loopback – die Freigabe ins LAN muss man ausdrücklich einschalten:
   - Next.js / Vite: `next dev -H 0.0.0.0` / `vite --host 0.0.0.0`.
   - Node `http.createServer(...).listen(3000)` (ohne Host-Argument) bindet bereits an `0.0.0.0`.
   - Python `http.server`: `python3 -m http.server 3000 --bind 0.0.0.0`.
   - Docker: `-p 3000:3000` veröffentlicht bereits auf `0.0.0.0`, sofern du nicht `-p 127.0.0.1:3000:3000` angibst.
2. **Nichts anderes blockiert den Port.** `ufw` ist in der VM bewusst inaktiv – es gibt keine Gast-Firewall, in die man Löcher bohren müsste. Lauscht ein Port auf `0.0.0.0`, erreicht ihn das LAN. Das ist Absicht (siehe [10-sandbox-hardening.md](10-sandbox-hardening.md)); wenn du die VM abschotten willst, trenne ihren vSwitch im Hyper-V-Manager, statt dich mit einer Port-Allowlist herumzuschlagen.

Die LAN-IP der VM findest du in der VM mit `hostname -I` (oder `ip -4 addr show`).

## Hinweise

- **Sandbox-Isolation** – Hängt die VM im LAN, kann sie jedes andere Gerät im LAN erreichen (Verwaltungsseite des Routers, NAS, IoT usw.). Die Sandbox-Grenzen, auf die wir uns verlassen, sind (a) *keine Host-Zugangsdaten in der VM*, (b) *keine vom Host freigegebenen Laufwerke oder Zwischenablagen bei unbeaufsichtigten Läufen* und (c) die Windows-Firewall auf dem Host mit dem Netzwerkprofil „Privat“. Siehe [10-sandbox-hardening.md](10-sandbox-hardening.md). Soll die VM nicht mit anderen Geräten im LAN sprechen können, segmentiere am Router (VLAN / Gastnetz) – eine einmalige Änderung am Router, außerhalb dieses Repos.
