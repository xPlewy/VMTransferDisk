<#
    Tests for the direct transfer VM -> host (DirectTransfer.psm1), run by the build workflow.
      1. Path checks: the host must never write outside the target folder
      2. Protocol round trip in memory: folders, subfolder, umlauts, a big file, unique names
      3. On Windows: a real Hyper-V socket connection over loopback (receiver + sender)
#>
param([switch]$SkipHvSocket)
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
Import-Module (Join-Path $repo 'DirectTransfer.psm1') -Force
$P = [VmTransferDisk.TransferProtocol]
$failed = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { Write-Host "OK    $Name" -ForegroundColor Green }
    else { Write-Host "FAIL  $Name $Detail" -ForegroundColor Red; $script:failed++ }
}
function Get-Tree([string]$Root) {
    Get-ChildItem $Root -Recurse -File | Sort-Object FullName | ForEach-Object {
        $_.FullName.Substring($Root.Length).TrimStart('\', '/').Replace('\', '/') + ' ' + (Get-FileHash $_.FullName -Algorithm SHA256).Hash
    }
}

$tmp = if ($env:RUNNER_TEMP) { $env:RUNNER_TEMP } else { [IO.Path]::GetTempPath() }
$work = Join-Path $tmp ('direct-test-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$src = Join-Path $work 'src'
$root = Join-Path $work 'target'
New-Item (Join-Path $src 'Logs/Übersicht') -ItemType Directory -Force | Out-Null
Set-Content (Join-Path $src 'Logs/app.log') 'log line'
Set-Content (Join-Path $src 'Logs/Übersicht/Prüfung äöü.txt') 'umlauts'
$big = New-Object byte[] (3MB + 123); (New-Object Random 42).NextBytes($big)
[IO.File]::WriteAllBytes((Join-Path $src 'big.bin'), $big)
Set-Content (Join-Path $src 'single.txt') 'single file'

try {
    # ---- 1. path checks
    New-Item $root -ItemType Directory -Force | Out-Null
    foreach ($bad in '../evil.txt', '..\evil.txt', 'a/../../evil.txt', 'C:/Windows/evil.txt', '/etc/evil', 'CON', 'sub/NUL.txt', 'a//b', 'name.', '') {
        $threw = $false
        try { $P::SafeTarget($root, $bad) | Out-Null } catch { $threw = $true }
        Check "rejects path '$bad'" $threw
    }
    $good = $P::SafeTarget($root, 'Sub/Ordner/datei äöü.txt')
    Check 'accepts a normal relative path' ($good.StartsWith((Resolve-Path $root).Path))

    # ---- 2. protocol round trip in memory
    $ev = New-Object 'System.Collections.Concurrent.ConcurrentQueue[string[]]'
    $files = $P::CollectFiles(@((Join-Path $src 'Logs'), (Join-Path $src 'big.bin'), (Join-Path $src 'single.txt')), 'FromVM', $ev)
    Check 'collects all files' ($files.Count -eq 4) "($($files.Count))"
    $wire = New-Object IO.MemoryStream
    $ack = New-Object IO.MemoryStream
    $bw = New-Object IO.BinaryWriter($ack); $bw.Write([byte]1); $bw.Write([int]4); $bw.Flush(); $ack.Position = 0
    $sent = $P::Send($wire, $ack, $files, $ev)
    $in = New-Object IO.MemoryStream(, $wire.ToArray())
    $ackOut = New-Object IO.MemoryStream
    $received = $P::Receive($in, $ackOut, $root, $ev)
    Check 'sent and received 4 files' ($sent -eq 4 -and $received -eq 4) "(sent $sent, received $received)"
    $expected = @(Get-Tree $src | Where-Object { $_ -notmatch '^single|^big' } | ForEach-Object { 'FromVM/' + $_ }) +
                @(Get-Tree $src | Where-Object { $_ -match '^single|^big' } | ForEach-Object { 'FromVM/' + $_ }) | Sort-Object
    $actual = @(Get-Tree $root) | Sort-Object
    Check 'files arrive with folders, names and content' (($expected -join "`n") -eq ($actual -join "`n")) "`n  expected: $($expected -join ' | ')`n  actual:   $($actual -join ' | ')"

    # same batch again: existing files get " (2)"
    $in.Position = 0
    $P::Receive($in, (New-Object IO.MemoryStream), $root, $ev) | Out-Null
    Check 'existing files are not overwritten' (Test-Path (Join-Path $root 'FromVM/single (2).txt'))

    # a manipulated sender trying to escape the folder
    $evil = New-Object IO.MemoryStream
    $w = New-Object IO.BinaryWriter($evil, [Text.Encoding]::UTF8)
    $w.Write([Text.Encoding]::ASCII.GetBytes('VMTD0001')); $w.Write([byte]1); $w.Write('../../escaped.txt'); $w.Write([long]1); $w.Write([byte]65); $w.Write([byte]0); $w.Flush()
    $evil.Position = 0
    $threw = $false
    try { $P::Receive($evil, (New-Object IO.MemoryStream), $root, $ev) | Out-Null } catch { $threw = $true }
    Check 'manipulated path is refused and nothing written outside' ($threw -and -not (Test-Path (Join-Path $work '../escaped.txt')) -and -not (Test-Path (Join-Path $work 'escaped.txt')))

    # ---- 3. real Hyper-V socket over loopback (Windows only)
    if (-not $SkipHvSocket) {
        $root2 = Join-Path $work 'target-hv'
        $recv = Start-DirectReceiver -VmId ([guid]::Empty) -TargetFolder $root2
        try {
            $sender = Start-DirectSender -Paths @((Join-Path $src 'Logs'), (Join-Path $src 'big.bin')) -SubFolder 'HV' -TargetVmId ([VmTransferDisk.HvEndPoint]::Loopback)
            for ($i = 0; $i -lt 60 -and -not $sender.Done; $i++) { Start-Sleep -Milliseconds 500 }
            Start-Sleep -Milliseconds 500
            $events = @(); $e = $null
            while ($sender.Events.TryDequeue([ref]$e)) { $events += ($e -join ' | ') }
            while ($recv.Events.TryDequeue([ref]$e)) { $events += 'host: ' + ($e -join ' | ') }
            $events | ForEach-Object { Write-Host "      $_" }
            Check 'Hyper-V socket transfer succeeded' $sender.Success
            Check 'files arrived over the Hyper-V socket' ((Test-Path (Join-Path $root2 'HV/big.bin')) -and (Test-Path (Join-Path $root2 'HV/Logs/Übersicht/Prüfung äöü.txt')))
        } finally {
            $recv.Stop()
        }
    }
} finally {
    Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
}

if ($failed) { Write-Host "$failed check(s) failed." -ForegroundColor Red; exit 1 }
Write-Host 'All direct transfer checks passed.' -ForegroundColor Green
