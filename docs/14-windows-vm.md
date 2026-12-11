# 14 — Optionale Windows-11-VM als zusätzliche Sandbox

Eine zweite, ebenso abgeschottete VM für Fälle, in denen du **Windows-Software** entwickelst oder testest (.NET Framework, WPF/WinForms, Win32, MSI-Installer, Visual Studio, Windows-spezifisches Verhalten). Sie **ergänzt** die Ubuntu-VM, ersetzt sie aber nicht: Web-, Backend- und Container-Arbeit sowie Docker bleiben in der Ubuntu-VM.

Es gelten dieselben Grundregeln wie in [10-sandbox-hardening.md](10-sandbox-hardening.md): keine Host-Zugangsdaten, keine freigegebenen Laufwerke, Snapshot vor jedem langen Lauf. Für Windows gibt es bewusst **keine Gast-Skripte**. Die Schritte sind als Anleitung plus kleine PowerShell-Blöcke beschrieben, die du von Hand ausführst.

> **Nicht WSL2 als Sandbox verwenden.** WSL2 ist eine gute Entwicklungsumgebung, aber keine Sandbox: Der Agent erreicht dort über `/mnt/c` die Windows-Dateien des Hosts und kann Windows-Programme starten. Auch in dieser Windows-VM richtest du WSL2 nur ein, wenn du die Ausnahme in Abschnitt F bewusst wählst.

## A. Voraussetzungen

- Alle Host-Voraussetzungen aus [02-host-prereqs.md](02-host-prereqs.md) sind erfüllt, und der externe Switch `External-Wired` aus [05-networking.md](05-networking.md) existiert.
- **Installationsmedium:** das offizielle Windows-11-ISO von `https://www.microsoft.com/software-download/windows11`. Nicht die Hyper-V-Schnellerstellung (Quick Create) verwenden.
- **Lizenz:** Die VM braucht in der Regel eine **eigene** Windows-Lizenz; die Lizenz des Hosts deckt sie normalerweise nicht ab (Details hängen vom Lizenztyp ab). Zum Ausprobieren gibt es im Microsoft Evaluation Center eine Evaluierungsversion von Windows 11 Enterprise, die nach 90 Tagen abläuft.
- **Platz:** mindestens 80 GB frei im VHDX-Verzeichnis, mit Visual Studio deutlich mehr.

## B. VM im Hyper-V-Manager anlegen

Vorgehen wie in [03-create-vm.md](03-create-vm.md), mit diesen Abweichungen:

| Einstellung | Ubuntu-VM | Windows-VM |
|---|---|---|
| Name | `ubuntu-sandbox` | `windows-sandbox` |
| Generation | 2 | **2** |
| Arbeitsspeicher | 12 GB statisch | **12 GB statisch** (16 GB mit Visual Studio); dynamischer Arbeitsspeicher aus |
| Prozessoren | 4 | **4** |
| Festplatte | 200 GB dynamische VHDX | **150 GB** dynamische VHDX (Standard-Blockgröße) |
| Netzwerk | `External-Wired` | **`External-Wired`** |
| Secure-Boot-Vorlage | Microsoft UEFI Certificate Authority | **Microsoft Windows** (Standard) |
| Trusted Platform Module | aus | **an** (Pflicht für Windows 11) |
| Prüfpunkte | Produktion, automatische aus | **Produktion, automatische aus** |
| Verschachtelte Virtualisierung | aus | **aus** (Ausnahme siehe Abschnitt F) |

Im Hyper-V-Manager unter **Einstellungen → Sicherheit** „Sicherer Start“ aktivieren, die Vorlage **Microsoft Windows** wählen und **„Trusted Platform Module aktivieren“** anhaken. Unter **Integrationsdienste** bleibt **„Gastdienste“ deaktiviert**, genau wie bei der Ubuntu-VM.

Anschließend in einer **PowerShell mit Administratorrechten auf dem Host**:

