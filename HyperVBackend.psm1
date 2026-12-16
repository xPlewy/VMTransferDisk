<#
    Hyper-V-Zugriff für VM Transfer Disk, mit zwei Wegen:
      - Cmdlets: Hyper-V-PowerShell-Modul (Normalfall)
      - WMI:     Notbetrieb über root\virtualization\v2, wenn das Modul fehlt
                 (braucht Windows PowerShell 5.1 wegen Get-WmiObject)

    Alle Funktionen geben einfache Objekte zurück, damit Skript und GUI nicht wissen müssen,
    welcher Weg aktiv ist.
#>

$script:UseWmi = $false
$script:Ns = 'root\virtualization\v2'

function Initialize-HvBackend {
    param([switch]$Wmi)
    $script:UseWmi = [bool]$Wmi
    if ($script:UseWmi) {
        if (-not (Get-Command Get-WmiObject -ErrorAction SilentlyContinue)) {
            throw 'Der Notbetrieb über WMI braucht Windows PowerShell 5.1 (powershell.exe).'
        }
        if (-not (Get-WmiObject -Namespace $script:Ns -Class Msvm_VirtualSystemManagementService -ErrorAction SilentlyContinue)) {
            throw 'Hyper-V-WMI-Schnittstelle nicht gefunden. Läuft das Programm auf einem Hyper-V-Host?'
        }
    } else {
        Import-Module Hyper-V -ErrorAction Stop
    }
}

function Test-HvWmiMode { $script:UseWmi }

# ---------------------------------------------------------------- WMI-Hilfsfunktionen
function Get-WmiVmms { Get-WmiObject -Namespace $script:Ns -Class Msvm_VirtualSystemManagementService }

function Wait-WmiJob($Result, [string]$What) {
    if ($Result.ReturnValue -eq 4096) {
        $job = [wmi]$Result.Job
        while ($job.JobState -in 2, 3, 4) {   # New, Starting, Running
            Start-Sleep -Milliseconds 250
            $job.Get()
        }
        if ($job.JobState -ne 7) { throw "$What fehlgeschlagen: $($job.ErrorDescription) (Code $($job.ErrorCode))" }
    } elseif ($Result.ReturnValue -ne 0) {
        throw "$What fehlgeschlagen (WMI-Code $($Result.ReturnValue))."
    }
}

function Get-WmiVssd([string]$VmId) {
    Get-WmiObject -Namespace $script:Ns -Class Msvm_VirtualSystemSettingData `
        -Filter "VirtualSystemIdentifier='$VmId' AND VirtualSystemType='Microsoft:Hyper-V:System:Realized'"
}

function Get-WmiDefaultSetting([string]$SubType) {
    # Vorlage (Standardwerte) für eine Ressource aus dem Primordial-Pool holen
    $pool = Get-WmiObject -Namespace $script:Ns -Class CIM_ResourcePool `
        -Filter "ResourceSubType='$SubType' AND Primordial=True" | Select-Object -First 1
    if (-not $pool) { throw "Ressourcenpool für $SubType nicht gefunden." }
    $caps = Get-WmiObject -Namespace $script:Ns `
        -Query "ASSOCIATORS OF {$($pool.__PATH)} WHERE ResultClass = Msvm_AllocationCapabilities" | Select-Object -First 1
    $refs = Get-WmiObject -Namespace $script:Ns `
        -Query "REFERENCES OF {$($caps.__PATH)} WHERE ResultClass = Msvm_SettingsDefineCapabilities"
    foreach ($r in $refs) { if ($r.ValueRole -eq 0) { return [wmi]$r.PartComponent } }
    throw "Standardeinstellungen für $SubType nicht gefunden."
}

function Get-WmiVmResources([string]$VmId) {
    $vssd = Get-WmiVssd $VmId
    [pscustomobject]@{
        Vssd    = $vssd
        Rasd    = @(Get-WmiObject -Namespace $script:Ns -Query "ASSOCIATORS OF {$($vssd.__PATH)} WHERE ResultClass = Msvm_ResourceAllocationSettingData")
        Storage = @(Get-WmiObject -Namespace $script:Ns -Query "ASSOCIATORS OF {$($vssd.__PATH)} WHERE ResultClass = Msvm_StorageAllocationSettingData")
    }
}

$script:CtrlSubType = @{
    SCSI = 'Microsoft:Hyper-V:Synthetic SCSI Controller'
    IDE  = 'Microsoft:Hyper-V:Emulated IDE Controller'
}

