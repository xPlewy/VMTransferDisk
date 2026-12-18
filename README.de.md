# VM Transfer Disk

**Dateien in eine Hyper-V-VM kopieren und wieder heraus, ohne Netzwerk.**
Ein virtueller USB-Stick für Hyper-V. Beide Richtungen gehen:

- **Host → VM:** Das Tool legt eine temporäre VHDX an, kopiert deine Dateien darauf und hängt sie an die VM.
- **VM → Host:** In der VM kopierst du Dateien auf die angehängte Disk. Beim Abhängen kopiert das Tool sie in einen Ordner **Transfer** auf dem Host.

Danach hängt es die Disk ab und löscht die VHDX (oder behält sie auf Wunsch). Siehe [Benutzung](#benutzung).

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

1. VM auswählen. Die VHDX-Datei wird automatisch vorgeschlagen, mit dem Knopf **…** lässt sich ein anderer Speicherort wählen.
2. Ordner oder Dateien hinzufügen (Knopf oder Drag & Drop)
3. **VHDX erstellen & anhängen** klicken. Die Größe wird automatisch berechnet; **Größe automatisch** abwählen, um sie in GB einzutragen.
4. **In der VM:** Windows Server schaltet neue Datenträger offline. `diskmgmt.msc` öffnen, Rechtsklick auf den neuen Datenträger > **Online**. Ein Neustart ist nicht nötig.
5. Wenn du fertig bist: **Von VM abhängen**. Das Tool löscht die VHDX, außer **VHDX-Datei behalten** ist angehakt.

Vor dem Abhängen in der VM alle Dateien auf dem Laufwerk schließen.

**Daten aus der VM holen:** Disk wie oben anhängen (z. B. mit einem leeren Ordner, **Größe automatisch** abwählen und die nötige Größe eintragen). In der VM die Daten auf die Disk kopieren. Dann **Inhalt danach zurückkopieren nach** anhaken, einen Ordner auf dem Host wählen und **Von VM abhängen** klicken. Das Tool kopiert den Inhalt in einen neuen Ordner **Transfer** im gewählten Ordner (`Transfer (2)`, … falls es ihn schon gibt).

**VHDX-Datei behalten:** Die VHDX bleibt nach dem Abhängen auf dem Host. Die nächste Übertragung an dieselbe VM nimmt automatisch einen neuen Dateinamen (`Transfer_<VM>_2.vhdx`, …). Um den Inhalt einer behaltenen VHDX später zu holen oder sie zu löschen, sie mit **…** auswählen und **Von VM abhängen** klicken.

## Kommandozeile

```powershell
# Daten in die VM
.\VmTransferDisk.ps1 -VMName SRV01 -Source D:\Install\Patches, D:\Tools\setup.exe

# Abhängen und VHDX löschen
.\VmTransferDisk.ps1 -VMName SRV01 -Detach

# Abhängen, Inhalt zurückkopieren (nach D:\AusDerVM\Transfer)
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
| `Localization.psm1` | Alle Texte auf Englisch und Deutsch |
| `Build.ps1` | Baut daraus `VmTransferDisk.exe` (PS2EXE, inkl. Icon) |
| `icon.ico` | Programm-Icon |
| `tests/Test-Ui.ps1` | UI-Test, läuft bei GitHub Actions nach jedem Build (schlägt er fehl, gibt es kein Release) |
| `tests/Test-CopyBack.ps1` | Test für das Zurückkopieren mit einer echten VHDX, läuft ebenfalls nach jedem Build |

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
