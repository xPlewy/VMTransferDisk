<#
.SYNOPSIS
    "Virtual USB stick" for Hyper-V: put data into a temporary VHDX and attach it to a VM.

.DESCRIPTION
    Attach mode (default):
      1. Creates a dynamic VHDX (size calculated from the source data or set with -SizeGB)
      2. Mounts it on the host, initializes (GPT) and formats it (NTFS)
      3. Copies the source data onto it (robocopy)
      4. Dismounts it and attaches it to the VM (SCSI = hot-add while the VM is running)

    Detach mode (-Detach):
      Detaches the VHDX from the VM, optionally copies its contents into a new folder
      "Transfer" inside -CopyBackTo (e.g. to get data out of the VM) and deletes the file
      (unless -KeepFile). Also works for a kept VHDX that is no longer attached.

.EXAMPLE
    .\VmTransferDisk.ps1 -VMName SRV01 -Source D:\Install\Patches, D:\Tools\setup.exe

.EXAMPLE
    .\VmTransferDisk.ps1 -VMName SRV01 -Detach

.EXAMPLE
    .\VmTransferDisk.ps1 -VMName SRV01 -Detach -CopyBackTo D:\Logs\SRV01

.NOTES
    If the Hyper-V PowerShell module is missing, the script switches to fallback mode via WMI.
    -UseWmi forces the fallback mode (for testing). -Language de|en overrides the display language.
    Needs HyperVBackend.psm1 and Localization.psm1 in the same folder.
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

    # Default: Hyper-V default path for virtual hard disks
    [string]$VhdxPath,

    # Force fallback mode via WMI (otherwise used automatically when the Hyper-V module is missing)
    [switch]$UseWmi,

    # Display language: de or en (default: Windows display language)
    [ValidateSet('', 'de', 'en')]
    [string]$Language = ''
)

$ErrorActionPreference = 'Stop'

# Load texts and Hyper-V access (the GUI loads them beforehand)
if (-not (Get-Command Expand-UiText -ErrorAction SilentlyContinue)) {
    Import-Module (Join-Path $PSScriptRoot 'Localization.psm1') -Force
}
if (-not (Get-Command Initialize-HvBackend -ErrorAction SilentlyContinue)) {
    Import-Module (Join-Path $PSScriptRoot 'HyperVBackend.psm1') -Force
}
Set-UiLanguage $Language

if (-not $UseWmi -and -not (Get-Module -ListAvailable -Name Hyper-V)) {
    Write-Warning (T 'Core.ModuleMissing')
    $UseWmi = $true
}
Initialize-HvBackend -Wmi:$UseWmi
if ($UseWmi) { Write-Host (T 'Core.ModeWmi') -ForegroundColor Yellow }

$vm = Get-HvVm -Name $VMName
if (-not $VhdxPath) {
    # VM names may contain characters that are not allowed in file names
    $VhdxPath = Join-Path (Get-HvDefaultVhdPath) ("Transfer_" + ($vm.Name -replace '[\\/:*?"<>|\[\]]', '_') + ".vhdx")
}
if (-not [IO.Path]::IsPathRooted($VhdxPath) -or [IO.Path]::GetExtension($VhdxPath) -ne '.vhdx') {
    throw (T 'Core.BadPath' $VhdxPath)
}

