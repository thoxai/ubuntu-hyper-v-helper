# 03 — VM anlegen (Hyper-V-Manager + einige PowerShell-Befehle)

Die VM wird in der Oberfläche des Hyper-V-Managers angelegt. Einige wenige Optionen lassen sich nur (oder einfacher) per PowerShell einstellen – diese folgen am Ende.

## A. VM im Hyper-V-Manager anlegen

**Hyper-V-Manager** öffnen → im rechten Bereich **Aktion → Neu → Virtueller Computer**.

| Seite des Assistenten | Einstellung |
|---|---|
| Namen und Pfad angeben | Name: `ubuntu-sandbox`. Optional „Virtuellen Computer an einem anderen Speicherort speichern“ anhaken und z. B. `D:\Hyper-V\` wählen. |
| Generation angeben | **Generation 2**. |
| Speicher zuweisen | **12288 MB** (12 GB). „Dynamischen Arbeitsspeicher für diesen virtuellen Computer verwenden“ **abwählen**. |
| Netzwerk konfigurieren | Vorerst einen beliebigen Switch wählen (z. B. **Default Switch**). Den externen Switch legst du in [05-networking.md](05-networking.md) an, wechselst darauf und richtest dort das Netzwerk vollständig ein. |
| Virtuelle Festplatte verbinden | **Virtuelle Festplatte erstellen**. Name: `ubuntu-sandbox.vhdx`. Speicherort: dasselbe Verzeichnis. **Größe: 200 GB**. |
| Installationsoptionen | **Betriebssystem von einer startfähigen Imagedatei installieren**. Das ISO von Ubuntu 24.04 auswählen. |
| Zusammenfassung | Fertig stellen. |

## B. VM-Einstellungen vor dem ersten Start anpassen

Rechtsklick auf die neue VM → **Einstellungen…** und Folgendes setzen:

| Bereich | Änderung |
|---|---|
| **Sicherheit** | Sicherer Start: **Aktiviert**. Vorlage: **Microsoft UEFI Certificate Authority** (die Vorlage, die Linux braucht – die Standardvorlage „Microsoft Windows“ weist den Ubuntu-Shim ab). |
| **Arbeitsspeicher** | Prüfen, dass „Dynamischen Arbeitsspeicher aktivieren“ **nicht angehakt** ist (wir wollen feste 12 GB). |
| **Prozessor** | Anzahl virtueller Prozessoren: **4**. Optionen zur verschachtelten Virtualisierung nicht anhaken. |
| **SCSI-Controller → Festplatte** | Prüfen, dass `ubuntu-sandbox.vhdx` angeschlossen ist. |
| **SCSI-Controller → DVD-Laufwerk** | Prüfen, dass das Ubuntu-ISO eingelegt ist. |
| **Firmware** | Startreihenfolge: **DVD-Laufwerk** an **erster** Stelle, dann **Festplatte**. (Nach der Installation schiebst du das DVD-Laufwerk ans Ende.) |
| **Prüfpunkte** | Prüfpunkttyp: **Produktionsprüfpunkte**. „Automatische Prüfpunkte verwenden“ **abwählen** (automatische Prüfpunkte fressen Speicherplatz und können den Zustand von Docker-Volumes durcheinanderbringen). |

Auf **OK** klicken. **Die VM noch nicht starten.**

## C. Was die GUI nicht kann (oder nicht gut zugänglich macht): PowerShell

Eine **PowerShell mit Administratorrechten** öffnen und ausführen:

```powershell
$VM = "ubuntu-sandbox"

# Transport für den erweiterten Sitzungsmodus über den Hyper-V-Hardware-Socket (hv_sock) aktivieren.
# Nötig, damit später die Schaltfläche "Erweiterte Sitzung" in vmconnect funktioniert.
Set-VM -Name $VM -EnhancedSessionTransportType HvSocket

# Doppelt hält besser: verschachtelte Virtualisierung ausdrücklich deaktivieren (Standard ist aus,
# aber das schützt vor einer alten VM-Definition, in der sie aktiviert war).
Set-VMProcessor -VMName $VM -ExposeVirtualizationExtensions $false

# Wichtige Einstellungen prüfen
Get-VM -Name $VM | Format-List Name,Generation,ProcessorCount,MemoryStartup,DynamicMemoryEnabled,CheckpointType,AutomaticCheckpointsEnabled
Get-VMFirmware -VMName $VM | Format-List SecureBoot,SecureBootTemplate
```

Erwartete Ausgabe:

- `Generation : 2`
- `ProcessorCount : 4`
- `MemoryStartup : 12884901888` (12 GB)
- `DynamicMemoryEnabled : False`
- `CheckpointType : Production`
- `AutomaticCheckpointsEnabled : False`
- `SecureBoot : On`
- `SecureBootTemplate : MicrosoftUEFICertificateAuthority`

Weicht etwas davon ab, im Hyper-V-Manager → Einstellungen korrigieren und erneut ausführen.

## D. VM starten und Ubuntu installieren

Rechtsklick auf die VM → **Verbinden** → in der Symbolleiste auf **Starten** klicken. Weiter geht es mit [04-ubuntu-install.md](04-ubuntu-install.md).