```powershell
$VM = "windows-sandbox"

# vTPM mit lokalem Schlüsselschutz (Voraussetzung für Windows 11). Die VM muss dafür aus sein.
Set-VMKeyProtector -VMName $VM -NewLocalKeyProtector
Enable-VMTPM -VMName $VM

# Feste Werte wie bei der Ubuntu-VM
Set-VMMemory -VMName $VM -DynamicMemoryEnabled $false -StartupBytes 12GB
Set-VMProcessor -VMName $VM -Count 4 -ExposeVirtualizationExtensions $false
Set-VM -Name $VM -CheckpointType Production -AutomaticCheckpointsEnabled $false

# Prüfen
Get-VM -Name $VM | Format-List Name,Generation,ProcessorCount,MemoryStartup,DynamicMemoryEnabled,CheckpointType,AutomaticCheckpointsEnabled
Get-VMFirmware -VMName $VM | Format-List SecureBoot,SecureBootTemplate
Get-VMSecurity -VMName $VM | Format-List TpmEnabled
```

Erwartet: `Generation : 2`, `DynamicMemoryEnabled : False`, `CheckpointType : Production`, `AutomaticCheckpointsEnabled : False`, `SecureBoot : On`, `SecureBootTemplate : MicrosoftWindows`, `TpmEnabled : True`.

Den hv_sock-Befehl `-EnhancedSessionTransportType HvSocket` aus [03-create-vm.md](03-create-vm.md) brauchst du hier **nicht**: Windows-Gäste beherrschen den erweiterten Sitzungsmodus von Haus aus.

## C. Windows installieren

- Edition **Windows 11 Pro** (oder Enterprise). Home kann weder als RDP-Server dienen noch einer Domäne beitreten.
- **Konto:** Je nach Build verlangt die Einrichtung ein Microsoft-Konto. Dann ein **eigenes, nur für die Sandbox angelegtes** Microsoft-Konto verwenden – **niemals dein persönliches**. Ein persönliches Konto würde OneDrive, Edge-Synchronisierung, gespeicherte Passwörter und eventuell Dateien vom Host in die VM holen, also genau die Isolationslücke, die diese VM verhindern soll.
- **Datenschutzoptionen** bei der Einrichtung: Standort, Werbe-ID, „Maßgeschneiderte Erfahrungen“ und Freihandeingabe ausschalten, Diagnosedaten auf „Erforderlich“ stellen.
- Nach der Installation das ISO auswerfen und die Festplatte in der Startreihenfolge nach oben schieben.
- **Gleich danach einen Snapshot anlegen** (Abschnitt H) – das ist deine saubere Basis.

## D. Arbeitskonto ohne Administratorrechte

Der Agent soll **nicht** als Administrator laufen. Ohne Admin-Passwort kann er keine Systemänderungen per UAC durchsetzen, keine Dienste installieren und die Firewall nicht abschalten. Das ist bei Windows ein echter Gewinn gegenüber „alles als Admin“.

In einer PowerShell **mit Administratorrechten in der VM**:

```powershell
# Lokalen Standardbenutzer "dev" anlegen; das Passwort wird verdeckt abgefragt.
$pw = Read-Host "Passwort für dev" -AsSecureString
New-LocalUser -Name "dev" -Password $pw -FullName "Sandbox-Entwickler"
Remove-Variable pw
# Mitglied der Gruppe "Benutzer" (SID S-1-5-32-545), unabhängig von der Systemsprache
Add-LocalGroupMember -SID "S-1-5-32-545" -Member "dev"
```

Ab jetzt arbeitest du – und arbeitet Claude Code – als `dev`. Das Konto aus der Einrichtung bleibt nur für Administration.

## E. Zugriff: erweiterte Sitzung, RDP und SSH

### Erweiterte Sitzung (vom Host)

Hyper-V-Manager → Rechtsklick auf `windows-sandbox` → **Verbinden** → „Erweiterte Sitzung“. Vor dem Verbinden unter „Optionen einblenden → Lokale Ressourcen“ dieselben Regeln wie in [06-enhanced-session.md](06-enhanced-session.md): **Laufwerke abwählen**, Drucker/Smartcards/Anschlüsse abwählen, Zwischenablage nur bei Bedarf.

### RDP aus dem LAN (optional)

