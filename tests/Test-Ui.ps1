<#
    UI smoke test for VmTransferDisk.exe, run by the build workflow on a Windows runner.
    Starts the EXE, reads the window texts with UI Automation and checks:
      - default language = Windows display language (English on the runner)
      - -Language de / -Language en
      - the DE | EN toggle in the header switches live and is remembered for the next start
      - the "get data out of the VM" mode switches the attach button and shows the hint
      - the tab "Direct from the VM (no disk)" and the guest window (-Mode Guest)
    Exits with code 1 if a check fails, so no release is created.
#>
param([string]$Exe = '.\VmTransferDisk.exe')

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
$A = [Windows.Automation.AutomationElement]
$regPath = 'HKCU:\Software\VMTransferDisk'
$exePath = (Resolve-Path $Exe).Path
$script:failed = 0

$english = 'Create VHDX & attach', 'Virtual machine', 'Detach from VM', 'Log'
$german  = 'VHDX erstellen & anhängen', 'Virtuelle Maschine', 'Von VM abhängen', 'Protokoll'

function Start-App([string[]]$ExeArgs) {
    # The runner is itself a VM: host-window cases run explicitly in host mode
    if ($ExeArgs -notcontains '-Mode') { $ExeArgs = @('-Mode', 'Host') + $ExeArgs }
    $p = if ($ExeArgs) { Start-Process $exePath -ArgumentList $ExeArgs -PassThru } else { Start-Process $exePath -PassThru }
    $cond = New-Object Windows.Automation.PropertyCondition($A::ProcessIdProperty, $p.Id)
    $w = $null
    for ($i = 0; $i -lt 60 -and -not $w; $i++) {
        Start-Sleep -Milliseconds 500
        $w = $A::RootElement.FindFirst([Windows.Automation.TreeScope]::Children, $cond)
    }
    if (-not $w) { throw "No window after 30 s (args: $ExeArgs)." }
    Start-Sleep -Seconds 2   # let layout and texts settle
    [pscustomobject]@{ Process = $p; Window = $w }
}

function Stop-App($App) {
    if (-not $App.Process.HasExited) { Stop-Process -Id $App.Process.Id -Force; $App.Process.WaitForExit() }
}

# Names of all visible elements (UI Automation also lists collapsed ones, those report IsOffscreen)
function Get-Texts($App) {
    @($App.Window.FindAll([Windows.Automation.TreeScope]::Descendants, [Windows.Automation.Condition]::TrueCondition) |
      Where-Object { -not $_.Current.IsOffscreen } | ForEach-Object { $_.Current.Name } | Where-Object { $_ })
}

function Invoke-Button($App, [string]$Name) {
    $cond = New-Object Windows.Automation.AndCondition(
        (New-Object Windows.Automation.PropertyCondition($A::NameProperty, $Name)),
        (New-Object Windows.Automation.PropertyCondition($A::ControlTypeProperty, [Windows.Automation.ControlType]::Button)))
    $btn = $App.Window.FindFirst([Windows.Automation.TreeScope]::Descendants, $cond)
    if (-not $btn) { throw "Button '$Name' not found." }
    $btn.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke()
    Start-Sleep -Seconds 1
}

function Select-Radio($App, [string]$Name) {
    $cond = New-Object Windows.Automation.PropertyCondition($A::NameProperty, $Name)
    $rb = $App.Window.FindFirst([Windows.Automation.TreeScope]::Descendants, $cond)
    if (-not $rb) { throw "Radio button '$Name' not found." }
    $rb.GetCurrentPattern([Windows.Automation.SelectionItemPattern]::Pattern).Select()
    Start-Sleep -Seconds 1
}

function Assert-Texts([string]$Case, $App, [string[]]$Expect, [string[]]$NotExpect) {
    $texts = Get-Texts $App
    $missing = @($Expect | Where-Object { $_ -notin $texts })
    $wrong   = @($NotExpect | Where-Object { $_ -in $texts })
    if ($missing.Count -or $wrong.Count) {
        Write-Host "FAIL  $Case" -ForegroundColor Red
        if ($missing.Count) { Write-Host "      missing:    $($missing -join ' | ')" }
        if ($wrong.Count)   { Write-Host "      unexpected: $($wrong -join ' | ')" }
        Write-Host "      window texts: $($texts -join ' | ')"
        $script:failed++
    } else {
        Write-Host "OK    $Case" -ForegroundColor Green
    }
}