function ConvertTo-VmState([int]$EnabledState) {
    switch ($EnabledState) {
        2       { 'Running' }
        3       { 'Off' }
        6       { 'Saved' }
        9       { 'Paused' }
        32768   { 'Paused' }
        32769   { 'Saved' }
        32770   { 'Starting' }
        32773   { 'Saving' }
        32774   { 'Stopping' }
        32776   { 'Pausing' }
        32777   { 'Resuming' }
        default { "Other ($EnabledState)" }
    }
}

# ---------------------------------------------------------------- Öffentliche Funktionen

# VMs: Objekte mit Name, Id, State ('Running', 'Off', ...)
function Get-HvVm([string]$Name) {
    if ($script:UseWmi) {
        $all = Get-WmiObject -Namespace $script:Ns -Class Msvm_ComputerSystem |
            Where-Object { $_.Name -match '^[0-9A-Fa-f]{8}-([0-9A-Fa-f]{4}-){3}[0-9A-Fa-f]{12}$' } |
            ForEach-Object { [pscustomobject]@{ Name = $_.ElementName; Id = $_.Name; State = ConvertTo-VmState $_.EnabledState } }
    } else {
        $all = Get-VM | ForEach-Object { [pscustomobject]@{ Name = $_.Name; Id = "$($_.Id)"; State = "$($_.State)" } }
    }
    if (-not $Name) { return $all }
    $found = @($all | Where-Object Name -eq $Name)
    if ($found.Count -eq 0) { throw "VM '$Name' nicht gefunden." }
    if ($found.Count -gt 1) { throw "Mehrere VMs heißen '$Name'." }
    $found[0]
}

function Get-HvDefaultVhdPath {
    if ($script:UseWmi) {
        (Get-WmiObject -Namespace $script:Ns -Class Msvm_VirtualSystemManagementServiceSettingData).DefaultVirtualHardDiskPath
    } else {
        (Get-VMHost).VirtualHardDiskPath
    }
}

function Test-HvScsiController($Vm) {
    if ($script:UseWmi) {
        [bool]((Get-WmiVmResources $Vm.Id).Rasd | Where-Object ResourceSubType -eq $script:CtrlSubType.SCSI)
    } else {
        [bool](Get-VMScsiController -VMName $Vm.Name)
    }
}

# Ist die VHDX an die VM gehängt? -> $null oder Objekt mit ControllerType/-Number/-Location
function Get-HvAttachedDisk($Vm, [string]$Path) {
    if ($script:UseWmi) {
        $res = Get-WmiVmResources $Vm.Id
        $sasd = $res.Storage | Where-Object { $_.HostResource -contains $Path } | Select-Object -First 1
        if (-not $sasd) { return $null }
        $drive = [wmi]$sasd.Parent
        $ctrl = [wmi]$drive.Parent
        $type = if ($ctrl.ResourceSubType -eq $script:CtrlSubType.IDE) { 'IDE' } else { 'SCSI' }
        $ctrls = @($res.Rasd | Where-Object ResourceSubType -eq $script:CtrlSubType[$type] | Sort-Object InstanceID)
        [pscustomobject]@{
            ControllerType     = $type
            ControllerNumber   = [array]::IndexOf(@($ctrls.InstanceID), $ctrl.InstanceID)
            ControllerLocation = [int]$drive.AddressOnParent
        }
    } else {
        Get-VMHardDiskDrive -VMName $Vm.Name | Where-Object Path -eq $Path |
            Select-Object -First 1 ControllerType, ControllerNumber, ControllerLocation
    }
}

function New-HvVhdx([string]$Path, [uint64]$SizeBytes) {
    if ($script:UseWmi) {
        $ims = Get-WmiObject -Namespace $script:Ns -Class Msvm_ImageManagementService
        $sd = ([wmiclass]"root\virtualization\v2:Msvm_VirtualHardDiskSettingData").CreateInstance()
        $sd.Path = $Path
        $sd.Type = 3              # dynamisch
        $sd.Format = 3            # VHDX
        $sd.MaxInternalSize = $SizeBytes
        Wait-WmiJob ($ims.CreateVirtualHardDisk($sd.GetText(1))) 'VHDX erstellen'
    } else {
        New-VHD -Path $Path -SizeBytes $SizeBytes -Dynamic | Out-Null
    }
}

# Auf dem Host einbinden, gibt das Disk-Objekt (Get-Disk) zurück
function Mount-HvVhdx([string]$Path) {
    if ($script:UseWmi) {
        Mount-DiskImage -ImagePath $Path | Out-Null
        Get-DiskImage -ImagePath $Path | Get-Disk
    } else {
        Mount-VHD -Path $Path -Passthru | Get-Disk
    }
}

