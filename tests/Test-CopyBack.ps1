<#
    Copy-back test, run by the build workflow on a Windows runner (as administrator).
    Recreates the "get data out of the VM" case without a VM:
      a real VHDX is mounted, files are put on the drive root (like a disk used inside a VM),
      then Invoke-Robocopy from VmTransferDisk.ps1 copies the drive root to a host folder.
    Checks: no robocopy error, all files arrived, no Windows system folders copied,
    and the target folder is not hidden/system (robocopy copies those attributes from a drive root).
#>
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
Import-Module (Join-Path $repo 'Localization.psm1') -Force

# Load only the helper functions of the script (the script itself needs Hyper-V)
$ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repo 'VmTransferDisk.ps1'), [ref]$null, [ref]$null)
foreach ($fn in $ast.FindAll({ $args[0] -is [Management.Automation.Language.FunctionDefinitionAst] }, $false)) {
    . ([scriptblock]::Create($fn.Extent.Text))
}

$work   = Join-Path $env:RUNNER_TEMP 'copyback-test'
$vhd    = Join-Path $work 'test.vhdx'
$target = Join-Path $work 'FromVM'
Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
New-Item $work -ItemType Directory | Out-Null
$failed = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { Write-Host "OK    $Name" -ForegroundColor Green }
    else { Write-Host "FAIL  $Name $Detail" -ForegroundColor Red; $script:failed++ }
}

"create vdisk file=`"$vhd`" maximum=256 type=expandable" | Set-Content (Join-Path $work 'dp.txt') -Encoding ASCII
diskpart /s (Join-Path $work 'dp.txt') | Out-Null
Mount-DiskImage -ImagePath $vhd | Out-Null
try {
    $disk = Get-DiskImage -ImagePath $vhd | Get-Disk
    Initialize-Disk -Number $disk.Number -PartitionStyle GPT
    $part = New-Partition -DiskNumber $disk.Number -UseMaximumSize -AssignDriveLetter
    Format-Volume -Partition $part -FileSystem NTFS -NewFileSystemLabel TRANSFER -Confirm:$false | Out-Null
    Enable-MountedDisk $disk
    $root = Get-DataPartitionRoot $disk.Number

    # Data like it was copied onto the disk inside the VM
    New-Item (Join-Path $root 'Logs\App') -ItemType Directory -Force | Out-Null
    Set-Content (Join-Path $root 'Logs\App\app.log') 'log line'
    Set-Content (Join-Path $root 'readme.txt') 'hello'
    # A protected system folder like Windows creates on a used volume
    $svi = Join-Path $root 'System Volume Information'
    if (-not (Test-Path $svi)) { New-Item $svi -ItemType Directory -Force | Out-Null }
    icacls $svi /inheritance:r /grant:r 'SYSTEM:(OI)(CI)F' | Out-Null
    Write-Host "Drive root $root attributes: $((Get-Item $root -Force).Attributes)"

    $err = $null
    try { Invoke-Robocopy $root $target } catch { $err = $_.Exception.Message }
    Check 'robocopy without error' (-not $err) $err
    Check 'file from the root copied'       (Test-Path (Join-Path $target 'readme.txt'))
    Check 'file from a subfolder copied'    (Test-Path (Join-Path $target 'Logs\App\app.log'))
    Check 'system folder not copied'        (-not (Test-Path (Join-Path $target 'System Volume Information')))
    $attr = (Get-Item $target -Force).Attributes
    Check 'target folder not hidden/system' (-not ($attr -band ([IO.FileAttributes]::Hidden -bor [IO.FileAttributes]::System))) "($attr)"

    # copy-back goes into a new folder "Transfer", existing ones are not reused
    $pick = Join-Path $work 'Pick'
    New-Item $pick -ItemType Directory | Out-Null
    Check 'first copy-back folder is "Transfer"'  ((Get-CopyBackFolder $pick) -eq (Join-Path $pick 'Transfer'))
    New-Item (Join-Path $pick 'Transfer') -ItemType Directory | Out-Null
    Check 'existing "Transfer" -> "Transfer (2)"' ((Get-CopyBackFolder $pick) -eq (Join-Path $pick 'Transfer (2)'))
} finally {
    Dismount-DiskImage -ImagePath $vhd | Out-Null
    Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
}

if ($failed) { Write-Host "$failed check(s) failed." -ForegroundColor Red; exit 1 }
Write-Host 'All copy-back checks passed.' -ForegroundColor Green