In der VM **Einstellungen → System → Remotedesktop** einschalten (die zugehörige Firewall-Regel aktiviert Windows dabei selbst). Damit sich `dev` anmelden darf:

```powershell
# Gruppe "Remotedesktopbenutzer" (SID S-1-5-32-555)
Add-LocalGroupMember -SID "S-1-5-32-555" -Member "dev"
```

Dann von jedem Rechner im LAN mit `mstsc` / Microsoft Remote Desktop / Remmina auf `<LAN-IP-der-Windows-VM>:3389` verbinden – mit denselben Regeln für lokale Ressourcen wie oben.

### SSH-Server für VS Code Remote-SSH

In einer PowerShell **mit Administratorrechten in der VM**:

```powershell
# OpenSSH-Server installieren und starten (legt die Firewall-Regel OpenSSH-Server-In-TCP an)
Add-WindowsCapability -Online -Name OpenSSH.Server~~~~0.0.1.0
Set-Service -Name sshd -StartupType Automatic
Start-Service sshd

# PowerShell statt cmd.exe als Standard-Shell für SSH-Sitzungen
New-ItemProperty -Path "HKLM:\SOFTWARE\OpenSSH" -Name DefaultShell `
    -Value "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -PropertyType String -Force
```

**Öffentlichen Schlüssel hinterlegen:** `ssh-copy-id` funktioniert mit Windows-Zielen nicht. Erzeuge auf dem Client einen Schlüssel wie in [08-vscode-remote.md](08-vscode-remote.md) (z. B. `~/.ssh/windows_sandbox_ed25519`), melde dich in der VM als `dev` an und lege den **öffentlichen** Schlüssel (Inhalt der `.pub`-Datei) in `C:\Users\dev\.ssh\authorized_keys` ab, etwa mit Notepad über die erweiterte Sitzung. Für Konten mit Administratorrechten würde Windows stattdessen `C:\ProgramData\ssh\administrators_authorized_keys` lesen – ein weiterer Grund, mit `dev` zu arbeiten.

**Erst wenn die Schlüsselanmeldung funktioniert**, sshd härten (Administrator-PowerShell in der VM). Die Zeilen kommen an den **Anfang** der Datei, weil bei sshd der erste Wert gilt und `AllowUsers` vor dem `Match`-Block am Dateiende stehen muss:

```powershell
$cfg  = "$env:ProgramData\ssh\sshd_config"
$hard = "# Sandbox-Haertung (docs/14)`r`nPasswordAuthentication no`r`nPermitEmptyPasswords no`r`nAllowUsers dev`r`n`r`n"
if (-not (Select-String -Path $cfg -Pattern '^# Sandbox-Haertung' -Quiet)) {
    Copy-Item $cfg "$cfg.bak"
    Set-Content -Path $cfg -Value ($hard + (Get-Content $cfg -Raw)) -Encoding ascii
}
& "$env:WINDIR\System32\OpenSSH\sshd.exe" -t   # Syntax prüfen; keine Ausgabe = in Ordnung
Restart-Service sshd
```

**Auf dem Client** in `~/.ssh/config`:

```sshconfig
Host windows-sandbox
    HostName <LAN-IP-der-Windows-VM>
    User dev
    IdentityFile ~/.ssh/windows_sandbox_ed25519
    IdentitiesOnly yes
    ServerAliveInterval 30
    ServerAliveCountMax 6
```

In den VS-Code-Einstellungen des Clients festlegen, dass das Ziel ein Windows-Rechner ist:

```json
"remote.SSH.remotePlatform": { "windows-sandbox": "windows" }
```

Die IP-Adresse wie in [05-networking.md](05-networking.md) per DHCP-Reservierung im Router festlegen.

## F. Netzwerk und Firewall im Gast

- **Netzwerkprofil „Privat“** für die LAN-Verbindung (`Get-NetConnectionProfile`, dann `Set-NetConnectionProfile -InterfaceIndex <n> -NetworkCategory Private`).
- **Die Windows-Firewall bleibt an.** Das weicht bewusst von der Ubuntu-VM ab, in der `ufw` inaktiv ist: Windows bringt von sich aus lauschende Dienste mit (z. B. SMB, RPC), die im LAN nichts verloren haben. Ports für eigene Entwicklungsserver öffnest du gezielt und nur im Profil „Privat“:

  ```powershell
  New-NetFirewallRule -DisplayName "Dev-Server 3000" -Direction Inbound -Protocol TCP `
      -LocalPort 3000 -Action Allow -Profile Private
  ```

  Für einen Internet-Notausschalter gilt dasselbe wie bei Ubuntu: den vSwitch der VM im Hyper-V-Manager trennen.
