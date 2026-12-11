# 02 — Voraussetzungen auf dem Windows-11-Host

Vor allen anderen Schritten erledigen.

## 1. Hardwareunterstützung prüfen

- **CPU-Virtualisierung** (Intel VT-x oder AMD-V) und **SLAT** müssen im BIOS/UEFI aktiviert sein. Im Task-Manager → Leistung → CPU sollte „Virtualisierung: Aktiviert“ stehen.
- Eine PowerShell mit Administratorrechten öffnen und `systeminfo | findstr /C:"Hyper-V"` ausführen. Alle vier Zeilen sollten „Ja“ melden (oder „Es wurde ein Hypervisor erkannt“, falls Hyper-V bereits aktiv ist).

## 2. Hyper-V aktivieren

- `Einstellungen → System → Optionale Features → Weitere Windows-Features` → **Hyper-V** (inklusive Unterfunktionen) anhaken. Bei Aufforderung neu starten.
- Oder per PowerShell: `Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V -All`. Neu starten.

## 3. Prüfen, ob der erweiterte Sitzungsmodus auf dem Host erlaubt ist

Hyper-V-Manager → **Hyper-V-Einstellungen** (rechter Bereich) → **Server: Richtlinie für den erweiterten Sitzungsmodus** und **Benutzer: Erweiterter Sitzungsmodus** – beide müssen **aktiviert** sein. Ist einer davon aus, erscheint die erweiterte Sitzung in vmconnect nicht, egal was an der VM eingestellt ist.

## 4. Installationsmedium wählen

- Das **offizielle Desktop-ISO von Ubuntu 24.04.x** von `https://releases.ubuntu.com/24.04/` herunterladen. Die SHA256-Prüfsumme mit der danebenliegenden Datei `SHA256SUMS` abgleichen.
- Für diesen Aufbau **nicht** das Image aus der **Hyper-V-Schnellerstellung** (Quick Create) verwenden – dort sind freigegebene Ordner und eine gemeinsame Zwischenablage bereits aktiviert, also das Gegenteil dessen, was man für eine Sandbox will.

## 5. VHDX-Verzeichnis mit genügend Platz wählen

Die Dokumentation geht standardmäßig von `D:\Hyper-V\sandbox\` aus. Stelle sicher, dass der Pfad existiert und mindestens 50 GB frei sind (die dynamische VHDX startet klein, wächst aber bis zu ihrem Maximum von 200 GB, wenn du Software installierst und Docker-Images lädst). Auf einem Laptop mit nur einer Festplatte ist `C:\Hyper-V\sandbox\` in Ordnung.

## 6. Kabelgebundenes Ethernet zum Router prüfen

Dieser Aufbau setzt voraus, dass das primäre Netzwerk des Hosts ein **kabelgebundener Ethernet-Adapter** am Heimrouter ist. Nur so funktioniert der externe Switch ohne das WLAN-MAC-Problem. Mit `Get-NetAdapter | Where-Object Status -eq Up` prüfen – dein `Ethernet`-Adapter (oder ähnlich) sollte aufgeführt sein.

## 7. Optional, aber empfohlen

- **Windows Terminal** installieren – deutlich angenehmer für die wenigen PowerShell-Befehle, die du ausführen wirst.
- **VS Code** gleich auf dem Host installieren, wenn du möchtest; Remote-SSH richtest du später ein (siehe [08-vscode-remote.md](08-vscode-remote.md)).
