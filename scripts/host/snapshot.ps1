#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Einen Produktionsprüfpunkt der VM mit Zeitstempel anlegen.

.EXAMPLE
    .\snapshot.ps1 -Note "before-claude-refactor"
#>
param(
    [string]$VMName = "ubuntu-sandbox",
    [string]$Note   = "manual"
)

$ErrorActionPreference = "Stop"

# $Note bereinigen, damit der Snapshot-Name immer gültig ist (Schrägstriche, Doppelpunkte und
# Leerzeichen würden später sonst beim Quoting in der Shell Probleme machen).
$safeNote = ($Note -replace '[^A-Za-z0-9._-]', '-').Trim('-')
if (-not $safeNote) { $safeNote = "manual" }

$stamp = Get-Date -Format "yyyyMMdd-HHmm"
$name  = "$VMName-$stamp-$safeNote"

Write-Host "Produktionsprüfpunkt wird angelegt: $name"
Checkpoint-VM -Name $VMName -SnapshotName $name

Write-Host ""
Write-Host "Vorhandene Snapshots:"
Get-VMSnapshot -VMName $VMName | Sort-Object CreationTime -Descending |
    Format-Table Name,CreationTime,SnapshotType
