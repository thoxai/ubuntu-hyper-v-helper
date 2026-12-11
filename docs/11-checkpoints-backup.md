# 11 — Prüfpunkte & Backup

## Produktions- vs. Standardprüfpunkte

| Typ | Was erfasst wird | Absturzkonsistent? | Anwendungskonsistent? | Setzt Arbeitsspeicher zurück? | Geeignet für |
|---|---|---|---|---|---|
| **Standard** | Festplatte + RAM | Ja | Nein | Ja | Schnelle Wegwerf-Experimente, bei denen du den laufenden Zustand zurückrollen willst. Riskant mit Docker (Container können in einem halbfertigen Zustand landen). |
| **Produktion** | Nur Festplatte, unter Linux über fs-freeze | Ja | Ja | Nein (Kaltstart) | Das nutzen wir. Sicher mit Docker – Container starten nach der Wiederherstellung frisch. |

Die Schritte zum Anlegen der VM in [03-create-vm.md](03-create-vm.md) stellen den Standard auf **Produktion**. Außerdem deaktivieren sie **automatische Prüfpunkte**, damit sich nicht bei jedem VM-Start ein neuer ansammelt.

## Snapshot vor riskanter Arbeit

```powershell
.\scripts\host\snapshot.ps1 -VMName ubuntu-sandbox -Note "before-claude-refactor"
```

Das Skript versieht den Namen mit einem Zeitstempel und bereinigt die Notiz, z. B. `ubuntu-sandbox-20260417-1532-before-claude-refactor`. (`/`, Leerzeichen und andere Sonderzeichen in der Notiz werden in `-` umgewandelt.)

Wenn du das Skript nicht verwenden willst, geht es auch von Hand:

```powershell
$VMName = "ubuntu-sandbox"
$Note   = "before-claude-refactor"
$stamp  = Get-Date -Format "yyyyMMdd-HHmm"
Checkpoint-VM -Name $VMName -SnapshotName "$VMName-$stamp-$Note"
```

## Wiederherstellen

```powershell
Get-VMSnapshot -VMName ubuntu-sandbox | Sort-Object CreationTime -Descending | Format-Table Name,CreationTime
Restore-VMSnapshot -VMName ubuntu-sandbox -Name "<name>" -Confirm:$false
Start-VM -Name ubuntu-sandbox
```

## Disziplin beim Aufräumen

Jeder Snapshot legt eine differenzierende Festplatte (`.avhdx`) an, die wächst, während du Dateien änderst. Eine lange Kette verschwendet Speicherplatz und bremst die I/O.

- Alte Snapshots regelmäßig löschen: `Remove-VMSnapshot -VMName ubuntu-sandbox -Name "<alter-name>"`.
- Oder den ganzen Baum entfernen: `Remove-VMSnapshot -VMName ubuntu-sandbox -IncludeAllChildSnapshots -Confirm:$false`.
- Hyper-V führt die AVHDX automatisch in die übergeordnete VHDX zusammen; bei umfangreichen Änderungen kann das eine Weile dauern.

## Regelmäßiger „Golden Export“

Alle paar Wochen einen sauberen Stand als eigenständiges Backup exportieren:

```powershell
Stop-VM -Name ubuntu-sandbox
Export-VM   -Name ubuntu-sandbox -Path D:\backups\
Start-VM    -Name ubuntu-sandbox
```

Der Exportordner enthält alles, was später für `Import-VM` nötig ist – auf diesem oder einem anderen Host. Verschiebe ihn auf einen externen Speicher, wenn dir Notfallwiederherstellung wichtig ist.

## Snapshots nicht als einziges Backup betrachten

Snapshots liegen im selben VHDX-Verzeichnis wie die VM. Ein Festplattenausfall löscht sie alle. Betrachte Snapshots als „Rückgängig-Knopf für einen Nachmittag“ und Exporte / Git-Pushes / Cloud-Synchronisierung als deine echten Backups.
