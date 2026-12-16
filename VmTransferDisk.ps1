<#
.SYNOPSIS
    "Virtueller USB-Stick" fuer Hyper-V: Daten in eine temporaere VHDX packen und an eine VM haengen.

.DESCRIPTION
    Attach-Modus (Standard):
      1. Erstellt eine dynamische VHDX (Groesse automatisch aus den Quelldaten oder per -SizeGB)
      2. Mountet sie auf dem Host, initialisiert (GPT) und formatiert sie (NTFS)
      3. Kopiert die Quelldaten drauf (robocopy)
      4. Dismountet sie und haengt sie an die VM (SCSI = Hot-Add im laufenden Betrieb)

    Detach-Modus (-Detach):
      Haengt die VHDX von der VM ab, kopiert optional Daten zurueck (-CopyBackTo)
      und loescht die Datei (ausser -KeepFile).

.EXAMPLE
    .\VmTransferDisk.ps1 -VMName SRV01 -Source D:\Install\Patches, D:\Tools\setup.exe

.EXAMPLE
    .\VmTransferDisk.ps1 -VMName SRV01 -Detach

.EXAMPLE
    .\VmTransferDisk.ps1 -VMName SRV01 -Detach -CopyBackTo D:\Logs\SRV01
#>
#Requires -RunAsAdministrator
[CmdletBinding(DefaultParameterSetName = 'Attach')]
param(
    [Parameter(Mandatory)]
    [string]$VMName,

    [Parameter(Mandatory, ParameterSetName = 'Attach')]
    [string[]]$Source,

    [Parameter(ParameterSetName = 'Attach')]
    [int]$SizeGB = 0,

    [Parameter(ParameterSetName = 'Attach')]
    [string]$Label = 'TRANSFER',

    [Parameter(Mandatory, ParameterSetName = 'Detach')]
    [switch]$Detach,

    [Parameter(ParameterSetName = 'Detach')]
    [string]$CopyBackTo,

    [Parameter(ParameterSetName = 'Detach')]
    [switch]$KeepFile,

    # Standard: Hyper-V-Standardpfad fuer virtuelle Festplatten
    [string]$VhdxPath
)

$ErrorActionPreference = 'Stop'

if (-not (Get-Module -ListAvailable -Name Hyper-V)) {
    throw ("Das Hyper-V-PowerShell-Modul ist nicht installiert. Nachinstallieren:`n" +
           "  Windows Server: Install-WindowsFeature RSAT-Hyper-V-Tools`n" +
           "  Windows 10/11:  Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V-Management-PowerShell")
}

$vm = Get-VM -Name $VMName
if (-not $VhdxPath) {
    $VhdxPath = Join-Path (Get-VMHost).VirtualHardDiskPath "Transfer_$($vm.Name).vhdx"
}

