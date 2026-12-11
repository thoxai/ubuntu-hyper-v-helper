# 01 — Architekturentscheidungen

Von diesen Designentscheidungen geht der Rest des Repos aus.

| Bereich | Entscheidung | Begründung |
|---|---|---|
| VM-Generation | **Generation 2** | UEFI, schnellerer Start, moderne Geräte; Voraussetzung für die Hardware-Sockets des erweiterten Sitzungsmodus. |
| Secure-Boot-Vorlage | **Microsoft UEFI Certificate Authority** | Die Standardvorlage von Gen 2 („Microsoft Windows“) weist den Ubuntu-Shim ab. |
| Arbeitsspeicher | **Statisch / fest** (12 GB), dynamischer Arbeitsspeicher **aus** | Planbar für Docker. Das Ballooning des dynamischen Arbeitsspeichers kann Container per OOM beenden und bringt die Speicherabrechnung von Linux durcheinander. |
| Verschachtelte Virtualisierung | **Aus** | Die Linux-Docker-Engine nutzt cgroups und Namespaces, keinen Hypervisor. Nur nötig für Docker *Desktop*, WSL2 in der VM oder KVM. Bleibt sie aus, bleiben dynamischer Arbeitsspeicher und Snapshots flexibel. |
| Festplatte | **Dynamische VHDX**, 1 MB Blockgröße, 200 GB | Beste ext4-Effizienz auf dynamischen VHDX (laut veröffentlichter Empfehlung von Microsoft). |
| Dateisystem | **ext4** mit Gruppenanzahl `-G 4096` | Von Microsoft veröffentlichte Effizienzoptimierung für dynamische VHDX. |
| I/O-Scheduler | **none** (blk-mq) | Die Planung übernimmt der Hypervisor des Hosts. |
| Netzwerk-Switch | **Externer Switch auf der kabelgebundenen Netzwerkkarte des Hosts** | Der Host hängt per Kabel am Heimrouter, daher funktioniert die Bridge des externen Switches sauber (die WLAN-MAC-Einschränkung, die externe Switches auf WLAN-Hosts lahmlegt, greift hier nicht). Die VM bezieht DHCP vom Router und ist im LAN unter eigener IP erreichbar. Kein NAT, keine Portweiterleitung, kein virtueller Router nötig. |
| Remotekonsole | **Erweiterter Sitzungsmodus über xrdp + hv_sock**, TigerVNC-Backend | Beste Leistung Stand 2025/2026 (das Xorg-Backend hat seit Februar 2025 eine Regression). |
| IDE für die Remote-Entwicklung | **VS Code Remote-SSH** | Läuft über denselben SSH-Weg; installiert vscode-server automatisch in der VM; glibc 2.39 von Ubuntu 24.04 liegt deutlich über der Mindestversion 2.28. |
| Prüfpunkte | **Produktionsprüfpunkte**, automatische Prüfpunkte **deaktiviert** | Anwendungskonsistent über das fs-freeze von Linux; automatische Prüfpunkte fressen Speicherplatz und können den Zustand von Docker-Volumes durcheinanderbringen. |
| Docker | **Docker CE / Engine** aus dem offiziellen apt-Repository | Keine verschachtelte Virtualisierung nötig; läuft nahezu mit nativer Geschwindigkeit. |
| Gast-Firewall | **`ufw` bleibt inaktiv** (Ubuntu-Standard) | Die VM muss im LAN auf jedem Port erreichbar sein, an den sich eine Anwendung bindet (SSH, RDP, Entwicklungsserver auf beliebigen Ports). Ausgehende Filterung nach Port/Protokoll passt nicht zum Bedrohungsmodell der Agenten-Isolation – wer einen Internet-Notausschalter möchte, trennt den vSwitch der VM im Hyper-V-Manager. Siehe [10-sandbox-hardening.md](10-sandbox-hardening.md). |

## Warum die verschachtelte Virtualisierung aus bleibt

Verschachtelte Virtualisierung wird in zahllosen Blogbeiträgen unnötig empfohlen. Gebraucht wird sie nur, wenn im Gast ein Hypervisor laufen soll. Die Docker-Engine unter Linux ist kein Hypervisor – sie besteht lediglich aus isolierten Prozessen. Ohne verschachtelte Virtualisierung bleiben dynamischer Arbeitsspeicher und Größenänderungen zur Laufzeit möglich, und man vermeidet die Falle „Zum Ändern des Arbeitsspeichers muss die VM ausgeschaltet sein“.

## Referenzwerte

| Variable | Standardwert | Verwendet in |
|---|---|---|
| VM-Name | `ubuntu-sandbox` | Dokumentation und `snapshot.ps1` |
| Arbeitsspeicher | `12 GB` statisch | manuelles Anlegen der VM im Hyper-V-Manager |
| vCPUs | `4` | manuelles Anlegen der VM |
| Festplatte | `200 GB` dynamische VHDX, 1 MB Blockgröße | manuelles Anlegen der VM |
| Switch | `External-Wired` (extern, an die kabelgebundene Netzwerkkarte des Hosts gebunden) | manuelles Anlegen im Hyper-V-Manager |
| LAN-IP der VM | DHCP vom Heimrouter (für Stabilität im Router reservieren) | NetworkManager (automatisch) |

### Optionale Windows-VM ([14-windows-vm.md](14-windows-vm.md))

| Variable | Standardwert | Verwendet in |
|---|---|---|
| VM-Name | `windows-sandbox` | [14-windows-vm.md](14-windows-vm.md) und `snapshot.ps1 -VMName` |
| Arbeitsspeicher | `12 GB` statisch (16 GB mit Visual Studio) | manuelles Anlegen der VM |
| vCPUs | `4` | manuelles Anlegen der VM |
| Festplatte | `150 GB` dynamische VHDX, Standard-Blockgröße | manuelles Anlegen der VM |
| Secure-Boot-Vorlage / TPM | `Microsoft Windows` / vTPM an | manuelles Anlegen der VM |
| Switch | `External-Wired` (derselbe wie für die Ubuntu-VM) | Hyper-V-Manager |
| Arbeitskonto | lokaler Standardbenutzer `dev` (ohne Administratorrechte) | [14-windows-vm.md](14-windows-vm.md) |
| Gast-Firewall | Windows-Firewall an, Profil „Privat“, Ports gezielt freigeben | [14-windows-vm.md](14-windows-vm.md) |

Wenn du einen dieser Werte änderst, passe auch [03-create-vm.md](03-create-vm.md) und [05-networking.md](05-networking.md) (bzw. für die Windows-VM [14-windows-vm.md](14-windows-vm.md)) an, damit die Dokumentation stimmt.