function Invoke-Robocopy([string]$From, [string]$To) {
    # Own process without a window, so nothing pops up from the GUI/EXE.
    # "X:\" -> "X:\." otherwise the backslash escapes the closing quote.
    # /XD: Windows system folders on a disk used inside a VM (access denied -> robocopy error).
    $f = if ($From.EndsWith('\')) { "$From." } else { $From }
    $t = if ($To.EndsWith('\')) { "$To." } else { $To }
    $psi = [Diagnostics.ProcessStartInfo]::new('robocopy.exe',
        "`"$f`" `"$t`" /E /COPY:DAT /R:1 /W:1 /NFL /NDL /NP /NJH /XD `"System Volume Information`" `"`$RECYCLE.BIN`"")
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $p = [Diagnostics.Process]::Start($psi)
    while ($null -ne ($line = $p.StandardOutput.ReadLine())) {
        if ($line.Trim()) { Write-Host $line.Trim() }
    }
    $p.WaitForExit()

    # Copying from a drive root gives the target folder the root's attributes (hidden + system),
    # so it "disappears" in Explorer. Make it visible again.
    if (Test-Path -LiteralPath $To) {
        $dir = Get-Item -LiteralPath $To -Force
        $dir.Attributes = $dir.Attributes -band -bnot ([IO.FileAttributes]::Hidden -bor [IO.FileAttributes]::System)
    }
    if ($p.ExitCode -ge 8) { throw (T 'Core.Robocopy' $p.ExitCode $From $To) }
}

# New folder "Transfer" inside the chosen target; "Transfer (2)", ... if it already exists
function Get-CopyBackFolder([string]$Target) {
    $folder = Join-Path $Target 'Transfer'
    for ($n = 2; Test-Path -LiteralPath $folder; $n++) { $folder = Join-Path $Target "Transfer ($n)" }
    $folder
}

# After mounting on the host: a disk used inside the VM can come up offline/read-only (SAN policy)
function Enable-MountedDisk($Disk) {
    $d = Get-Disk -Number $Disk.Number
    if ($d.IsOffline)  { Set-Disk -Number $d.Number -IsOffline $false }
    if ($d.IsReadOnly) { Set-Disk -Number $d.Number -IsReadOnly $false }
}

function Get-DataPartitionRoot([int]$DiskNumber) {
    $part = Get-Partition -DiskNumber $DiskNumber | Where-Object Type -eq 'Basic' | Select-Object -First 1
    if (-not $part) { throw (T 'Core.NoPartition' $DiskNumber) }
    if (-not $part.DriveLetter -or $part.DriveLetter -eq [char]0) {
        $part | Add-PartitionAccessPath -AssignDriveLetter
        $part = Get-Partition -DiskNumber $DiskNumber -PartitionNumber $part.PartitionNumber
    }
    return "$($part.DriveLetter):\"
}

# ---------------------------------------------------------------- DETACH
if ($Detach) {
    if (Get-HvAttachedDisk $vm $VhdxPath) {
        Write-Host (T 'Core.Detaching' $VhdxPath $vm.Name) -ForegroundColor Cyan
        Remove-HvDisk $vm $VhdxPath
    } else {
        # e.g. a kept VHDX: copy back and/or delete it without detaching
        Write-Host (T 'Core.NotAttached' $vm.Name) -ForegroundColor Cyan
    }

    if (-not (Test-Path -LiteralPath $VhdxPath)) { Write-Warning (T 'Core.FileMissing' $VhdxPath); return }

    if ($CopyBackTo) {
        $disk = Mount-HvVhdx $VhdxPath
        try {
            Enable-MountedDisk $disk
            $root = Get-DataPartitionRoot $disk.Number
            $target = Get-CopyBackFolder $CopyBackTo
            Write-Host (T 'Core.CopyBack' $root $target) -ForegroundColor Cyan
            Invoke-Robocopy $root $target
        } finally {
            Dismount-HvVhdx $VhdxPath
        }
    }

    if ($KeepFile) {
        Write-Host (T 'Core.Kept' $VhdxPath) -ForegroundColor Green
    } else {
        Remove-Item -LiteralPath $VhdxPath -Force
        Write-Host (T 'Core.Deleted' $VhdxPath) -ForegroundColor Green
    }
    return
}

# ---------------------------------------------------------------- ATTACH
if (Test-Path -LiteralPath $VhdxPath) { throw (T 'Core.Exists' $VhdxPath) }
$vhdxDir = Split-Path $VhdxPath -Parent
if (-not (Test-Path -LiteralPath $vhdxDir)) { New-Item -ItemType Directory -Path $vhdxDir -Force | Out-Null }
foreach ($s in $Source) { if (-not (Test-Path -LiteralPath $s)) { throw (T 'Core.SourceMissing' $s) } }

# Check the controller before creating anything
$useScsi = Test-HvScsiController $vm
if (-not $useScsi -and $vm.State -ne 'Off') { throw (T 'Core.Gen1Running' $vm.Name) }

# Size: source data + 15 % + 512 MB reserve, rounded up to whole GB
if ($SizeGB -le 0) {
    $bytes = ($Source | ForEach-Object { Get-ChildItem -LiteralPath $_ -Recurse -File -Force -ErrorAction SilentlyContinue } |
              Measure-Object Length -Sum).Sum
    $SizeGB = [math]::Max(1, [math]::Ceiling(([double]$bytes * 1.15 + 512MB) / 1GB))
}

Write-Host (T 'Core.Creating' $VhdxPath $SizeGB) -ForegroundColor Cyan
New-HvVhdx $VhdxPath ([uint64]$SizeGB * 1GB)

try {
    $disk = Mount-HvVhdx $VhdxPath
    try {
        Enable-MountedDisk $disk
        Initialize-Disk -Number $disk.Number -PartitionStyle GPT
        $part = New-Partition -DiskNumber $disk.Number -UseMaximumSize -AssignDriveLetter
        Format-Volume -Partition $part -FileSystem NTFS -NewFileSystemLabel $Label -Confirm:$false | Out-Null
        $root = Get-DataPartitionRoot $disk.Number

        foreach ($s in $Source) {
            $item = Get-Item -LiteralPath $s -Force
            if ($item.PSIsContainer) {
                $name = if ($item.Parent) { $item.Name } else { 'Root_' + $item.Name.TrimEnd(':\') }
                Write-Host (T 'Core.CopyFolder' $s) -ForegroundColor Cyan
                Invoke-Robocopy $item.FullName (Join-Path $root $name)
            } else {
                Write-Host (T 'Core.CopyFile' $s) -ForegroundColor Cyan
                Copy-Item -LiteralPath $item.FullName -Destination $root -Force
            }
        }
    } finally {
        Dismount-HvVhdx $VhdxPath
    }

    $type = if ($useScsi) { 'SCSI' } else { 'IDE' }
    Write-Host (T 'Core.Attaching' $vm.Name $type) -ForegroundColor Cyan
    Add-HvDisk $vm $type $VhdxPath
} catch {
    # Clean up so no half-finished VHDX is left behind
    if (Test-HvVhdxMounted $VhdxPath) {
        try { Dismount-HvVhdx $VhdxPath } catch { }
    }
    if (-not (Get-HvAttachedDisk $vm $VhdxPath)) {
        Remove-Item -LiteralPath $VhdxPath -Force -ErrorAction SilentlyContinue
    }
    throw
}

Write-Host ""
Write-Host (T 'Core.Done' $Label $vm.Name) -ForegroundColor Green
Write-Host (T 'Core.Offline1')
Write-Host (T 'Core.Offline2')
Write-Host (T 'Core.Offline3')
Write-Host (T 'Core.Offline4')
Write-Host "  Get-Disk | Where-Object IsOffline | Set-Disk -IsOffline `$false"
Write-Host "  Get-Disk | Where-Object IsReadOnly | Set-Disk -IsReadOnly `$false"
Write-Host ""
Write-Host (T 'Core.Later')
Write-Host "  .\VmTransferDisk.ps1 -VMName '$($vm.Name)' -Detach [-CopyBackTo <folder>] [-KeepFile]"