function Invoke-Robocopy([string]$From, [string]$To) {
    # Eigener Prozess ohne Fenster, damit es auch aus der GUI/EXE nicht aufpoppt.
    # "X:\" -> "X:\." sonst maskiert der Backslash das Anfuehrungszeichen.
    $f = if ($From.EndsWith('\')) { "$From." } else { $From }
    $t = if ($To.EndsWith('\')) { "$To." } else { $To }
    $psi = [Diagnostics.ProcessStartInfo]::new('robocopy.exe', "`"$f`" `"$t`" /E /COPY:DAT /R:1 /W:1 /NFL /NDL /NP /NJH")
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $p = [Diagnostics.Process]::Start($psi)
    while ($null -ne ($line = $p.StandardOutput.ReadLine())) {
        if ($line.Trim()) { Write-Host $line.Trim() }
    }
    $p.WaitForExit()
    if ($p.ExitCode -ge 8) { throw "robocopy fehlgeschlagen (Exit-Code $($p.ExitCode)): $From -> $To" }
}

function Get-DataPartitionRoot([int]$DiskNumber) {
    $part = Get-Partition -DiskNumber $DiskNumber | Where-Object Type -eq 'Basic' | Select-Object -First 1
    if (-not $part) { throw "Keine Datenpartition auf Disk $DiskNumber gefunden." }
    if (-not $part.DriveLetter -or $part.DriveLetter -eq [char]0) {
        $part | Add-PartitionAccessPath -AssignDriveLetter
        $part = Get-Partition -DiskNumber $DiskNumber -PartitionNumber $part.PartitionNumber
    }
    return "$($part.DriveLetter):\"
}

# ---------------------------------------------------------------- DETACH
if ($Detach) {
    $drive = Get-VMHardDiskDrive -VM $vm | Where-Object Path -eq $VhdxPath
    if ($drive) {
        Write-Host "Haenge $VhdxPath von '$($vm.Name)' ab ..." -ForegroundColor Cyan
        $drive | Remove-VMHardDiskDrive
    } else {
        Write-Warning "VHDX ist nicht an '$($vm.Name)' angehaengt."
    }

    if (-not (Test-Path $VhdxPath)) { Write-Warning "Datei $VhdxPath existiert nicht."; return }

    if ($CopyBackTo) {
        $disk = Mount-VHD -Path $VhdxPath -Passthru | Get-Disk
        try {
            $root = Get-DataPartitionRoot $disk.Number
            Write-Host "Kopiere $root -> $CopyBackTo ..." -ForegroundColor Cyan
            Invoke-Robocopy $root $CopyBackTo
        } finally {
            Dismount-VHD -Path $VhdxPath
        }
    }

    if ($KeepFile) {
        Write-Host "Datei behalten: $VhdxPath" -ForegroundColor Green
    } else {
        Remove-Item $VhdxPath -Force
        Write-Host "Geloescht: $VhdxPath" -ForegroundColor Green
    }
    return
}

# ---------------------------------------------------------------- ATTACH
if (Test-Path $VhdxPath) {
    throw "$VhdxPath existiert bereits. Erst mit -Detach aufraeumen oder -VhdxPath angeben."
}
foreach ($s in $Source) { if (-not (Test-Path $s)) { throw "Quelle nicht gefunden: $s" } }

# Controller pruefen, bevor wir irgendwas anlegen
$useScsi = [bool](Get-VMScsiController -VM $vm)
if (-not $useScsi -and $vm.State -ne 'Off') {
    throw "Gen1-VM '$($vm.Name)' laeuft und hat keinen SCSI-Controller. IDE kann nicht im Betrieb angehaengt werden: VM ausschalten oder SCSI-Controller hinzufuegen."
}

# Groesse: Quelldaten + 15 % + 512 MB Reserve, aufgerundet auf GB
if ($SizeGB -le 0) {
    $bytes = ($Source | ForEach-Object { Get-ChildItem $_ -Recurse -File -Force -ErrorAction SilentlyContinue } |
              Measure-Object Length -Sum).Sum
    $SizeGB = [math]::Max(1, [math]::Ceiling(([double]$bytes * 1.15 + 512MB) / 1GB))
}

Write-Host "Erstelle $VhdxPath ($SizeGB GB, dynamisch) ..." -ForegroundColor Cyan
New-VHD -Path $VhdxPath -SizeBytes ($SizeGB * 1GB) -Dynamic | Out-Null

try {
    $disk = Mount-VHD -Path $VhdxPath -Passthru | Get-Disk
    try {
        Initialize-Disk -Number $disk.Number -PartitionStyle GPT
        $part = New-Partition -DiskNumber $disk.Number -UseMaximumSize -AssignDriveLetter
        Format-Volume -Partition $part -FileSystem NTFS -NewFileSystemLabel $Label -Confirm:$false | Out-Null
        $root = Get-DataPartitionRoot $disk.Number

        foreach ($s in $Source) {
            $item = Get-Item $s -Force
            if ($item.PSIsContainer) {
                $name = if ($item.Parent) { $item.Name } else { 'Root_' + $item.Name.TrimEnd(':\') }
                Write-Host "Kopiere Ordner $s ..." -ForegroundColor Cyan
                Invoke-Robocopy $item.FullName (Join-Path $root $name)
            } else {
                Write-Host "Kopiere Datei $s ..." -ForegroundColor Cyan
                Copy-Item $item.FullName -Destination $root -Force
            }
        }
    } finally {
        Dismount-VHD -Path $VhdxPath
    }

    $type = if ($useScsi) { 'SCSI' } else { 'IDE' }
    Write-Host "Haenge VHDX an '$($vm.Name)' ($type) ..." -ForegroundColor Cyan
    Add-VMHardDiskDrive -VM $vm -ControllerType $type -Path $VhdxPath
} catch {
    # Aufraeumen, damit keine halbfertige VHDX liegen bleibt
    if (Get-VHD -Path $VhdxPath -ErrorAction SilentlyContinue | Where-Object Attached) {
        Dismount-VHD -Path $VhdxPath -ErrorAction SilentlyContinue
    }
    if (-not (Get-VMHardDiskDrive -VM $vm | Where-Object Path -eq $VhdxPath)) {
        Remove-Item $VhdxPath -Force -ErrorAction SilentlyContinue
    }
    throw
}

Write-Host ""
Write-Host "Fertig. Disk '$Label' haengt an '$($vm.Name)'." -ForegroundColor Green
Write-Host "WICHTIG: In der VM ist die Disk meist offline (SAN-Policy bei Servern). Kein Neustart noetig:"
Write-Host "  diskmgmt.msc > Rechtsklick auf den neuen Datentraeger > Online"
Write-Host "  (ggf. Partition > Laufwerkbuchstaben und -pfade aendern > Hinzufuegen)"
Write-Host "Oder per PowerShell in der VM:"
Write-Host "  Get-Disk | Where-Object IsOffline | Set-Disk -IsOffline `$false"
Write-Host "  Get-Disk | Where-Object IsReadOnly | Set-Disk -IsReadOnly `$false"
Write-Host ""
Write-Host "Spaeter abhaengen + loeschen:"
Write-Host "  .\VmTransferDisk.ps1 -VMName '$($vm.Name)' -Detach [-CopyBackTo <Ordner>] [-KeepFile]"