function Assert-Language([string]$Case, $App, [string]$Lang) {
    $texts = Get-Texts $App
    $expect = if ($Lang -eq 'de') { $german } else { $english }
    $other  = if ($Lang -eq 'de') { $english } else { $german }
    $missing = @($expect | Where-Object { $_ -notin $texts })
    $wrong   = @($other  | Where-Object { $_ -in $texts })
    if ($missing.Count -or $wrong.Count) {
        Write-Host "FAIL  $Case (expected $Lang)" -ForegroundColor Red
        if ($missing.Count) { Write-Host "      missing:    $($missing -join ' | ')" }
        if ($wrong.Count)   { Write-Host "      unexpected: $($wrong -join ' | ')" }
        Write-Host "      window texts: $($texts -join ' | ')"
        $script:failed++
    } else {
        Write-Host "OK    $Case ($Lang)" -ForegroundColor Green
    }
}

function Test-Case([string]$Case, [string[]]$ExeArgs, [string]$Lang, [scriptblock]$Then) {
    $app = Start-App $ExeArgs
    try {
        Assert-Language $Case $app $Lang
        if ($Then) { & $Then $app }
    } finally {
        Stop-App $app
    }
}

Remove-Item $regPath -Recurse -Force -ErrorAction SilentlyContinue
try {
    Write-Host "UI culture of the runner: $([Globalization.CultureInfo]::CurrentUICulture.Name)"
    Write-Host "Runner: vmms service: $([bool](Get-Service vmms -ErrorAction SilentlyContinue)), Hyper-V module: $([bool](Get-Module -ListAvailable Hyper-V))"
    Test-Case 'default'      @()                  'en'
    Test-Case '-Language de' @('-Language', 'de') 'de'
    Test-Case '-Language en' @('-Language', 'en') 'en'
    Test-Case 'toggle to DE' @() 'en' {
        param($app)
        Invoke-Button $app 'DE'
        Assert-Language 'after clicking DE' $app 'de'
    }
    Test-Case 'saved DE, then toggle to EN' @() 'de' {
        param($app)
        Invoke-Button $app 'EN'
        Assert-Language 'after clicking EN' $app 'en'
    }
    Test-Case 'saved EN'     @()                  'en'
    Test-Case '-Language de wins over saved EN' @('-Language', 'de') 'de'
    Test-Case 'tab: direct from the VM' @('-Language', 'en') 'en' {
        param($app)
        Invoke-Button $app 'Direct from the VM (no disk)'
        Assert-Texts 'direct tab' $app @('Receive files directly from the VM', 'Target folder on the host', 'Start receiving', 'Not receiving') @('Create VHDX & attach')
        Invoke-Button $app 'With transfer disk'
        Assert-Texts 'back to the disk tab' $app @('Create VHDX & attach') @('Start receiving')
    }
    $app = Start-App @('-Mode', 'Guest', '-Language', 'en')
    try {
        Assert-Texts 'guest window (en)' $app @('Send to the host', 'Send to host', 'Subfolder on the host (optional):', '+ Folder') @('Create VHDX & attach')
        Invoke-Button $app 'DE'
        Assert-Texts 'guest window after clicking DE' $app @('An den Host senden', 'Unterordner auf dem Host (optional):', '+ Ordner') @('Send to host')
    } finally { Stop-App $app }
    Remove-Item $regPath -Recurse -Force -ErrorAction SilentlyContinue
    Test-Case 'mode: get data out of the VM' @('-Language', 'en') 'en' {
        param($app)
        Select-Radio $app 'Get data out of the VM (empty disk)'
        Assert-Texts 'empty-disk mode' $app @('Create empty VHDX & attach', 'Afterwards copy the contents back to:') @('Create VHDX & attach', '+ Folder')
        Select-Radio $app 'Copy data into the VM'
        Assert-Texts 'back to copy-in mode' $app @('Create VHDX & attach', '+ Folder') @('Create empty VHDX & attach')
    }
} finally {
    Remove-Item $regPath -Recurse -Force -ErrorAction SilentlyContinue
}

if ($script:failed) { Write-Host "$script:failed check(s) failed." -ForegroundColor Red; exit 1 }
Write-Host 'All UI checks passed.' -ForegroundColor Green