- **Docker / Linux-Container:** gehören in die Ubuntu-VM ([09-docker.md](09-docker.md)). Nur wenn du in dieser VM zwingend WSL2 oder Docker Desktop brauchst, die verschachtelte Virtualisierung als **bewusste Ausnahme** einschalten (VM vorher ausschalten): `Set-VMProcessor -VMName windows-sandbox -ExposeVirtualizationExtensions $true`. Danach lässt sich der Arbeitsspeicher nicht mehr zur Laufzeit ändern, und WSL2 in der VM öffnet dem Agenten einen zweiten, schwerer zu überblickenden Ausführungsweg.

## G. Entwicklerwerkzeuge und Claude Code

Werkzeuge in einer **Administrator-PowerShell in der VM** mit `winget` installieren:

```powershell
winget install -e --id Git.Git
winget install -e --id Microsoft.PowerShell
winget install -e --id OpenJS.NodeJS.LTS
# Je nach Projekt, z. B.:
# winget search Microsoft.DotNet.SDK
# winget search Microsoft.VisualStudio
```

Claude Code dann **als `dev`** (normale PowerShell, nicht als Administrator) installieren. Unter Windows braucht Claude Code Git für Windows (Git Bash), das du oben installiert hast:

```powershell
npm install -g @anthropic-ai/claude-code
claude --version
```

Alternativ gibt es den nativen Installer von Anthropic (`irm https://claude.ai/install.ps1 | iex`). Wie bei `curl … | bash` führt das ein Skript ungeprüft aus – wer vorsichtig ist, lädt es zuerst herunter und liest es.

**API-Schlüssel:** wie in [13-claude-code-in-the-vm.md](13-claude-code-in-the-vm.md) einen **separaten** Schlüssel nur für diese VM anlegen (z. B. `sandbox-windows`). So setzen, dass er nicht im PowerShell-Verlauf landet:

```powershell
$k = Read-Host "Anthropic-API-Schlüssel"      # Eingabe wird nicht im Verlauf gespeichert
[Environment]::SetEnvironmentVariable("ANTHROPIC_API_KEY", $k, "User")
Remove-Variable k
# Danach ein neues Terminal öffnen.
```

Den Schlüssel nie direkt als Befehl tippen (`$env:ANTHROPIC_API_KEY = "sk-ant-…"`) – PSReadLine speichert eingegebene Befehle in `ConsoleHost_history.txt`.

Der Audit-Hook aus [13-claude-code-in-the-vm.md](13-claude-code-in-the-vm.md) setzt `jq` und eine bash-Shell voraus und ist unter Windows nicht getestet. Übernimm ihn nur, wenn du ihn in dieser VM selbst ausprobiert hast.

**Projekte** am besten auf einem **Dev Drive** ablegen (Einstellungen → System → Speicher → Erweiterte Speichereinstellungen → Datenträger und Volumes → Dev Drive erstellen). Der Microsoft Defender prüft dort im Leistungsmodus, was große `node_modules`- oder Build-Verzeichnisse spürbar beschleunigt, ohne den Virenschutz abzuschalten. Den Defender selbst nicht deaktivieren und keine pauschalen Ausnahmen für ganze Laufwerke anlegen.

## H. Snapshots und Updates

Das Snapshot-Skript funktioniert unverändert, nur mit anderem VM-Namen:

```powershell
.\scripts\host\snapshot.ps1 -VMName windows-sandbox -Note "vor-claude-lauf"
```

