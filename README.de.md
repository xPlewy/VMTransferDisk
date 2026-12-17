# VM Transfer Disk

**Dateien in eine Hyper-V-VM kopieren oder aus ihr heraus, ohne Netzwerk.**
Ein virtueller USB-Stick für Hyper-V: Das Tool legt eine temporäre VHDX an, kopiert deine Dateien darauf und hängt sie an die VM. Oder es hängt eine leere Disk an, du kopierst in der VM Dateien darauf, und das Tool holt sie auf den Host. Danach hängt es die Disk ab und löscht die VHDX.

[English](README.md) | **Deutsch**

![Oberfläche (Mockup)](docs/gui-mockup-de.png)

Praktisch, wenn eine VM auf den üblichen Wegen keine Dateien bekommt:

- die VM hat **keine Netzwerkkarte** oder hängt in einem isolierten Netz
- der **erweiterte Sitzungsmodus** (Zwischenablage, Laufwerksumleitung) steht nicht zur Verfügung, z. B. bei Windows-Server- oder Linux-Gästen
- `Copy-VMFile` geht nicht, weil die **Gastdienstschnittstelle** deaktiviert ist oder Dateien auch **aus** der VM heraus sollen

Keine Handarbeit in der Datenträgerverwaltung auf dem Host: VM wählen, Dateien hineinziehen, Knopf drücken.

## Download

Die fertige `VmTransferDisk.exe` liegt unter **[Releases](../../releases)**. Sie braucht keine weiteren Dateien.

Ohne Warnung von Windows direkt per PowerShell auf den Server laden:

```powershell
[Net.ServicePointManager]::SecurityProtocol = 'Tls12'
Invoke-WebRequest https://github.com/xPlewy/VMTransferDisk/releases/latest/download/VmTransferDisk.exe -OutFile VmTransferDisk.exe
```

## Voraussetzungen

- Start direkt auf dem **Hyper-V-Host**, mit Adminrechten (die EXE fragt selbst danach)
- Hyper-V-PowerShell-Modul (bei der Hyper-V-Rolle normalerweise dabei). Fehlt es, bietet das Programm beim Start an, es per Klick zu installieren oder im **Notbetrieb über WMI** weiterzuarbeiten (funktioniert ohne Modul, ist aber weniger erprobt)
- Windows Server mit Desktopdarstellung oder Windows 10/11 (auf **Server Core** läuft die GUI nicht, dort `VmTransferDisk.ps1` nutzen)
- Windows PowerShell 5.1 (ab Server 2016 immer vorhanden)

Die Oberfläche ist auf **Deutsch oder Englisch**. Sie folgt der Windows-Anzeigesprache; der Umschalter **DE | EN** im Kopf ändert sie und merkt sich die Wahl.

## Benutzung

**Daten in die VM bringen**

1. VM auswählen, **Daten in die VM bringen** wählen
2. Ordner oder Dateien hinzufügen (Knopf oder Drag & Drop)
3. **VHDX erstellen & anhängen** klicken
4. **In der VM:** Windows Server schaltet neue Datenträger offline. `diskmgmt.msc` öffnen, Rechtsklick auf den neuen Datenträger > **Online**. Ein Neustart ist nicht nötig.
5. Wenn du fertig bist: **Von VM abhängen**. Das Tool löscht die VHDX.

**Daten aus der VM holen**

1. VM auswählen, **Daten aus der VM holen (leere Disk)** wählen und die Größe festlegen
2. **Leere VHDX erstellen & anhängen** klicken
3. **In der VM:** Disk online schalten (siehe oben) und die Daten darauf kopieren
4. Rechts **Inhalt danach zurückkopieren nach** anhaken, Ordner auf dem Host wählen, **Von VM abhängen** klicken. Das Tool kopiert die Daten auf den Host und löscht die VHDX.

Vor dem Abhängen in der VM alle Dateien auf dem Laufwerk schließen.

**Direkt aus der VM auf den Host (ohne Disk)**

Dateien gehen über Hyper-V-Sockets (VMBus) direkt aus der VM in einen Ordner auf dem Host, ohne Netzwerk, ohne Disk und ohne Datenträgerverwaltung.

1. **Auf dem Host:** VM wählen, Reiter **Direkt aus der VM (ohne Disk)** öffnen, Zielordner wählen, **Empfangen starten** klicken
2. **In der VM:** `VmTransferDisk.exe` in die VM bringen (z. B. mit der Transfer-Disk) und starten. Ohne Hyper-V öffnet sich automatisch das **Gastfenster**.
3. Dateien oder Ordner hinzufügen, optional einen Unterordner angeben, **An den Host senden** klicken. Die Dateien liegen sofort im Zielordner auf dem Host.

