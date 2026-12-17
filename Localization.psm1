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
        'Main.AttachTitle'   = '1  Create transfer disk'
        'Main.ModeTo'        = 'Copy data into the VM'
        'Main.ModeFrom'      = 'Get data out of the VM (empty disk)'
        'Main.EmptyHint'     = 'An empty disk is attached to the VM. Inside the VM, bring it online and copy the data onto it. Then use "Detach from VM" on the right with "Afterwards copy the contents back to" ticked.'
        'Main.AttachEmptyButton' = 'Create empty VHDX & attach'
        'Main.AttachButton'  = 'Create VHDX & attach'
        'Main.Label'         = 'Label'
        'Main.AutoSize'      = 'Automatic size, otherwise GB:'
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
        'Status.Exists'      = 'VHDX file exists but is not attached'
        'Status.None'        = 'No transfer disk'
        'Dlg.FolderSource'   = 'Select a folder to copy into the VM'
        'Dlg.FolderBack'     = 'Target folder for the copied-back data'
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
        'Msg.Size'           = 'The size in GB must be a whole number, e.g. 10.'
        'Msg.CopyBackTitle'  = 'Target folder missing'
        'Msg.CopyBack'       = 'Please specify a folder to copy the contents back to.'
        'Msg.DetachTitle'    = 'Detach transfer disk?'
        'Msg.DetachBase'     = "The transfer disk will be detached from '{0}'"
        'Msg.DetachCopy'     = ', its contents copied to {0}'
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
        'Att.Step4a'         = 'Copy the data onto the new drive. Then click '
        'Att.Step4b'         = 'Detach from VM'
        'Att.Step4c'         = ' with "Afterwards copy the contents back to" ticked.'

        # ---- Script (VmTransferDisk.ps1)
        'Core.ModuleMissing' = "Hyper-V PowerShell module missing, using fallback mode via WMI. Recommended: install the module`n  Windows Server: Install-WindowsFeature Hyper-V-PowerShell`n  Windows 10/11:  Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V-Management-PowerShell"
        'Core.ModeWmi'       = 'Mode: fallback via WMI'
        'Core.Detaching'     = "Detaching {0} from '{1}' ..."
        'Core.NotAttached'   = "VHDX is not attached to '{0}'."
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
        'Core.EmptyDisk'     = 'Empty disk, no data copied.'
        'Core.DoneEmpty'     = 'Copy the data onto the disk inside the VM, then detach with -CopyBackTo <folder>.'
        'Core.Offline1'      = 'IMPORTANT: inside the VM the disk is usually offline (SAN policy on servers). No restart needed:'
        'Core.Offline2'      = '  diskmgmt.msc > right-click the new disk > Online'
        'Core.Offline3'      = '  (if needed: right-click the partition > Change Drive Letter and Paths > Add)'
        'Core.Offline4'      = 'Or via PowerShell inside the VM:'
        'Core.Later'         = 'Detach and delete later:'
        'Core.Robocopy'      = 'robocopy failed (exit code {0}): {1} -> {2}'
        'Core.NoPartition'   = 'No data partition found on disk {0}.'

        # ---- Hyper-V access (HyperVBackend.psm1)
        'Hv.NeedPs51'        = 'Fallback mode via WMI requires Windows PowerShell 5.1 (powershell.exe).'
        'Hv.NoWmi'           = 'No Hyper-V on this computer. Run the program on the Hyper-V host. Inside a VM, start VmTransferDisk.exe: it opens the guest mode to send files to the host.'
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

        # ---- Direct transfer (host)
        'Tab.Disk'           = 'With transfer disk'
        'Tab.Direct'         = 'Direct from the VM (no disk)'
        'Direct.Title'       = 'Receive files directly from the VM'
        'Direct.Hint'        = 'Files come straight from the selected VM over Hyper-V (VMBus), without network and without a disk. Start receiving here, then start VM Transfer Disk inside the VM, pick the files and click "Send to host".'
        'Direct.TargetLabel' = 'Target folder on the host'
        'Direct.Start'       = 'Start receiving'
        'Direct.Stop'        = 'Stop receiving'
        'Direct.Off'         = 'Not receiving'
        'Direct.On'          = "Receiving from '{0}' into {1}"
        'Direct.Requirements' = 'Requires Windows Server 2016 / Windows 10 or newer on the host and in the VM. The VM can only write into the target folder chosen here, and only while receiving is running.'
        'Direct.NoFolderTitle' = 'Target folder missing'
        'Direct.NoFolder'    = 'Please choose a target folder on the host.'
        'Direct.FailedTitle' = 'Receiving could not be started'
        'Log.RecvStart'      = "Receiving from '{0}' into {1} …"
        'Log.RecvStop'       = 'Receiving stopped.'
        'Recv.Connected'     = 'Connection from the VM, receiving files …'
        'Recv.File'          = 'Received: {0} ({1})'
        'Recv.Done'          = 'Done: {0} file(s), {1}.'
        'Recv.Rejected'      = 'Connection from another VM rejected ({0}).'
        'Recv.Error'         = 'Receive error: {0}'
        'Recv.Failed'        = 'Receiving stopped because of an error: {0}'

        # ---- Direct transfer (guest)
        'Guest.Subtitle'     = 'Guest mode – send files from this VM to the Hyper-V host'
        'Guest.Info'         = 'This VM: {0}   ·   Host: {1}'
        'Guest.Title'        = 'Send to the host'
        'Guest.Hint'         = 'On the host, VM Transfer Disk must be receiving: select this VM, tab "Direct from the VM (no disk)" > "Start receiving". The files are saved in the target folder chosen there.'
        'Guest.SubFolder'    = 'Subfolder on the host (optional):'
        'Guest.Send'         = 'Send to host'
        'Guest.Ready'        = 'Ready. Add files or folders and click "Send to host".'
        'Guest.DoneTitle'    = 'Files sent'
        'Guest.Done'         = 'The host received {0} file(s).'
        'Guest.NoHostTitle'  = 'The host is not receiving'
        'Guest.NoHost'       = 'The host did not answer. On the host, start VM Transfer Disk, select this VM, open "Direct from the VM (no disk)" and click "Start receiving". Then try again.'
        'Guest.FailedTitle'  = 'Transfer failed'
        'Guest.FailedHint'   = 'Check on the host that this VM is selected and receiving is running. The host log shows the reason, e.g. "Connection from another VM rejected".'
        'Direct.UnavailableTitle' = 'Direct transfer not available'
        'Direct.Unavailable' = 'The direct transfer could not be loaded on this computer: {0}'
        'Send.Start'         = 'Sending {0} file(s) to the host …'
        'Send.File'          = 'Sent: {0} ({1})'
        'Send.Skipped'       = 'Skipped (not readable): {0} – {1}'
        'Send.Done'          = 'Done: the host received {0} file(s).'
        'Send.NoHost'        = 'The host is not receiving ({0}).'
        'Send.Error'         = 'Transfer failed: {0}'
    }

    de = @{
        # ---- Hauptfenster
        'Main.Subtitle'      = 'Virtueller USB-Stick für Hyper-V – Daten per temporärer VHDX in eine VM bringen'
        'Main.WmiBadge'      = 'NOTBETRIEB (WMI)'
        'Main.WmiBadgeTip'   = 'Hyper-V-Modul fehlt: Zugriff über WMI, weniger erprobt'
        'Main.VmLabel'       = 'Virtuelle Maschine'
        'Main.RefreshTip'    = 'VM-Liste aktualisieren'
        'Main.VhdxLabel'     = 'VHDX-Datei'
        'Main.AttachTitle'   = '1  Transfer-Disk erstellen'
        'Main.ModeTo'        = 'Daten in die VM bringen'
        'Main.ModeFrom'      = 'Daten aus der VM holen (leere Disk)'
        'Main.EmptyHint'     = 'An die VM wird eine leere Disk gehängt. In der VM online schalten und die Daten darauf kopieren. Danach rechts „Von VM abhängen“ mit Haken bei „Inhalt danach zurückkopieren nach“.'
        'Main.AttachEmptyButton' = 'Leere VHDX erstellen & anhängen'
        'Main.AttachButton'  = 'VHDX erstellen & anhängen'
        'Main.Label'         = 'Label'
        'Main.AutoSize'      = 'Größe automatisch, sonst GB:'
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
        'Status.Exists'      = 'VHDX-Datei existiert, ist aber nicht angehängt'
        'Status.None'        = 'Keine Transfer-Disk vorhanden'
        'Dlg.FolderSource'   = 'Ordner auswählen, der in die VM soll'
        'Dlg.FolderBack'     = 'Zielordner für die zurückkopierten Daten'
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
        'Msg.Size'           = 'Die Größe in GB muss eine ganze Zahl sein, z. B. 10.'
        'Msg.CopyBackTitle'  = 'Zielordner fehlt'
        'Msg.CopyBack'       = 'Bitte einen Zielordner angeben, in den der Inhalt zurückkopiert werden soll.'
        'Msg.DetachTitle'    = 'Transfer-Disk abhängen?'
        'Msg.DetachBase'     = "Die Transfer-Disk wird von '{0}' abgehängt"
        'Msg.DetachCopy'     = ', der Inhalt nach {0} kopiert'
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
        'Att.Step4a'         = 'Die Daten auf das neue Laufwerk kopieren. Danach '
        'Att.Step4b'         = 'Von VM abhängen'
        'Att.Step4c'         = ' mit Haken bei „Inhalt danach zurückkopieren nach“ klicken.'

        # ---- Skript (VmTransferDisk.ps1)
        'Core.ModuleMissing' = "Hyper-V-PowerShell-Modul fehlt, Notbetrieb über WMI. Empfohlen: Modul nachinstallieren`n  Windows Server: Install-WindowsFeature Hyper-V-PowerShell`n  Windows 10/11:  Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V-Management-PowerShell"
        'Core.ModeWmi'       = 'Modus: Notbetrieb über WMI'
        'Core.Detaching'     = "Hänge {0} von '{1}' ab ..."
        'Core.NotAttached'   = "VHDX ist nicht an '{0}' angehängt."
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
        'Core.EmptyDisk'     = 'Leere Disk, keine Daten kopiert.'
        'Core.DoneEmpty'     = 'Die Daten in der VM auf die Disk kopieren, danach mit -CopyBackTo <Ordner> abhängen.'
        'Core.Offline1'      = 'WICHTIG: In der VM ist die Disk meist offline (SAN-Policy bei Servern). Kein Neustart nötig:'
        'Core.Offline2'      = '  diskmgmt.msc > Rechtsklick auf den neuen Datenträger > Online'
        'Core.Offline3'      = '  (ggf. Rechtsklick auf die Partition > Laufwerkbuchstaben und -pfade ändern > Hinzufügen)'
        'Core.Offline4'      = 'Oder per PowerShell in der VM:'
        'Core.Later'         = 'Später abhängen + löschen:'
        'Core.Robocopy'      = 'robocopy fehlgeschlagen (Exit-Code {0}): {1} -> {2}'
        'Core.NoPartition'   = 'Keine Datenpartition auf Disk {0} gefunden.'

        # ---- Hyper-V-Zugriff (HyperVBackend.psm1)
        'Hv.NeedPs51'        = 'Der Notbetrieb über WMI braucht Windows PowerShell 5.1 (powershell.exe).'
        'Hv.NoWmi'           = 'Kein Hyper-V auf diesem Rechner. Das Programm auf dem Hyper-V-Host starten. In einer VM VmTransferDisk.exe starten: Es öffnet den Gastmodus, um Dateien an den Host zu senden.'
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

        # ---- Direktübertragung (Host)
        'Tab.Disk'           = 'Mit Transfer-Disk'
        'Tab.Direct'         = 'Direkt aus der VM (ohne Disk)'
        'Direct.Title'       = 'Dateien direkt aus der VM empfangen'
        'Direct.Hint'        = 'Die Dateien kommen über Hyper-V (VMBus) direkt aus der gewählten VM, ohne Netzwerk und ohne Disk. Hier „Empfangen starten“, dann in der VM VM Transfer Disk starten, Dateien auswählen und „An den Host senden“ klicken.'
        'Direct.TargetLabel' = 'Zielordner auf dem Host'
        'Direct.Start'       = 'Empfangen starten'
        'Direct.Stop'        = 'Empfangen beenden'
        'Direct.Off'         = 'Empfang aus'
        'Direct.On'          = "Empfange von '{0}' nach {1}"
        'Direct.Requirements' = 'Voraussetzung: Windows Server 2016 / Windows 10 oder neuer auf dem Host und in der VM. Die VM kann nur in den hier gewählten Zielordner schreiben, und nur solange der Empfang läuft.'
        'Direct.NoFolderTitle' = 'Zielordner fehlt'
        'Direct.NoFolder'    = 'Bitte einen Zielordner auf dem Host wählen.'
        'Direct.FailedTitle' = 'Empfang konnte nicht gestartet werden'
        'Log.RecvStart'      = "Empfange von '{0}' nach {1} …"
        'Log.RecvStop'       = 'Empfang beendet.'
        'Recv.Connected'     = 'Verbindung von der VM, empfange Dateien …'
        'Recv.File'          = 'Empfangen: {0} ({1})'
        'Recv.Done'          = 'Fertig: {0} Datei(en), {1}.'
        'Recv.Rejected'      = 'Verbindung von einer anderen VM abgelehnt ({0}).'
        'Recv.Error'         = 'Fehler beim Empfangen: {0}'
        'Recv.Failed'        = 'Empfang wegen eines Fehlers beendet: {0}'

        # ---- Direktübertragung (Gast)
        'Guest.Subtitle'     = 'Gastmodus – Dateien aus dieser VM an den Hyper-V-Host senden'
        'Guest.Info'         = 'Diese VM: {0}   ·   Host: {1}'
        'Guest.Title'        = 'An den Host senden'
        'Guest.Hint'         = 'Auf dem Host muss VM Transfer Disk empfangen: diese VM wählen, Reiter „Direkt aus der VM (ohne Disk)“ > „Empfangen starten“. Die Dateien landen im dort gewählten Zielordner.'
        'Guest.SubFolder'    = 'Unterordner auf dem Host (optional):'
        'Guest.Send'         = 'An den Host senden'
        'Guest.Ready'        = 'Bereit. Dateien oder Ordner hinzufügen und „An den Host senden“ klicken.'
        'Guest.DoneTitle'    = 'Dateien gesendet'
        'Guest.Done'         = 'Der Host hat {0} Datei(en) empfangen.'
        'Guest.NoHostTitle'  = 'Der Host empfängt nicht'
        'Guest.NoHost'       = 'Der Host hat nicht geantwortet. Auf dem Host VM Transfer Disk starten, diese VM wählen, „Direkt aus der VM (ohne Disk)“ öffnen und „Empfangen starten“ klicken. Dann erneut versuchen.'
        'Guest.FailedTitle'  = 'Übertragung fehlgeschlagen'
        'Guest.FailedHint'   = 'Auf dem Host prüfen, ob diese VM gewählt ist und der Empfang läuft. Das Protokoll auf dem Host zeigt den Grund, z. B. „Verbindung von einer anderen VM abgelehnt“.'
        'Direct.UnavailableTitle' = 'Direktübertragung nicht verfügbar'
        'Direct.Unavailable' = 'Die Direktübertragung konnte auf diesem Rechner nicht geladen werden: {0}'
        'Send.Start'         = 'Sende {0} Datei(en) an den Host …'
        'Send.File'          = 'Gesendet: {0} ({1})'
        'Send.Skipped'       = 'Übersprungen (nicht lesbar): {0} – {1}'
        'Send.Done'          = 'Fertig: Der Host hat {0} Datei(en) empfangen.'
        'Send.NoHost'        = 'Der Host empfängt nicht ({0}).'
        'Send.Error'         = 'Übertragung fehlgeschlagen: {0}'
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
