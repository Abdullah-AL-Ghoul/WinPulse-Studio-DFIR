#Requires -Version 5.1
<#
.SYNOPSIS
    WinPulse Studio v7.0 — Engine Self-Test, Pinned Live Before/After Benchmark Suite,
    and HTML-Encoded / CSP-Safe Standalone Printable Report Generator.
#>

Set-StrictMode -Version Latest

function Get-WPBenchFilePath {
    return (Join-Path $script:WPVaultRoot 'benchmarks.json')
}

function ConvertTo-WPHtmlEnc {
    param($Val)
    return [System.Net.WebUtility]::HtmlEncode("$Val")
}

function Invoke-WPSelfTest {
    param(
        $CacheMeta = $null,
        [int]$RunspaceActiveCount = 2
    )
    $checks = @()
    $swAll = [System.Diagnostics.Stopwatch]::StartNew()

    # 1. Runtime & Privileges
    $isAdm = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    $checks += [PSCustomObject]@{
        Id='runtime'; Status='PASS'
        TitleAr='بيئة PowerShell والصلاحيات'; TitleEn='PowerShell Runtime & Privileges'
        Detail="PS $($PSVersionTable.PSVersion) | CLR $($PSVersionTable.CLRVersion) | Admin=$isAdm"
    }

    # 2. Safety Vault Writability & Baseline Snapshot
    $vaultOk = (Test-Path -LiteralPath $script:WPVaultRoot)
    $snaps = @(Get-ChildItem -LiteralPath $script:WPVaultRoot -Directory -Filter 'Snapshot_*' -ErrorAction SilentlyContinue)
    $rbValid = $true
    if ($snaps.Count -gt 0) {
        $rbPath = Join-Path $snaps[0].FullName 'Rollback.ps1'
        if (Test-Path -LiteralPath $rbPath) {
            $e = $null; [void][System.Management.Automation.Language.Parser]::ParseFile($rbPath, [ref]$null, [ref]$e)
            $rbValid = (-not $e -or $e.Count -eq 0)
        }
    }
    $checks += [PSCustomObject]@{
        Id='vault'; Status=$(if ($vaultOk -and $rbValid) { 'PASS' } else { 'FAIL' })
        TitleAr='خزنة الأمان وقابلية التراجع'; TitleEn='Safety Vault & Rollback Readiness'
        Detail="VaultExists=$vaultOk | Snapshots=$($snaps.Count) | RollbackAST=$rbValid"
    }

    # 3. Telemetry Read-Back Speed
    $swT = [System.Diagnostics.Stopwatch]::StartNew()
    $tel = $null; try { $tel = Get-WPLiveTelemetry } catch { }
    $swT.Stop()
    $checks += [PSCustomObject]@{
        Id='telemetry'; Status=$(if ($tel -and $tel.RAMUsableGB -gt 0) { 'PASS' } else { 'FAIL' })
        TitleAr='محرك القياس اللحظي'; TitleEn='Live Telemetry Probe'
        Detail=$(if ($tel) { "RAM=$($tel.RAMUsedGB)/$($tel.RAMUsableGB)GB | CPU=$($tel.CPUPercent)% | $([int]$swT.ElapsedMilliseconds)ms" } else { 'Telemetry returned null' })
    }

    # 4. Registry Read-Back & Catalog Integrity
    $defs = Get-WPTweakDefinitions
    $seenIds = @{}; $dupCnt = 0
    foreach ($d in $defs) {
        $tid = "$($d['Id'])"
        if ($seenIds.ContainsKey($tid)) { $dupCnt++ } else { $seenIds[$tid] = $true }
    }
    $curVer = Get-WPRegValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'ProductName' ''
    $checks += [PSCustomObject]@{
        Id='catalog'; Status=$(if ($defs.Count -ge 50 -and $dupCnt -eq 0 -and $curVer) { 'PASS' } else { 'FAIL' })
        TitleAr='سلامة كتالوج التعديلات والريجستري'; TitleEn='Tweaks Catalog & Registry Readback'
        Detail="$($defs.Count) vetted tweaks | DuplicateIDs=$dupCnt | RegistryRead='$curVer'"
    }

    # 5. Services SCM & Registry Enumeration Check
    $svcCount = 0
    try { $svcCount = @(Get-Service -ErrorAction Stop).Count } catch { }
    if ($svcCount -eq 0) {
        try { $svcCount = @(Get-ChildItem -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services' -ErrorAction SilentlyContinue).Count } catch { }
    }
    $checks += [PSCustomObject]@{
        Id='services'; Status=$(if ($svcCount -ge 40) { 'PASS' } else { 'FAIL' })
        TitleAr='فاحص خدمات ويندوز (SCM)'; TitleEn='Windows Services SCM Enumeration'
        Detail="Detected $svcCount Windows services"
    }

    # 6. Temp Disk Non-Destructive Write/Read Test
    $ioOk = $false
    $probeFile = Join-Path $env:TEMP ("wp_probe_" + [guid]::NewGuid().ToString().Substring(0, 6) + '.tmp')
    try {
        [System.IO.File]::WriteAllText($probeFile, 'WINPULSE_IO_OK')
        $ioOk = ([System.IO.File]::ReadAllText($probeFile) -eq 'WINPULSE_IO_OK')
        Remove-Item -LiteralPath $probeFile -Force -ErrorAction SilentlyContinue
    } catch { }
    $checks += [PSCustomObject]@{
        Id='diskio'; Status=$(if ($ioOk) { 'PASS' } else { 'FAIL' })
        TitleAr='سلامة القراءة والكتابة المؤقتة'; TitleEn='Temp Directory I/O Integrity'
        Detail="Write+Read+Cleanup=$ioOk ($env:TEMP)"
    }

    # 7. Native C# Worker Pool & Warm Cache
    $warmCnt = 0
    if ($null -ne $CacheMeta) {
        if ($CacheMeta -is [System.Collections.IDictionary]) { $warmCnt = $CacheMeta.Count }
        else { $warmCnt = @($CacheMeta.PSObject.Properties).Count }
    }
    $checks += [PSCustomObject]@{
        Id='runspaces'; Status=$(if ($RunspaceActiveCount -ge 2 -and $warmCnt -ge 3) { 'PASS' } elseif ($RunspaceActiveCount -ge 1) { 'WARN' } else { 'FAIL' })
        TitleAr='محرك C# ومجمع العمال الخلفي'; TitleEn='Native C# Core & Worker Pool'
        Detail="ActiveWorkers=$RunspaceActiveCount | WarmSlices=$warmCnt"
    }

    # 8. Honest Authenticode Signature Check
    $rootDir = if ($script:WPAppRoot) { $script:WPAppRoot } else { Split-Path -Parent $script:WPVaultRoot }
    $exePath = Join-Path $rootDir 'WinPulseStudio.exe'
    $sigStatus = 'NotBuilt'
    if (Test-Path -LiteralPath $exePath) {
        try {
            $sig = Get-AuthenticodeSignature -FilePath $exePath -ErrorAction Stop
            $sigStatus = "$($sig.Status)"
        } catch { $sigStatus = 'CheckError' }
    }
    $checks += [PSCustomObject]@{
        Id='signature'; Status=$(if ($sigStatus -eq 'Valid') { 'PASS' } else { 'WARN' })
        TitleAr='التوقيع الرقمي للمشغّل EXE'; TitleEn='Executable Authenticode Signature'
        Detail="WinPulseStudio.exe: $sigStatus"
    }

    $swAll.Stop()
    $passCnt = @($checks | Where-Object { $_.Status -eq 'PASS' }).Count
    $failCnt = @($checks | Where-Object { $_.Status -eq 'FAIL' }).Count
    return [PSCustomObject]@{
        OK         = ($failCnt -eq 0)
        Timestamp  = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
        ElapsedMs  = [int]$swAll.ElapsedMilliseconds
        Passed     = $passCnt
        Failed     = $failCnt
        Total      = $checks.Count
        Checks     = $checks
    }
}

function Get-WPBenchmarksHistory {
    $path = Get-WPBenchFilePath
    $runs = @()
    if (Test-Path -LiteralPath $path -ErrorAction SilentlyContinue) {
        try {
            $raw = [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8)
            if ($raw -and $raw.Trim()) {
                $parsed = $raw | ConvertFrom-Json
                if ($null -ne $parsed) { $runs = @($parsed) }
            }
        } catch { }
    }
    $delta = $null
    if ($runs.Count -ge 2) {
        # Prefer comparing pinned Before vs latest After within the same Live/DryRun mode!
        $liveRuns = @($runs | Where-Object { -not $_.DryRun })
        $pool = if ($liveRuns.Count -ge 2) { $liveRuns } else { $runs }
        $first = @($pool | Where-Object { $_.Tag -eq 'Before' } | Select-Object -First 1)
        if ($first.Count -eq 0) { $first = @($pool[0]) }
        $last  = @($pool | Where-Object { $_.Tag -eq 'After' } | Select-Object -Last 1)
        if ($last.Count -eq 0) { $last = @($pool[$pool.Count - 1]) }
        $f = $first[0]; $l = $last[0]
        if ($f.Id -ne $l.Id) {
            $delta = [PSCustomObject]@{
                BeforeTag        = "$($f.Tag) ($($f.Timestamp))"
                AfterTag         = "$($l.Tag) ($($l.Timestamp))"
                RamSavedMB       = [math]::Round(($f.RAMUsedGB - $l.RAMUsedGB) * 1024, 0)
                RunningSvcsDiff  = ($l.RunningServices - $f.RunningServices)
                ProcsDiff        = ($l.ProcessCount - $f.ProcessCount)
                CpuScoreDiff     = ($l.CpuScore - $f.CpuScore)
                DiskWriteDiffMBs = [math]::Round(($l.DiskWriteMBps - $f.DiskWriteMBps), 1)
                DiskReadDiffMBs  = [math]::Round(($l.DiskReadMBps - $f.DiskReadMBps), 1)
                BootSecDiff      = [math]::Round(($l.LastBootSec - $f.LastBootSec), 1)
                HealthScoreDiff  = ($l.HealthScore - $f.HealthScore)
            }
        }
    }
    return [PSCustomObject]@{ Runs = $runs; Delta = $delta }
}

function Invoke-WPSystemBenchmark {
    param(
        [ValidateSet('Before','After')][string]$Tag = 'After',
        [switch]$DryRun
    )
    $tel = Get-WPLiveTelemetry
    $bt  = Get-WPBootTimeline
    $lastBoot = if ($bt.Boots.Count -gt 0) { [double]$bt.Boots[0].TotalSec } else { 0 }

    $runningSvcs = 0; $autoSvcs = 0
    try {
        $allSvcs = @(Get-Service -ErrorAction SilentlyContinue)
        $runningSvcs = @($allSvcs | Where-Object { $_.Status -eq 'Running' }).Count
        $autoSvcs = @($allSvcs | Where-Object { $_.PSObject.Properties['StartType'] -and $_.StartType -eq 'Automatic' }).Count
    } catch { }

    $swCpu = [System.Diagnostics.Stopwatch]::StartNew()
    $acc = [int64]0
    for ($i = 2; $i -lt 90000; $i++) {
        if (($i % 3) -ne 0 -and ($i % 5) -ne 0) { $acc += ($i * 7) % 97 }
    }
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $buf = New-Object byte[] 65536
    for ($r = 0; $r -lt 25; $r++) { $null = $sha.ComputeHash($buf) }
    $sha.Dispose()
    $swCpu.Stop()
    $cpuScore = [math]::Round(100000.0 / [math]::Max(10, $swCpu.Elapsed.TotalMilliseconds), 0)

    $dsk = Invoke-WPDiskQuickBench -DryRun:$DryRun

    $run = [PSCustomObject]@{
        Id              = ([guid]::NewGuid().ToString().Substring(0, 8))
        Tag             = $Tag
        Timestamp       = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
        DryRun          = [bool]$DryRun
        HealthScore     = $tel.HealthScore
        RAMUsedGB       = $tel.RAMUsedGB
        RAMAvailGB      = $tel.RAMAvailGB
        RAMUsedPct      = $tel.RAMUsedPct
        ProcessCount    = $tel.ProcessCount
        RunningServices = $runningSvcs
        AutoServices    = $autoSvcs
        LastBootSec     = $lastBoot
        CpuScore        = $cpuScore
        DiskWriteMBps   = if ($dsk.OK) { $dsk.WriteMBps } else { 0 }
        DiskReadMBps    = if ($dsk.OK) { $dsk.ReadMBps } else { 0 }
        PowerPlan       = $tel.ActivePowerPlan
    }

    $hist = Get-WPBenchmarksHistory
    $list = New-Object System.Collections.ArrayList
    foreach ($x in @($hist.Runs)) { [void]$list.Add($x) }
    [void]$list.Add($run)
    # Pin index 0 (first Before baseline) permanently while rotating index 1..N!
    while ($list.Count -gt 20) {
        if ($list.Count -gt 2 -and $list[0].Tag -eq 'Before') { $list.RemoveAt(1) } else { $list.RemoveAt(0) }
    }
    $json = ConvertTo-Json -InputObject @($list.ToArray()) -Depth 5
    if (-not $json.TrimStart().StartsWith('[')) { $json = "[$json]" }
    Write-WPUtf8 -Path (Get-WPBenchFilePath) -Content $json

    $updated = Get-WPBenchmarksHistory
    return [PSCustomObject]@{
        OK      = $true
        Run     = $run
        History = $updated
        Message = "Benchmark [$Tag] saved: CPU=$cpuScore, Disk W=$($run.DiskWriteMBps)/R=$($run.DiskReadMBps) MB/s, RAM=$($run.RAMUsedGB)GB, Svcs=$runningSvcs."
    }
}

function Export-WPComparisonReport {
    param([switch]$NoDiskWrite)
    $hw   = Get-WPStaticHardwareProfile
    $tel  = Get-WPLiveTelemetry
    $hist = Get-WPBenchmarksHistory
    $sec  = Get-WPSecurityAudit
    $jrn  = @(Get-WPJournal | Select-Object -First 35)
    $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
    $filePath = Join-Path $script:WPVaultRoot "WinPulse_Report_${stamp}.html"

    $deltaHtml = '<p>Capture at least one <b>Before</b> and one <b>After</b> benchmark to see full side-by-side deltas.</p>'
    if ($hist.Delta) {
        $d = $hist.Delta
        $deltaHtml = @"
<div class="grid">
  <div class="kpi"><small>RAM Saved</small><strong>$(ConvertTo-WPHtmlEnc $d.RamSavedMB) MB</strong></div>
  <div class="kpi"><small>Running Services Delta</small><strong>$(ConvertTo-WPHtmlEnc $d.RunningSvcsDiff)</strong></div>
  <div class="kpi"><small>Disk Write / Read Delta</small><strong>$(ConvertTo-WPHtmlEnc $d.DiskWriteDiffMBs) / $(ConvertTo-WPHtmlEnc $d.DiskReadDiffMBs) MB/s</strong></div>
  <div class="kpi"><small>Health Score Delta</small><strong>$(ConvertTo-WPHtmlEnc $d.HealthScoreDiff) pts</strong></div>
</div>
"@
    }

    $benchRows = ($hist.Runs | ForEach-Object {
        "<tr><td><b>$(ConvertTo-WPHtmlEnc $_.Tag)</b></td><td>$(ConvertTo-WPHtmlEnc $_.Timestamp)</td><td>$(ConvertTo-WPHtmlEnc $_.HealthScore)/100</td><td>$(ConvertTo-WPHtmlEnc $_.RAMUsedGB) GB ($(ConvertTo-WPHtmlEnc $_.RAMUsedPct)%)</td><td>$(ConvertTo-WPHtmlEnc $_.RunningServices)</td><td>$(ConvertTo-WPHtmlEnc $_.LastBootSec)s</td><td>$(ConvertTo-WPHtmlEnc $_.CpuScore)</td><td>$(ConvertTo-WPHtmlEnc $_.DiskWriteMBps) / $(ConvertTo-WPHtmlEnc $_.DiskReadMBps) MB/s</td></tr>"
    }) -join "`n"

    $secRows = ($sec.Checks | ForEach-Object {
        "<tr><td>$(ConvertTo-WPHtmlEnc $_.TitleEn)</td><td><b>$(ConvertTo-WPHtmlEnc $_.Status)</b></td><td>$(ConvertTo-WPHtmlEnc $_.Detail)</td></tr>"
    }) -join "`n"

    $jrnRows = ($jrn | ForEach-Object {
        "<tr><td>$(ConvertTo-WPHtmlEnc $_.Timestamp)</td><td>$(ConvertTo-WPHtmlEnc $_.Kind)</td><td>$(ConvertTo-WPHtmlEnc $_.Target)</td><td>$(ConvertTo-WPHtmlEnc $_.Action)</td><td>$(ConvertTo-WPHtmlEnc $_.Status)</td></tr>"
    }) -join "`n"

    $compEnc = ConvertTo-WPHtmlEnc $hw.ComputerName
    $metaEnc = "$(ConvertTo-WPHtmlEnc $hw.ComputerName) · $(ConvertTo-WPHtmlEnc $hw.OSCaption) ($(ConvertTo-WPHtmlEnc $hw.OSVersion)) · $(ConvertTo-WPHtmlEnc $hw.CPU.Name) · $(ConvertTo-WPHtmlEnc $hw.RAM.InstalledGB) GB RAM · Generated $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
    $planEnc = ConvertTo-WPHtmlEnc $tel.ActivePowerPlan

    $html = @"
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<title>WinPulse Studio v7.0 — System Performance &amp; Security Report ($compEnc)</title>
<style>
  body { font-family: 'Segoe UI', Tahoma, sans-serif; margin: 28px; color: #0f172a; background: #fff; }
  h1 { margin: 0 0 4px; color: #0e7490; }
  .meta { color: #475569; font-size: 13px; margin-bottom: 18px; }
  .grid { display: grid; grid-template-columns: repeat(4, 1fr); gap: 12px; margin: 14px 0 22px; }
  .kpi { border: 1px solid #cbd5e1; border-radius: 10px; padding: 12px; background: #f8fafc; }
  .kpi small { display: block; color: #64748b; font-size: 12px; }
  .kpi strong { font-size: 20px; color: #0f172a; }
  h2 { border-bottom: 2px solid #e2e8f0; padding-bottom: 5px; margin-top: 22px; font-size: 17px; }
  table { width: 100%; border-collapse: collapse; font-size: 13px; margin-top: 8px; }
  th, td { border: 1px solid #e2e8f0; padding: 7px 9px; text-align: left; }
  th { background: #f1f5f9; }
  .tip { color: #475569; font-size: 12px; }
  @media print { .tip { display: none; } body { margin: 10px; } }
</style>
</head>
<body>
  <div style="display:flex;justify-content:space-between;align-items:center">
    <div>
      <h1>WinPulse Studio v7.0 Sovereign Edition — Proof &amp; Audit Report</h1>
      <div class="meta">$metaEnc</div>
    </div>
    <div class="tip">Press Ctrl+P to Print / Save as PDF</div>
  </div>

  <h2>1. Before vs After Performance Delta</h2>
  $deltaHtml
  <table>
    <thead><tr><th>Stage</th><th>Time</th><th>Score</th><th>RAM Used</th><th>Running Svcs</th><th>Last Boot</th><th>CPU Score</th><th>Disk W / R</th></tr></thead>
    <tbody>$benchRows</tbody>
  </table>

  <h2>2. Live Snapshot Now</h2>
  <p>Health Score: <b>$(ConvertTo-WPHtmlEnc $tel.HealthScore)/100</b> · RAM Used: <b>$(ConvertTo-WPHtmlEnc $tel.RAMUsedGB) / $(ConvertTo-WPHtmlEnc $tel.RAMUsableGB) GB</b> · Active Power Plan: <b>$planEnc</b></p>

  <h2>3. Security Audit ($(ConvertTo-WPHtmlEnc $sec.Score)/100 — $(ConvertTo-WPHtmlEnc $sec.Passed)/$(ConvertTo-WPHtmlEnc $sec.Total) Passed)</h2>
  <table>
    <thead><tr><th>Control</th><th>Status</th><th>Detail</th></tr></thead>
    <tbody>$secRows</tbody>
  </table>

  <h2>4. Recent Optimization Actions (Last 35)</h2>
  <table>
    <thead><tr><th>Time</th><th>Kind</th><th>Target</th><th>Action</th><th>Status</th></tr></thead>
    <tbody>$jrnRows</tbody>
  </table>
</body>
</html>
"@
    if (-not $NoDiskWrite) {
        Write-WPUtf8 -Path $filePath -Content $html
    }
    return [PSCustomObject]@{ OK = $true; Path = $(if($NoDiskWrite){''}else{$filePath}); Html = $html; Message = $(if($NoDiskWrite){'Generated HTML report'}else{"Saved printable HTML/PDF report: $filePath"}) }
}