function Dismount-HvVhdx([string]$Path) {
    if ($script:UseWmi) { Dismount-DiskImage -ImagePath $Path | Out-Null } else { Dismount-VHD -Path $Path }
}

function Test-HvVhdxMounted([string]$Path) {
    if ($script:UseWmi) {
        [bool](Get-DiskImage -ImagePath $Path -ErrorAction SilentlyContinue | Where-Object Attached)
    } else {
        [bool](Get-VHD -Path $Path -ErrorAction SilentlyContinue | Where-Object Attached)
    }
}

# An die VM hängen ($Type = 'SCSI' oder 'IDE'), freien Platz suchen
function Add-HvDisk($Vm, [string]$Type, [string]$Path) {
    if (-not $script:UseWmi) {
        Add-VMHardDiskDrive -VMName $Vm.Name -ControllerType $Type -Path $Path
        return
    }

    $res = Get-WmiVmResources $Vm.Id
    $maxSlot = if ($Type -eq 'IDE') { 1 } else { 63 }
    $target = $null
    foreach ($ctrl in ($res.Rasd | Where-Object ResourceSubType -eq $script:CtrlSubType[$Type] | Sort-Object InstanceID)) {
        $used = @($res.Rasd | Where-Object { $_.Parent -and ([wmi]$_.Parent).InstanceID -eq $ctrl.InstanceID } |
                  ForEach-Object { [int]$_.AddressOnParent })
        $slot = 0..$maxSlot | Where-Object { $_ -notin $used } | Select-Object -First 1
        if ($null -ne $slot) { $target = @{ Ctrl = $ctrl; Slot = $slot }; break }
    }
    if (-not $target) { throw "Kein freier $Type-Anschluss an der VM." }

    $vmms = Get-WmiVmms

    # 1. Laufwerk an den Controller
    $drive = Get-WmiDefaultSetting 'Microsoft:Hyper-V:Synthetic Disk Drive'
    $drive.Parent = $target.Ctrl.__PATH
    $drive.AddressOnParent = "$($target.Slot)"
    Wait-WmiJob ($vmms.AddResourceSettings($res.Vssd.__PATH, @($drive.GetText(1)))) 'Laufwerk hinzufügen'

    $newDrive = (Get-WmiVmResources $Vm.Id).Rasd | Where-Object {
        $_.ResourceSubType -eq 'Microsoft:Hyper-V:Synthetic Disk Drive' -and $_.Parent -and
        ([wmi]$_.Parent).InstanceID -eq $target.Ctrl.InstanceID -and [int]$_.AddressOnParent -eq $target.Slot
    } | Select-Object -First 1
    if (-not $newDrive) { throw 'Neu angelegtes Laufwerk nicht gefunden.' }

    # 2. VHDX in das Laufwerk
    try {
        $vhd = Get-WmiDefaultSetting 'Microsoft:Hyper-V:Virtual Hard Disk'
        $vhd.Parent = $newDrive.__PATH
        $vhd.HostResource = @($Path)
        Wait-WmiJob ($vmms.AddResourceSettings($res.Vssd.__PATH, @($vhd.GetText(1)))) 'VHDX einlegen'
    } catch {
        # leeres Laufwerk wieder entfernen
        $vmms.RemoveResourceSettings(@($newDrive.__PATH)) | Out-Null
        throw
    }
}

function Remove-HvDisk($Vm, [string]$Path) {
    if (-not $script:UseWmi) {
        Get-VMHardDiskDrive -VMName $Vm.Name | Where-Object Path -eq $Path | Remove-VMHardDiskDrive
        return
    }
    $res = Get-WmiVmResources $Vm.Id
    $sasd = $res.Storage | Where-Object { $_.HostResource -contains $Path } | Select-Object -First 1
    if (-not $sasd) { return }
    $drivePath = $sasd.Parent
    $vmms = Get-WmiVmms
    Wait-WmiJob ($vmms.RemoveResourceSettings(@($sasd.__PATH))) 'VHDX auswerfen'
    Wait-WmiJob ($vmms.RemoveResourceSettings(@($drivePath))) 'Laufwerk entfernen'
}

Export-ModuleMember -Function Initialize-HvBackend, Test-HvWmiMode, Get-HvVm, Get-HvDefaultVhdPath,
    Test-HvScsiController, Get-HvAttachedDisk, New-HvVhdx, Mount-HvVhdx, Dismount-HvVhdx,
    Test-HvVhdxMounted, Add-HvDisk, Remove-HvDisk