Produktionsprüfpunkte nutzen in Windows-Gästen den Volumeschattenkopie-Dienst (VSS) und sind damit anwendungskonsistent. Wiederherstellen und Aufräumen wie in [11-checkpoints-backup.md](11-checkpoints-backup.md).

- **Windows Update** startet die VM gelegentlich neu und kann so einen langen Agenten-Lauf abbrechen. Vor unbeaufsichtigten Läufen unter Einstellungen → Windows Update die Updates kurz **pausieren** oder die Nutzungszeit passend setzen – und sie danach wieder einspielen, die VM ist ja im LAN erreichbar.
- **vTPM und Export:** Eine VM mit vTPM lässt sich auf einem *anderen* Host nur starten, wenn die Schutzzertifikate des Hosts mitgenommen werden. Für den „Golden Export“ auf demselben Host spielt das keine Rolle.

## I. Was du in der Windows-VM vermeiden solltest

- ❌ Mit deinem **persönlichen Microsoft-Konto** anmelden, OneDrive oder die Edge-Synchronisierung einrichten.
- ❌ Den Passwortmanager, persönliche Browserprofile oder `.env`-Dateien vom Host übernehmen.
- ❌ Claude Code als Administrator ausführen oder `dev` zur Gruppe „Administratoren“ hinzufügen.
- ❌ Die Windows-Firewall oder den Defender abschalten.
- ❌ Freigegebene Hyper-V-Laufwerke, Laufwerksumleitung in der erweiterten Sitzung oder den Integrationsdienst „Gastdienste“ aktivieren.
- ❌ Netzlaufwerke oder Freigaben vom Host (`\\host\...`) einbinden.

## Fehlerbehebung

- **„Dieser PC erfüllt nicht die Systemanforderungen für Windows 11“:** TPM aktiviert? Secure Boot mit Vorlage „Microsoft Windows“? Mindestens 4 GB RAM und 2 Prozessoren?
- **Erweiterte Sitzung bleibt schwarz oder verweigert die Anmeldung:** In der VM unter Einstellungen → Konten → Anmeldeoptionen die Option „Für mehr Sicherheit nur Windows Hello-Anmeldung für Microsoft-Konten auf diesem Gerät zulassen“ ausschalten. Die erweiterte Sitzung braucht eine Anmeldung mit Passwort.
- **SSH-Schlüssel wird abgelehnt:** Liegt der Schlüssel für einen Administrator in `C:\Users\…\.ssh\authorized_keys` statt in `administrators_authorized_keys`? Hat die Datei zu weite Rechte (`icacls C:\Users\dev\.ssh\authorized_keys`)? Steht `AllowUsers dev` vor dem `Match`-Block? Details mit `ssh -v windows-sandbox`.
- **VS Code Remote-SSH hängt beim Verbinden:** `remote.SSH.remotePlatform` für `windows-sandbox` auf `windows` gesetzt?

## Warum eine eigene Windows-VM – und warum nur als Ergänzung

| Kriterium | Ubuntu-VM | Windows-VM |
|---|---|---|
| Docker / Linux-Container | ✅ nativ, ohne verschachtelte Virtualisierung | ⚠️ nur mit verschachtelter Virtualisierung (WSL2 / Docker Desktop) |
| Windows-Software (.NET Framework, WPF, Win32, MSI) | ❌ | ✅ |
| Ressourcenbedarf | ✅ gering | ⚠️ höher (vTPM, mehr RAM und Platz) |
| Lizenz | ✅ kostenlos | ⚠️ eigene Lizenz oder 90-Tage-Evaluierung |
| Zugriff aus dem LAN | ✅ SSH, tmux, Remote-SSH, xrdp | ✅ RDP; SSH mit mehr Handarbeit |
| Isolation / Snapshots | ✅ | ✅ |

Für schnelle Wegwerf-Tests ohne eigene VM reicht oft die **Windows-Sandbox**, die in Windows 11 Pro eingebaut ist. Sie wird beim Schließen komplett zurückgesetzt, eignet sich aber nicht für dauerhafte Projekte oder lange Agenten-Läufe.
