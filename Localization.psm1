<#
    UI texts for VM Transfer Disk in English and German.
    The language follows the Windows display language (German -> de, everything else -> en)
    and can be forced with Set-UiLanguage (parameter -Language of the GUI and the script).
    The GUI also remembers the language chosen in its header (Save-UiLanguage, per user in the registry).

    T 'Key' [args]       -> text, {0} {1} ... are filled with args
    Expand-UiText $xaml  -> replaces @@Key@@ in XAML with the XML-escaped text
#>

$script:Lang = if ([Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName -eq 'de') { 'de' } else { 'en' }

$script:Strings = @{
    en = @{
        # ---- Main window
        'Main.Subtitle'      = 'Virtual USB stick for Hyper-V – move data into a VM via a temporary VHDX'
        'Main.WmiBadge'      = 'FALLBACK MODE (WMI)'
        'Main.WmiBadgeTip'   = 'Hyper-V module missing: access via WMI, less tested'
        'Main.VmLabel'       = 'Virtual machine'
        'Main.RefreshTip'    = 'Refresh VM list'
        'Main.VhdxLabel'     = 'VHDX file'
        'Main.AttachTitle'   = '1  Copy data to the VM'
        'Main.AttachButton'  = 'Create VHDX & attach'
        'Main.Label'         = 'Label'
        'Main.AutoSize'      = 'Automatic size'
        'Main.GB'            = 'GB'
        'Main.BrowseVhdxTip' = 'Choose where to save the VHDX file'
        'Main.AddFolder'     = '+ Folder'
        'Main.AddFiles'      = '+ Files'
        'Main.Remove'        = 'Remove'
        'Main.DropHint'      = '…or drag & drop here'
        'Main.DetachTitle'   = '2  Detach & clean up'
        'Main.DetachButton'  = 'Detach from VM'
        'Main.DetachHint'    = 'First close all files on the drive inside the VM (ideally take the disk offline in Disk Management).'
        'Main.CopyBack'      = 'Afterwards copy the contents back to:'
        'Main.KeepFile'      = 'Keep VHDX file (do not delete)'
        'Main.Log'           = 'Log'
        'Main.LangTip'       = 'Language'
        'Status.Attached'    = 'Transfer disk is attached to the VM ({0} {1}:{2})'
        'Status.Exists'      = 'VHDX file exists but is not attached (e.g. kept). For a new transfer choose another file name. "Detach from VM" copies its contents back and/or deletes it.'
        'Status.None'        = 'No transfer disk'
        'Dlg.FolderSource'   = 'Select a folder to copy into the VM'
        'Dlg.FolderBack'     = 'Target folder for the copied-back data'
        'Dlg.VhdxFile'       = 'Where should the VHDX file be saved?'
        'Log.Warning'        = 'WARNING: {0}'
        'Log.Error'          = 'ERROR: {0}'
        'Log.Success'        = '>>> Completed successfully.'
        'Log.AttachStart'    = "=== Attaching to '{0}' ==="
        'Log.DetachStart'    = "=== Detaching from '{0}' ==="
        'Log.WmiActive'      = 'NOTE: fallback mode via WMI (Hyper-V module missing). Works, but is less tested.'
        'Log.Ready'          = 'Ready. Select a VM, add data, click "Create VHDX & attach".'

        # ---- Messages
        'Msg.Ok'             = 'OK'
        'Msg.Yes'            = 'Yes'
        'Msg.Cancel'         = 'Cancel'
        'Msg.FailedTitle'    = 'Operation failed'
        'Msg.NoDataTitle'    = 'No data selected'
        'Msg.NoData'         = 'Please add folders or files first (button or drag & drop).'
        'Msg.SizeTitle'      = 'Invalid size'
        'Msg.Size'           = 'Please enter the size in GB as a whole number, e.g. 20. Or tick "Automatic size".'
        'Msg.PathTitle'      = 'Invalid VHDX file'
        'Msg.Path'           = 'Please choose a full path that ends in .vhdx, e.g. with the … button.'
        'Msg.LabelTitle'     = 'Invalid label'
        'Msg.Label'          = 'The label may have at most 32 characters.'
        'Msg.CopyBackPath'   = 'Please choose a full path as target folder, e.g. with the … button.'
        'Msg.NothingTitle'   = 'Nothing to do'
        'Msg.Nothing'        = 'The VHDX file is not attached to the VM and should be kept. Tick "Afterwards copy the contents back to" to get its contents, or untick "Keep VHDX file" to delete it.'
        'Msg.CleanupBase'    = "The VHDX file is not attached to '{0}'. It will be cleaned up"
        'Msg.CopyBackTitle'  = 'Target folder missing'
        'Msg.CopyBack'       = 'Please specify a folder to copy the contents back to.'
        'Msg.DetachTitle'    = 'Detach transfer disk?'
        'Msg.DetachBase'     = "The transfer disk will be detached from '{0}'"
        'Msg.DetachCopy'     = ', its contents copied into a new folder "Transfer" in {0}'
        'Msg.DetachKeep'     = '.'
        'Msg.DetachDelete'   = ' and the VHDX file deleted.'
        'Msg.DetachClose'    = 'Close all files on the drive inside the VM first.'
        'Msg.DetachYes'      = 'Detach'
        'Msg.BusyTitle'      = 'Operation in progress'
        'Msg.Busy'           = 'Please wait until the current operation has finished. Then the program can be closed.'
        'Msg.AdminTitle'     = 'Administrator rights required'
        'Msg.Admin'          = 'Please start VM Transfer Disk as administrator (right-click > Run as administrator).'
        'Msg.HvTitle'        = 'Hyper-V not reachable'

        # ---- Dialog: Hyper-V module missing
        'Mod.Title'          = 'Hyper-V module missing'
        'Mod.Text'           = 'The Hyper-V PowerShell module is not installed on this computer. VM Transfer Disk works most reliably with it.'
        'Mod.InstallHead'    = 'Install module (recommended): '
        'Mod.InstallText'    = 'takes about 1 minute, the VMs keep running normally.'
        'Mod.WmiHead'        = 'Fallback mode via WMI: '
        'Mod.WmiText'        = 'works without the module, but is less tested and may cause problems.'
        'Mod.Exit'           = 'Exit'
        'Mod.WmiButton'      = 'Fallback mode (WMI)'
        'Mod.InstallButton'  = 'Install module'
        'Mod.Installing'     = 'Installing the Hyper-V PowerShell module …'
        'Mod.Restart'        = 'Installed. Windows recommends a restart, but the program can start right away.'
        'Mod.Continue'       = 'Continue'
        'Mod.Failed'         = 'Installation failed: {0}'
        'Mod.Retry'          = 'Try again'
        'Mod.NotLoadable'    = 'Installed, but it cannot be loaded: {0}'
        'Mod.NoSuccess'      = 'Install-WindowsFeature reported no success.'

        # ---- Dialog: disk attached
        'Att.Title'          = 'Transfer disk attached'
        'Att.Vm'             = 'VM: {0}'
        'Att.Important'      = 'Important: '
        'Att.Intro'          = 'Windows Server brings new disks up offline. To make the disk visible inside the VM:'
        'Att.Step1a'         = 'In the VM, open '
        'Att.Step1b'         = ' (Disk Management).'
        'Att.Step2a'         = 'Right-click the new disk (on the left, marked red) and choose '
        'Att.Step2b'         = 'Online'
        'Att.Step2c'         = '.'
        'Att.Step3a'         = 'If there is no drive letter: right-click the partition > '
        'Att.Step3b'         = 'Change Drive Letter and Paths > Add'
        'Att.Step3c'         = '.'
        'Att.NoRestart'      = 'No VM restart is needed.'

        # ---- Script (VmTransferDisk.ps1)
        'Core.ModuleMissing' = "Hyper-V PowerShell module missing, using fallback mode via WMI. Recommended: install the module`n  Windows Server: Install-WindowsFeature Hyper-V-PowerShell`n  Windows 10/11:  Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V-Management-PowerShell"
        'Core.ModeWmi'       = 'Mode: fallback via WMI'
        'Core.Detaching'     = "Detaching {0} from '{1}' ..."
        'Core.NotAttached'   = "VHDX is not attached to '{0}', continuing with the file."
        'Core.BadPath'       = 'Invalid VHDX file: {0}. A full path ending in .vhdx is needed.'
        'Core.FileMissing'   = 'File {0} does not exist.'
        'Core.CopyBack'      = 'Copying {0} -> {1} ...'
        'Core.Kept'          = 'File kept: {0}'
        'Core.Deleted'       = 'Deleted: {0}'
        'Core.Exists'        = '{0} already exists. Clean up with -Detach first or specify -VhdxPath.'
        'Core.SourceMissing' = 'Source not found: {0}'
        'Core.Gen1Running'   = "Gen1 VM '{0}' is running and has no SCSI controller. IDE cannot be attached while the VM is running: shut down the VM or add a SCSI controller."
        'Core.Creating'      = 'Creating {0} ({1} GB, dynamic) ...'
        'Core.CopyFolder'    = 'Copying folder {0} ...'
        'Core.CopyFile'      = 'Copying file {0} ...'
        'Core.Attaching'     = "Attaching VHDX to '{0}' ({1}) ..."
        'Core.Done'          = "Done. Disk '{0}' is attached to '{1}'."
        'Core.Offline1'      = 'IMPORTANT: inside the VM the disk is usually offline (SAN policy on servers). No restart needed:'
        'Core.Offline2'      = '  diskmgmt.msc > right-click the new disk > Online'
        'Core.Offline3'      = '  (if needed: right-click the partition > Change Drive Letter and Paths > Add)'
        'Core.Offline4'      = 'Or via PowerShell inside the VM:'
        'Core.Later'         = 'Detach and delete later:'
        'Core.Robocopy'      = 'robocopy failed (exit code {0}): {1} -> {2}'
        'Core.NoPartition'   = 'No data partition found on disk {0}.'

        # ---- Hyper-V access (HyperVBackend.psm1)
        'Hv.NeedPs51'        = 'Fallback mode via WMI requires Windows PowerShell 5.1 (powershell.exe).'
        'Hv.NoWmi'           = 'No Hyper-V on this computer. Please run the program on the Hyper-V host.'
        'Hv.JobFailed'       = '{0} failed: {1} (code {2})'
        'Hv.WmiCode'         = '{0} failed (WMI code {1}).'
        'Hv.NoPool'          = 'Resource pool for {0} not found.'
        'Hv.NoDefault'       = 'Default settings for {0} not found.'
        'Hv.VmNotFound'      = "VM '{0}' not found."
        'Hv.VmAmbiguous'     = "Several VMs are named '{0}'."
        'Hv.NoSlot'          = 'No free {0} slot on the VM.'
        'Hv.DriveNotFound'   = 'Newly created drive not found.'
        'Hv.ActCreate'       = 'Creating the VHDX'
        'Hv.ActAddDrive'     = 'Adding the drive'
        'Hv.ActInsert'       = 'Inserting the VHDX'
        'Hv.ActEject'        = 'Ejecting the VHDX'
        'Hv.ActRemoveDrive'  = 'Removing the drive'
    }

    de = @{
        # ---- Hauptfenster
        'Main.Subtitle'      = 'Virtueller USB-Stick für Hyper-V – Daten per temporärer VHDX in eine VM bringen'
        'Main.WmiBadge'      = 'NOTBETRIEB (WMI)'
        'Main.WmiBadgeTip'   = 'Hyper-V-Modul fehlt: Zugriff über WMI, weniger erprobt'
        'Main.VmLabel'       = 'Virtuelle Maschine'
        'Main.RefreshTip'    = 'VM-Liste aktualisieren'
        'Main.VhdxLabel'     = 'VHDX-Datei'
        'Main.AttachTitle'   = '1  Daten zur VM übertragen'
        'Main.AttachButton'  = 'VHDX erstellen & anhängen'
        'Main.Label'         = 'Label'
        'Main.AutoSize'      = 'Größe automatisch'
        'Main.GB'            = 'GB'
        'Main.BrowseVhdxTip' = 'Speicherort der VHDX-Datei wählen'
        'Main.AddFolder'     = '+ Ordner'
        'Main.AddFiles'      = '+ Dateien'
        'Main.Remove'        = 'Entfernen'
        'Main.DropHint'      = '…oder per Drag & Drop hineinziehen'
        'Main.DetachTitle'   = '2  Abhängen & aufräumen'
        'Main.DetachButton'  = 'Von VM abhängen'
        'Main.DetachHint'    = 'Vorher in der VM alle Dateien auf dem Laufwerk schließen (am besten Disk in der Datenträgerverwaltung offline nehmen).'
        'Main.CopyBack'      = 'Inhalt danach zurückkopieren nach:'
        'Main.KeepFile'      = 'VHDX-Datei behalten (nicht löschen)'
        'Main.Log'           = 'Protokoll'
        'Main.LangTip'       = 'Sprache'
        'Status.Attached'    = 'Transfer-Disk ist an die VM angehängt ({0} {1}:{2})'
        'Status.Exists'      = 'VHDX-Datei existiert, ist aber nicht angehängt (z. B. behalten). Für eine neue Übertragung anderen Dateinamen wählen. „Von VM abhängen“ kopiert ihren Inhalt zurück und/oder löscht sie.'
        'Status.None'        = 'Keine Transfer-Disk vorhanden'
        'Dlg.FolderSource'   = 'Ordner auswählen, der in die VM soll'
        'Dlg.FolderBack'     = 'Zielordner für die zurückkopierten Daten'
        'Dlg.VhdxFile'       = 'Wo soll die VHDX-Datei gespeichert werden?'
        'Log.Warning'        = 'WARNUNG: {0}'
        'Log.Error'          = 'FEHLER: {0}'
        'Log.Success'        = '>>> Erfolgreich abgeschlossen.'
        'Log.AttachStart'    = "=== Anhängen an '{0}' ==="
        'Log.DetachStart'    = "=== Abhängen von '{0}' ==="
        'Log.WmiActive'      = 'ACHTUNG: Notbetrieb über WMI (Hyper-V-Modul fehlt). Funktioniert, ist aber weniger erprobt.'
        'Log.Ready'          = 'Bereit. VM wählen, Daten hinzufügen, "VHDX erstellen & anhängen" klicken.'

        # ---- Meldungen
        'Msg.Ok'             = 'OK'
        'Msg.Yes'            = 'Ja'
        'Msg.Cancel'         = 'Abbrechen'
        'Msg.FailedTitle'    = 'Vorgang fehlgeschlagen'
        'Msg.NoDataTitle'    = 'Keine Daten ausgewählt'
        'Msg.NoData'         = 'Bitte zuerst Ordner oder Dateien hinzufügen (Knopf oder Drag & Drop).'
        'Msg.SizeTitle'      = 'Ungültige Größe'
        'Msg.Size'           = 'Bitte die Größe in GB als ganze Zahl eintragen, z. B. 20. Oder „Größe automatisch“ anhaken.'
        'Msg.PathTitle'      = 'Ungültige VHDX-Datei'
        'Msg.Path'           = 'Bitte einen vollständigen Pfad wählen, der auf .vhdx endet, z. B. mit dem Knopf „…“.'
        'Msg.LabelTitle'     = 'Ungültiges Label'
        'Msg.Label'          = 'Das Label darf höchstens 32 Zeichen lang sein.'
        'Msg.CopyBackPath'   = 'Bitte einen vollständigen Pfad als Zielordner wählen, z. B. mit dem Knopf „…“.'
        'Msg.NothingTitle'   = 'Nichts zu tun'
        'Msg.Nothing'        = 'Die VHDX-Datei hängt nicht an der VM und soll behalten werden. „Inhalt danach zurückkopieren nach“ anhaken, um den Inhalt zu holen, oder „VHDX-Datei behalten“ abwählen, um sie zu löschen.'
        'Msg.CleanupBase'    = "Die VHDX-Datei hängt nicht an '{0}'. Sie wird aufgeräumt"
        'Msg.CopyBackTitle'  = 'Zielordner fehlt'
        'Msg.CopyBack'       = 'Bitte einen Zielordner angeben, in den der Inhalt zurückkopiert werden soll.'
        'Msg.DetachTitle'    = 'Transfer-Disk abhängen?'
        'Msg.DetachBase'     = "Die Transfer-Disk wird von '{0}' abgehängt"
        'Msg.DetachCopy'     = ', der Inhalt in einen neuen Ordner „Transfer“ in {0} kopiert'
        'Msg.DetachKeep'     = '.'
        'Msg.DetachDelete'   = ' und die VHDX-Datei gelöscht.'
        'Msg.DetachClose'    = 'Vorher in der VM alle Dateien auf dem Laufwerk schließen.'
        'Msg.DetachYes'      = 'Abhängen'
        'Msg.BusyTitle'      = 'Vorgang läuft noch'
        'Msg.Busy'           = 'Bitte warten, bis der aktuelle Vorgang fertig ist. Danach lässt sich das Programm schließen.'
        'Msg.AdminTitle'     = 'Adminrechte nötig'
        'Msg.Admin'          = 'Bitte VM Transfer Disk als Administrator starten (Rechtsklick > Als Administrator ausführen).'
        'Msg.HvTitle'        = 'Hyper-V nicht erreichbar'

        # ---- Dialog: Hyper-V-Modul fehlt
        'Mod.Title'          = 'Hyper-V-Modul fehlt'
        'Mod.Text'           = 'Das Hyper-V-PowerShell-Modul ist auf diesem Rechner nicht installiert. Damit arbeitet VM Transfer Disk am zuverlässigsten.'
        'Mod.InstallHead'    = 'Modul installieren (empfohlen): '
        'Mod.InstallText'    = 'dauert ca. 1 Minute, die VMs laufen dabei normal weiter.'
        'Mod.WmiHead'        = 'Notbetrieb über WMI: '
        'Mod.WmiText'        = 'funktioniert ohne Modul, ist aber weniger erprobt und kann zu Problemen führen.'
        'Mod.Exit'           = 'Beenden'
        'Mod.WmiButton'      = 'Notbetrieb (WMI)'
        'Mod.InstallButton'  = 'Modul installieren'
        'Mod.Installing'     = 'Hyper-V-PowerShell-Modul wird installiert …'
        'Mod.Restart'        = 'Installiert. Windows empfiehlt einen Neustart, das Programm startet aber jetzt schon.'
        'Mod.Continue'       = 'Weiter'
        'Mod.Failed'         = 'Installation fehlgeschlagen: {0}'
        'Mod.Retry'          = 'Erneut versuchen'
        'Mod.NotLoadable'    = 'Installiert, aber nicht ladbar: {0}'
        'Mod.NoSuccess'      = 'Install-WindowsFeature meldet keinen Erfolg.'

        # ---- Dialog: Disk angehängt
        'Att.Title'          = 'Transfer-Disk angehängt'
        'Att.Vm'             = 'VM: {0}'
        'Att.Important'      = 'Wichtig: '
        'Att.Intro'          = 'Windows Server schaltet neue Datenträger offline. So wird die Disk in der VM sichtbar:'
        'Att.Step1a'         = 'In der VM '
        'Att.Step1b'         = ' öffnen (Datenträgerverwaltung).'
        'Att.Step2a'         = 'Rechtsklick auf den neuen Datenträger (links, rot markiert) und '
        'Att.Step2b'         = 'Online'
        'Att.Step2c'         = ' wählen.'
        'Att.Step3a'         = 'Falls kein Laufwerksbuchstabe: Rechtsklick auf die Partition > '
        'Att.Step3b'         = 'Laufwerkbuchstaben und -pfade ändern > Hinzufügen'
        'Att.Step3c'         = '.'
        'Att.NoRestart'      = 'Ein Neustart der VM ist nicht nötig.'

        # ---- Skript (VmTransferDisk.ps1)
        'Core.ModuleMissing' = "Hyper-V-PowerShell-Modul fehlt, Notbetrieb über WMI. Empfohlen: Modul nachinstallieren`n  Windows Server: Install-WindowsFeature Hyper-V-PowerShell`n  Windows 10/11:  Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V-Management-PowerShell"
        'Core.ModeWmi'       = 'Modus: Notbetrieb über WMI'
        'Core.Detaching'     = "Hänge {0} von '{1}' ab ..."
        'Core.NotAttached'   = "VHDX hängt nicht an '{0}', es geht mit der Datei weiter."
        'Core.BadPath'       = 'Ungültige VHDX-Datei: {0}. Nötig ist ein vollständiger Pfad, der auf .vhdx endet.'
        'Core.FileMissing'   = 'Datei {0} existiert nicht.'
        'Core.CopyBack'      = 'Kopiere {0} -> {1} ...'
        'Core.Kept'          = 'Datei behalten: {0}'
        'Core.Deleted'       = 'Gelöscht: {0}'
        'Core.Exists'        = '{0} existiert bereits. Erst mit -Detach aufräumen oder -VhdxPath angeben.'
        'Core.SourceMissing' = 'Quelle nicht gefunden: {0}'
        'Core.Gen1Running'   = "Gen1-VM '{0}' läuft und hat keinen SCSI-Controller. IDE kann nicht im Betrieb angehängt werden: VM ausschalten oder SCSI-Controller hinzufügen."
        'Core.Creating'      = 'Erstelle {0} ({1} GB, dynamisch) ...'
        'Core.CopyFolder'    = 'Kopiere Ordner {0} ...'
        'Core.CopyFile'      = 'Kopiere Datei {0} ...'
        'Core.Attaching'     = "Hänge VHDX an '{0}' ({1}) ..."
        'Core.Done'          = "Fertig. Disk '{0}' hängt an '{1}'."
        'Core.Offline1'      = 'WICHTIG: In der VM ist die Disk meist offline (SAN-Policy bei Servern). Kein Neustart nötig:'
        'Core.Offline2'      = '  diskmgmt.msc > Rechtsklick auf den neuen Datenträger > Online'
        'Core.Offline3'      = '  (ggf. Rechtsklick auf die Partition > Laufwerkbuchstaben und -pfade ändern > Hinzufügen)'
        'Core.Offline4'      = 'Oder per PowerShell in der VM:'
        'Core.Later'         = 'Später abhängen + löschen:'
        'Core.Robocopy'      = 'robocopy fehlgeschlagen (Exit-Code {0}): {1} -> {2}'
        'Core.NoPartition'   = 'Keine Datenpartition auf Disk {0} gefunden.'

        # ---- Hyper-V-Zugriff (HyperVBackend.psm1)
        'Hv.NeedPs51'        = 'Der Notbetrieb über WMI braucht Windows PowerShell 5.1 (powershell.exe).'
        'Hv.NoWmi'           = 'Kein Hyper-V auf diesem Rechner. Bitte das Programm auf dem Hyper-V-Host starten.'
        'Hv.JobFailed'       = '{0} fehlgeschlagen: {1} (Code {2})'
        'Hv.WmiCode'         = '{0} fehlgeschlagen (WMI-Code {1}).'
        'Hv.NoPool'          = 'Ressourcenpool für {0} nicht gefunden.'
        'Hv.NoDefault'       = 'Standardeinstellungen für {0} nicht gefunden.'
        'Hv.VmNotFound'      = "VM '{0}' nicht gefunden."
        'Hv.VmAmbiguous'     = "Mehrere VMs heißen '{0}'."
        'Hv.NoSlot'          = 'Kein freier {0}-Anschluss an der VM.'
        'Hv.DriveNotFound'   = 'Neu angelegtes Laufwerk nicht gefunden.'
        'Hv.ActCreate'       = 'VHDX erstellen'
        'Hv.ActAddDrive'     = 'Laufwerk hinzufügen'
        'Hv.ActInsert'       = 'VHDX einlegen'
        'Hv.ActEject'        = 'VHDX auswerfen'
        'Hv.ActRemoveDrive'  = 'Laufwerk entfernen'
    }
}

function Set-UiLanguage([string]$Language) {
    if ($Language) { $script:Lang = if ($Language -match '^de') { 'de' } else { 'en' } }
}

function Get-UiLanguage { $script:Lang }

function Get-UiTextKeys { @($script:Strings.en.Keys) }

# Language chosen in the GUI, stored per user
$script:RegPath = 'HKCU:\Software\VMTransferDisk'

function Get-SavedUiLanguage {
    try { (Get-ItemProperty -Path $script:RegPath -Name Language -ErrorAction Stop).Language } catch { $null }
}

function Save-UiLanguage([string]$Language) {
    try {
        if (-not (Test-Path $script:RegPath)) { New-Item -Path $script:RegPath | Out-Null }
        Set-ItemProperty -Path $script:RegPath -Name Language -Value $Language
    } catch { }
}

function T([string]$Key) {
    $s = $script:Strings[$script:Lang][$Key]
    if ($null -eq $s) { $s = $script:Strings.en[$Key] }
    if ($null -eq $s) { return $Key }
    if ($args.Count) { [string]::Format($s, [object[]]$args) } else { $s }
}

function Expand-UiText([string]$Xaml) {
    [regex]::Replace($Xaml, '@@([\w.]+)@@', { param($m) [Security.SecurityElement]::Escape((T $m.Groups[1].Value)) })
}

Export-ModuleMember -Function Set-UiLanguage, Get-UiLanguage, Get-UiTextKeys, Get-SavedUiLanguage, Save-UiLanguage, T, Expand-UiText