Voraussetzung: Windows Server 2016 / Windows 10 oder neuer auf dem Host und in der VM. Aus Sicherheitsgründen kann die VM nur in den auf dem Host gewählten Zielordner schreiben, und nur solange der Empfang läuft. Verbindungen von anderen VMs werden abgelehnt. Für Linux-VMs die Transfer-Disk nutzen.

## Kommandozeile

```powershell
# Daten in die VM
.\VmTransferDisk.ps1 -VMName SRV01 -Source D:\Install\Patches, D:\Tools\setup.exe

# Abhängen und VHDX löschen
.\VmTransferDisk.ps1 -VMName SRV01 -Detach

# Daten aus der VM holen: leere 20-GB-Disk anhängen, in der VM Daten darauf kopieren, dann
.\VmTransferDisk.ps1 -VMName SRV01 -SizeGB 20
.\VmTransferDisk.ps1 -VMName SRV01 -Detach -CopyBackTo D:\AusDerVM
```

Weitere Parameter: `-SizeGB` (sonst automatisch), `-Label`, `-VhdxPath`, `-KeepFile`, `-UseWmi`, `-Language de|en`.

Fehlt das Hyper-V-Modul, wechselt das Skript automatisch in den Notbetrieb über WMI. Mit `-UseWmi` lässt sich der Notbetrieb erzwingen, z. B. zum Testen (`VmTransferDisk.exe -UseWmi` für die GUI). `-Language` legt die Sprache fest (`VmTransferDisk.exe -Language de`).

## Dateien

| Datei | Zweck |
|---|---|
| `VmTransferDisk.ps1` | Kernlogik, auch per Kommandozeile nutzbar |
| `VmTransferDiskGui.ps1` | Oberfläche (WPF) |
| `HyperVBackend.psm1` | Hyper-V-Zugriff: Hyper-V-Modul oder Notbetrieb über WMI |
| `DirectTransfer.psm1` | Direktübertragung VM → Host über Hyper-V-Sockets |
| `Localization.psm1` | Alle Texte auf Englisch und Deutsch |
| `Build.ps1` | Baut daraus `VmTransferDisk.exe` (PS2EXE, inkl. Icon) |
| `icon.ico` | Programm-Icon |
| `tests/Test-Ui.ps1` | UI-Test, läuft bei GitHub Actions nach jedem Build (schlägt er fehl, gibt es kein Release) |
| `tests/Test-CopyBack.ps1` | Test für das Zurückkopieren mit einer echten VHDX, läuft ebenfalls nach jedem Build |
| `tests/Test-Direct.ps1` | Test der Direktübertragung (Pfadprüfung, Protokoll, echter Hyper-V-Socket über Loopback) |

## Selbst bauen

```powershell
powershell -ExecutionPolicy Bypass -File .\Build.ps1 -Version v1.1.0
```

## Neue Version veröffentlichen

GitHub Actions baut die EXE automatisch:

- **Push auf `main`:** EXE wird gebaut und liegt beim Lauf unter „Artifacts“ (zum Testen).
- **Neue Version:** Die Versionsnummer in der Datei `VERSION` erhöhen (z. B. `1.1.0`) und auf `main` pushen. Gibt es zu dieser Version noch kein Release, wird die EXE mit dieser Versionsnummer gebaut und das Release `v1.1.0` automatisch angelegt.

Ein von Hand angelegtes Release bekommt die EXE ebenfalls automatisch angehängt.

## Hinweise

- Mit PS2EXE gebaute EXE-Dateien werden von Virenscannern manchmal fälschlich gemeldet.
- **„Der Computer wurde durch Windows geschützt“ (SmartScreen):** Kommt bei EXE-Dateien aus dem Internet, die nicht digital signiert sind. Vermeiden lässt sich das so:
  - Vor dem ersten Start: Rechtsklick auf die EXE > Eigenschaften > **Zulassen** anhaken > OK. Oder per PowerShell: `Unblock-File .\VmTransferDisk.exe`
  - Die EXE per PowerShell herunterladen (Befehl oben unter „Download“) oder über eine Netzwerkfreigabe verteilen. Dann bekommt sie keine Internet-Markierung, und die Warnung erscheint gar nicht.
  - Dauerhaft für alle Downloads nur mit einem Code-Signing-Zertifikat (kostenpflichtig).
- Im Hyper-V-Cluster zeigt das Tool nur die VMs des Knotens, auf dem es läuft.

## Lizenz

[MIT](LICENSE) © xPlewy
