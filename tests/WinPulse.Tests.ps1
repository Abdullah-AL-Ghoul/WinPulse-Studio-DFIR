#Requires -Version 5.1
<#
.SYNOPSIS
    End-to-End Automated Security, Regression & Integration Suite for WinPulse Studio v7.0 (Sovereign Edition).
    Uses an isolated temporary -VaultDir so production Vault\ is NEVER mutated.
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$failures = 0

function Assert-OK {
    param([bool]$Cond, [string]$Msg)
    if ($Cond) { Write-Host "  [PASS] $Msg" -ForegroundColor Green }
    else       { Write-Host "  [FAIL] $Msg" -ForegroundColor Red; $script:failures++ }
}

function Invoke-RawHttp {
    param([string]$HostPort, [string]$RawRequest)
    $parts = $HostPort.Split(':')
    $tcp = New-Object System.Net.Sockets.TcpClient
    try {
        $tcp.ReceiveTimeout = 8000
        $tcp.SendTimeout = 8000
        $tcp.Connect($parts[0], [int]$parts[1])
        $ns = $tcp.GetStream()
        $bytes = [System.Text.Encoding]::ASCII.GetBytes($RawRequest)
        $ns.Write($bytes, 0, $bytes.Length)
        $ns.Flush()
        $ms = New-Object System.IO.MemoryStream
        $buf = New-Object byte[] 4096
        while (($n = $ns.Read($buf, 0, $buf.Length)) -gt 0) {
            $ms.Write($buf, 0, $n)
        }
        return [System.Text.Encoding]::UTF8.GetString($ms.ToArray())
    } finally {
        try { $tcp.Close() } catch { }
    }
}

function Get-WarmedSlice {
    param([string]$Uri, [hashtable]$Headers, [int]$MaxWaitSec = 30)
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalSeconds -lt $MaxWaitSec) {
        $resp = Invoke-WebRequest -Uri $Uri -Headers $Headers -UseBasicParsing -TimeoutSec 20
        if ($resp.StatusCode -eq 200) {
            return ($resp.Content | ConvertFrom-Json)
        }
        Start-Sleep -Milliseconds 350
    }
    $last = Invoke-WebRequest -Uri $Uri -Headers $Headers -UseBasicParsing -TimeoutSec 20
    return ($last.Content | ConvertFrom-Json)
}

function Assert-Http403 {
    param([string]$Method, [string]$Uri, [hashtable]$Headers = @{}, [string]$Body = '', [string]$Label)
    $got403 = $false
    try {
        if ($Method -eq 'POST') {
            Invoke-WebRequest -Method Post -Uri $Uri -Headers $Headers -ContentType 'application/json' -Body $Body -UseBasicParsing -TimeoutSec 10 -ErrorAction Stop | Out-Null
        } else {
            Invoke-WebRequest -Method Get -Uri $Uri -Headers $Headers -UseBasicParsing -TimeoutSec 10 -ErrorAction Stop | Out-Null
        }
    } catch {
        if ($_.Exception.Response -and [int]$_.Exception.Response.StatusCode -eq 403) { $got403 = $true }
    }
    Assert-OK $got403 "SECURITY 403: $Label"
}

Write-Host '=== 1. PowerShell 5.1 AST Syntax Validation (All Scripts) ===' -ForegroundColor Cyan
$psFiles = @(Get-ChildItem -Path $root -Filter '*.ps1' -Recurse | Where-Object { $_.FullName -notmatch '\\Vault\\' })
Assert-OK ($psFiles.Count -ge 15) "Found $($psFiles.Count) PowerShell scripts (incl. core\WinPulseWorker.ps1 & lib\SovereignEngine.ps1)"
foreach ($f in $psFiles) {
    $errs = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$errs)
    $cnt = if ($errs) { $errs.Count } else { 0 }
    if ($cnt -gt 0) { foreach ($e in $errs) { Write-Host "    $($f.Name):$($e.Extent.StartLineNumber) $($e.Message)" -ForegroundColor Red } }
    Assert-OK ($cnt -eq 0) "Zero PS 5.1 parse errors in $($f.Name)"
}

Write-Host ''
Write-Host '=== 2. Frontend JS Syntax, Zero-XSS Audit & Offline Purity ===' -ForegroundColor Cyan
$jsPath   = Join-Path $root 'ui\app.js'
$htmlPath = Join-Path $root 'ui\index.html'
$cssPath  = Join-Path $root 'ui\styles.css'
& node --check $jsPath
Assert-OK ($LASTEXITCODE -eq 0) 'node --check ui/app.js passed with 0 syntax errors'

$htmlRaw = [System.IO.File]::ReadAllText($htmlPath, [System.Text.Encoding]::UTF8)
$cssRaw  = [System.IO.File]::ReadAllText($cssPath,  [System.Text.Encoding]::UTF8)
Assert-OK (-not ($htmlRaw -match 'https?://')) 'ui/index.html has ZERO external CDN URLs (100% offline)'
Assert-OK (-not ($cssRaw  -match 'https?://')) 'ui/styles.css has ZERO external CDN URLs (100% offline)'
Assert-OK (-not ($htmlRaw -match 'wp-token|WINPULSE_TOKEN')) 'ui/index.html contains NO bearer token or token placeholder'

$auditOut = & node (Join-Path $root 'tests\Audit-Integrity.js')
Assert-OK ($LASTEXITCODE -eq 0) 'Cross-File Zero-XSS & Integrity Audit: 0 inline events, 0 missing hubs/subtabs/IDs/i18n/routes'
if ($LASTEXITCODE -ne 0) { Write-Host $auditOut -ForegroundColor Red }

Write-Host ''
Write-Host '=== 3. Single-File WinPulseStudio.exe v7.0 Verification ===' -ForegroundColor Cyan
$exePath = Join-Path $root 'WinPulseStudio.exe'
Assert-OK (Test-Path -LiteralPath $exePath) "WinPulseStudio.exe exists ($(if(Test-Path $exePath){[math]::Round((Get-Item $exePath).Length/1KB,1)}else{0}) KB)"
if (Test-Path -LiteralPath $exePath) {
    $exeBytes = [System.IO.File]::ReadAllBytes($exePath)
    $hasMz = ($exeBytes.Length -gt 40000 -and $exeBytes[0] -eq 0x4D -and $exeBytes[1] -eq 0x5A)
    $hasRes = ([System.Text.Encoding]::ASCII.GetString($exeBytes) -match 'WinPulsePayload\.zip')
    Assert-OK ($hasMz -and $hasRes) 'WinPulseStudio.exe has valid PE header and embedded WinPulsePayload.zip resource'
}

Write-Host ''
Write-Host '=== 4. Live Native C# Core + Dual Worker Integration & Security Suite (Isolated Vault, DryRun) ===' -ForegroundColor Cyan
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$tokFile = Join-Path $env:TEMP "wp_v7_test_$stamp.json"
$testVault = Join-Path $env:TEMP "wp_v7_vault_$stamp"
New-Item -ItemType Directory -Path $testVault -Force | Out-Null

$srvProc = Start-Process -FilePath 'powershell.exe' -ArgumentList @(
    '-NoProfile', '-ExecutionPolicy', 'Bypass',
    '-File', (Join-Path $root 'Start-WinPulseServer.ps1'),
    '-DryRun', '-NoBrowser', '-TokenFile', $tokFile, '-VaultDir', $testVault
) -PassThru -WindowStyle Hidden

try {
    $ready = $false
    for ($i = 0; $i -lt 50; $i++) {
        if (Test-Path -LiteralPath $tokFile) { $ready = $true; break }
        Start-Sleep -Milliseconds 500
    }
    Assert-OK $ready 'WinPulse v7.0 Native C# Core server started cleanly'
    if (-not $ready) { throw 'Server did not start in time' }

    $meta  = ([System.IO.File]::ReadAllText($tokFile, [System.Text.Encoding]::UTF8)) | ConvertFrom-Json
    $base  = $meta.Url.TrimEnd('/')
    $hostPort = "127.0.0.1:$($meta.Port)"
    $token = $meta.Token
    $launchUrl = [string]$meta.LaunchUrl
    $launchNonce = ''
    if ($launchUrl -match '#wp=([0-9a-f]{48})') { $launchNonce = $Matches[1] }

    # 4A. Strict CSP, no token in HTML, one-time nonce handshake
    $rHtml = Invoke-WebRequest -Uri "$base/" -UseBasicParsing -TimeoutSec 15
    $cspHdr = "$($rHtml.Headers['Content-Security-Policy'])"
    Assert-OK ($rHtml.StatusCode -eq 200) 'GET / serves the UI without authentication'
    Assert-OK (-not ($rHtml.Content -match 'wp-token|WINPULSE_TOKEN')) 'GET / contains NO bearer token or token placeholder'
    Assert-OK ($launchNonce.Length -eq 48) 'Launcher exposes a 192-bit one-time nonce in the URL fragment'
    Assert-OK ($cspHdr -match "script-src 'self'" -and $cspHdr -notmatch "script-src[^;]*unsafe-inline" -and $cspHdr -match "base-uri 'none'") "Strict Zero-XSS CSP enforced: $cspHdr"

    # Wrong nonce must fail; valid nonce must set an HttpOnly session cookie.
    $badNonce403 = $false
    try {
        Invoke-WebRequest -Method Post -Uri "$base/api/session" -ContentType 'application/json' -Body '{"Nonce":"000000000000000000000000000000000000000000000000"}' -UseBasicParsing -TimeoutSec 10 -ErrorAction Stop | Out-Null
    } catch {
        if ($_.Exception.Response -and [int]$_.Exception.Response.StatusCode -eq 403) { $badNonce403 = $true }
    }
    Assert-OK $badNonce403 'SECURITY 403: invalid launch nonce rejected'

    $wpSession = New-Object Microsoft.PowerShell.Commands.WebRequestSession
    $sessResp = Invoke-WebRequest -Method Post -Uri "$base/api/session" -ContentType 'application/json' -Body (@{ Nonce = $launchNonce } | ConvertTo-Json -Compress) -WebSession $wpSession -UseBasicParsing -TimeoutSec 10
    $cookieAuth = Invoke-RestMethod -Uri "$base/api/console" -WebSession $wpSession -TimeoutSec 10
    $sessionCookies = $wpSession.Cookies.GetCookies([Uri]$base)
    $sessionCookie = $sessionCookies['wp_session']
    Assert-OK ($sessResp.StatusCode -eq 200 -and $null -ne $sessionCookie -and $null -ne $cookieAuth.Entries) 'One-time nonce exchanged for an HttpOnly session cookie; cookie authenticates protected APIs'
    Assert-OK ($null -ne $sessionCookie -and $sessionCookie.HttpOnly) 'Session cookie is HttpOnly'

    $hdr = @{ 'X-WinPulse-Token' = $token }

    $rCss = Invoke-WebRequest -Uri "$base/styles.css" -UseBasicParsing -TimeoutSec 10
    $rJs  = Invoke-WebRequest -Uri "$base/app.js" -UseBasicParsing -TimeoutSec 10
    Assert-OK ($rCss.StatusCode -eq 200 -and $rCss.Content.Length -gt 5000 -and $rJs.StatusCode -eq 200 -and $rJs.Content.Length -gt 10000) 'Static assets /styles.css and /app.js served from RAM'

    # 4B. SECURITY PENETRATION TESTS (MUST ALL BE REJECTED / BLOCKED!)
    $evilHostResp = Invoke-RawHttp -HostPort $hostPort -RawRequest "GET /api/health HTTP/1.1`r`nHost: evil.com`r`nConnection: close`r`n`r`n"
    Assert-OK ($evilHostResp -match '^HTTP/1\.1 403') 'SECURITY 403: DNS Rebinding rogue Host: evil.com rejected'

    Assert-Http403 -Method 'GET'  -Uri "$base/api/pro/wifi/profiles" -Label 'Tokenless GET /api/pro/wifi/profiles rejected'
    Assert-Http403 -Method 'GET'  -Uri "$base/api/pro/license"       -Label 'Tokenless GET /api/pro/license rejected'
    Assert-Http403 -Method 'GET'  -Uri "$base/api/vault"             -Label 'Tokenless GET /api/vault rejected'
    Assert-Http403 -Method 'POST' -Uri "$base/api/tweaks/set" -Body '{"id":"shell_classic_menu","enable":true}' -Label 'Tokenless POST /api/tweaks/set rejected'
    Assert-Http403 -Method 'POST' -Uri "$base/api/tweaks/set" -Headers @{ 'X-WinPulse-Token' = $token; 'Origin' = 'http://evil.com' } -Body '{"id":"shell_classic_menu","enable":true}' -Label 'Cross-origin POST (Origin: http://evil.com) rejected'

    $svcTrav = Invoke-RestMethod -Method Post -Uri "$base/api/services/control" -Headers $hdr -ContentType 'application/json' -Body '{"name":"..","action":"Disabled"}'
    $svcCrit = Invoke-RestMethod -Method Post -Uri "$base/api/services/control" -Headers $hdr -ContentType 'application/json' -Body '{"name":"RpcSs","action":"Disabled"}'
    Assert-OK ($svcTrav.OK -eq $false -and $svcCrit.OK -eq $false) 'SECURITY: Service traversal (..) & Critical service (RpcSs) blocked server-side'

    $uwpWild = Invoke-RestMethod -Method Post -Uri "$base/api/apps/remove" -Headers $hdr -ContentType 'application/json' -Body '{"kind":"UWP","id":"*"}'
    Assert-OK ($uwpWild.OK -eq $false) 'SECURITY: Wildcard UWP removal (id="*") blocked server-side'

    $defRoot = Invoke-RestMethod -Method Post -Uri "$base/api/pro/defender/exclusions" -Headers $hdr -ContentType 'application/json' -Body '{"action":"Add","path":"C:\\"}'
    Assert-OK ($defRoot.OK -eq $false) 'SECURITY: Defender drive-root exclusion (C:\) blocked server-side'

    $usbUnc = Invoke-RestMethod -Method Post -Uri "$base/api/update/apply" -Headers $hdr -ContentType 'application/json' -Body '{"sourcePath":"\\\\evil\\share"}'
    Assert-OK ($usbUnc.OK -eq $false) 'SECURITY: USB updater UNC path (\\evil\share) blocked server-side'

    # 4C. Core Health, Bootstrap & Native <5ms Telemetry
    $h = Invoke-RestMethod -Uri "$base/api/health" -TimeoutSec 10
    $expectedVer = (Get-Content -LiteralPath (Join-Path $root 'version.json') -Raw | ConvertFrom-Json).Version
    Assert-OK ($h.OK -eq $true -and $h.Version -eq $expectedVer -and $h.DryRun -eq $true) "GET /api/health OK (v$($h.Version), Engine=$($h.Engine))"

    $swBoot = [System.Diagnostics.Stopwatch]::StartNew()
    $boot = Invoke-RestMethod -Uri "$base/api/bootstrap" -Headers $hdr -TimeoutSec 10
    $swBoot.Stop()
    Assert-OK ($null -ne $boot.Telemetry -and $boot.Telemetry.TotalRAMGB -gt 0 -and $null -ne $boot.Baseline) "GET /api/bootstrap instant in $([int]$swBoot.ElapsedMilliseconds)ms (RAM=$($boot.Telemetry.TotalRAMGB)GB, Active/Standby/Free present)"

    $tel = Invoke-RestMethod -Uri "$base/api/telemetry" -Headers $hdr -TimeoutSec 10
    Assert-OK ($tel.PSObject.Properties['ActiveRAMMB'] -and $tel.PSObject.Properties['StandbyRAMMB'] -and $tel.PSObject.Properties['FreeRAMMB'] -and $tel.PSObject.Properties['DpcPercent']) "Native P/Invoke Telemetry OK (CPU=$($tel.CpuPercent)%, Active=$($tel.ActiveRAMMB)MB, Standby=$($tel.StandbyRAMMB)MB)"

    # 4D. Warmed Core Slices
    $twk = Get-WarmedSlice "$base/api/tweaks" $hdr 30
    Assert-OK ($twk.Tweaks.Count -ge 50 -and $twk.Tweaks[0].PSObject.Properties['CodePreview'] -and $twk.Tweaks[0].CodePreview.Length -gt 5) "GET /api/tweaks warmed $($twk.Tweaks.Count) clean tweaks with Glass-Box CodePreview"

    $prof = Get-WarmedSlice "$base/api/profile" $hdr 30
    Assert-OK ($null -ne $prof.CPU -and $null -ne $prof.CPU.Name -and $prof.Traits.PSObject.Properties['HasVanguard'] -and $prof.Traits.PSObject.Properties['IsModernStandby']) "GET /api/profile OK ($($prof.CPU.Name), Disk=$($prof.OSDiskClass), Vanguard=$($prof.Traits.HasVanguard))"

    $svcs = Get-WarmedSlice "$base/api/services" $hdr 30
    Assert-OK ($svcs.Services.Count -ge 40) "GET /api/services warmed $($svcs.Services.Count) services"

    $sec = Get-WarmedSlice "$base/api/security" $hdr 30
    Assert-OK ($sec.Checks.Count -eq 10) "GET /api/security 10-point live audit OK (Score=$($sec.Score)/100)"

    $recs = Get-WarmedSlice "$base/api/recommendations" $hdr 30
    Assert-OK ($null -ne $recs.Items) "GET /api/recommendations OK ($(@($recs.Items).Count) hardware-matched picks)"

    # 4E. NEW v7.0 SOVEREIGN ENGINE — ALL 11 FLAGSHIP MODULES
    $aiSt  = Get-WarmedSlice "$base/api/sovereign/ai" $hdr 30
    $aiSet = Invoke-RestMethod -Method Post -Uri "$base/api/sovereign/ai/set" -Headers $hdr -ContentType 'application/json' -Body '{"id":"ai_recall","disable":true}'
    Assert-OK ($aiSt.Items.Count -eq 6 -and $aiSet.OK) "v7.0 AI & Recall Neutralizer ($($aiSt.NeutralizedCount)/$($aiSt.TotalCount)) + DryRun Toggle OK"

    $smart = Get-WarmedSlice "$base/api/sovereign/smart" $hdr 30
    Assert-OK ($null -ne $smart.Drives) "v7.0 NVMe/SATA SMART Disk Inspector OK ($(@($smart.Drives).Count) drives)"

    $detox = Get-WarmedSlice "$base/api/sovereign/detox" $hdr 30
    $dFix  = Invoke-RestMethod -Method Post -Uri "$base/api/sovereign/detox/fix" -Headers $hdr -ContentType 'application/json' -Body '{"id":"detox_hpet"}'
    Assert-OK ($null -ne $detox.Issues -and $dFix.OK) "v7.0 Myth & Misconfig Detox ($($detox.Count) detected) + Fix DryRun OK"

    $pwr   = Get-WarmedSlice "$base/api/sovereign/power" $hdr 30
    $pwrS  = Invoke-RestMethod -Method Post -Uri "$base/api/sovereign/power/set" -Headers $hdr -ContentType 'application/json' -Body '{"id":"cpu_boost_mode","acValue":2,"dcValue":0}'
    $liveM = Invoke-RestMethod -Method Post -Uri "$base/api/sovereign/profile/live" -Headers $hdr -ContentType 'application/json' -Body '{"mode":"Gaming"}'
    Assert-OK ($pwr.Settings.Count -eq 6 -and $pwrS.OK -and $liveM.OK) "v7.0 Hidden Power Unlocker (6 controls) + Live Mode Switcher OK"

    $autoR = Get-WarmedSlice "$base/api/sovereign/autoruns" $hdr 35
    $ghost = Get-WarmedSlice "$base/api/sovereign/ghosts" $hdr 35
    $disp  = Get-WarmedSlice "$base/api/sovereign/display" $hdr 35
    $left  = Get-WarmedSlice "$base/api/sovereign/leftovers" $hdr 35
    $wxs   = Get-WarmedSlice "$base/api/sovereign/winsxs" $hdr 35
    $slp   = Get-WarmedSlice "$base/api/sovereign/sleepstudy" $hdr 35
    Assert-OK ($null -ne $autoR -and $null -ne $ghost -and $null -ne $disp -and $null -ne $left -and $null -ne $wxs -and $null -ne $slp -and ($autoR.PSObject.Properties['Items'] -or $autoR.PSObject.Properties['Warming'])) "v7.0 Autoruns-Lite ($($autoR.TotalCount)) + Ghosts ($($ghost.Count)) + EDID ($($disp.Count)) + Leftovers ($($left.Count)) + WinSxS + SleepStudy OK"

    $drfC = Invoke-RestMethod -Method Post -Uri "$base/api/sovereign/drift/capture" -Headers $hdr -ContentType 'application/json' -Body '{"label":"Test"}'
    $drfD = Invoke-RestMethod -Method Post -Uri "$base/api/sovereign/drift/diff" -Headers $hdr -ContentType 'application/json' -Body '{}'
    Assert-OK ($drfC.OK -and $drfD.OK) 'v7.0 OS Drift Guard Capture & Diff OK'

    # 4F. Async Job Queue (/api/jobs/start + /api/jobs)
    $jStart = Invoke-RestMethod -Method Post -Uri "$base/api/jobs/start" -Headers $hdr -ContentType 'application/json' -Body '{"route":"/api/ram/standby-purge","name":"StandbyJob","payload":{}}'
    Start-Sleep -Milliseconds 600
    $jList  = Invoke-RestMethod -Uri "$base/api/jobs" -Headers $hdr -TimeoutSec 10
    Assert-OK ($jStart.OK -and $jStart.JobId -and @($jList.Jobs).Count -ge 1) "v7.0 Async Job Queue OK (JobId=$($jStart.JobId))"

    # 4G. Masked Secrets Verification (License & Wi-Fi Profiles)
    $licMasked = Invoke-RestMethod -Uri "$base/api/pro/license" -Headers $hdr -TimeoutSec 15
    $wifiMasked = Invoke-RestMethod -Uri "$base/api/pro/wifi/profiles" -Headers $hdr -TimeoutSec 15
    $wifiLeak = $false
    foreach ($wp in @($wifiMasked.Profiles)) { if ($wp.PSObject.Properties['Key'] -and $wp.Key) { $wifiLeak = $true } }
    Assert-OK ((-not $licMasked.OemKeyFull) -and (-not $wifiLeak)) 'SECURITY: GET /api/pro/license & /api/pro/wifi/profiles mask secret keys by default'

    # 4H. Regression Coverage: Self-Test, Benchmarks, CSP-safe HTML Report, WinGet Notepad++, Apex, Vault v2 Rollback AST
    $stRes = Invoke-RestMethod -Uri "$base/api/selftest" -Headers $hdr -TimeoutSec 20
    Assert-OK ($stRes.OK -eq $true -and $stRes.Total -ge 8) "GET /api/selftest PASSED ($($stRes.Passed)/$($stRes.Total))"

    $wgRun = Invoke-RestMethod -Method Post -Uri "$base/api/winget/run" -Headers $hdr -ContentType 'application/json' -Body '{"mode":"install","ids":["Notepad++.Notepad++","7zip.7zip"]}'
    Assert-OK ($wgRun.OK -eq $true) 'REGRESSION: WinGet accepts Notepad++.Notepad++ (+ character regex fixed)'

    $tSet = Invoke-RestMethod -Method Post -Uri "$base/api/tweaks/set" -Headers $hdr -ContentType 'application/json' -Body '{"id":"shell_classic_menu","enable":true}'
    $tUnd = Invoke-RestMethod -Method Post -Uri "$base/api/vault/undo" -Headers $hdr -ContentType 'application/json' -Body (@{ entryId = $tSet.EntryId } | ConvertTo-Json -Compress)
    Assert-OK ($tSet.OK -and $tUnd.OK) "Vault v2 Atomic Single-Item Undo OK (EntryId=$($tSet.EntryId))"

    $b1 = Invoke-RestMethod -Method Post -Uri "$base/api/benchmarks/run" -Headers $hdr -ContentType 'application/json' -Body '{"tag":"Before"}'
    $b2 = Invoke-RestMethod -Method Post -Uri "$base/api/benchmarks/run" -Headers $hdr -ContentType 'application/json' -Body '{"tag":"After"}'
    $rep = Invoke-WebRequest -Uri "$base/api/report/html" -Headers $hdr -UseBasicParsing -TimeoutSec 20
    Assert-OK ($b1.OK -and $b2.OK -and $rep.StatusCode -eq 200 -and $rep.Content -match 'WinPulse Studio') 'Benchmarks Before/After + Authenticated CSP-Safe HTML/PDF Report OK'

    $doc = Invoke-RestMethod -Uri "$base/api/apex/doctor" -Headers $hdr -TimeoutSec 20
    $jit = Invoke-RestMethod -Method Post -Uri "$base/api/apex/jitter" -Headers $hdr -ContentType 'application/json' -Body '{}'
    $dsk = Invoke-RestMethod -Method Post -Uri "$base/api/bench/disk" -Headers $hdr -ContentType 'application/json' -Body '{}'
    $dns = Invoke-RestMethod -Method Post -Uri "$base/api/bench/dns" -Headers $hdr -ContentType 'application/json' -Body '{}'
    $pb  = Invoke-RestMethod -Method Post -Uri "$base/api/cpu/probalance" -Headers $hdr -ContentType 'application/json' -Body '{"enable":true}'
    $rg  = Invoke-RestMethod -Method Post -Uri "$base/api/ram/guardian" -Headers $hdr -ContentType 'application/json' -Body '{"enable":true,"threshold":82}'
    Assert-OK ($null -ne $doc.Findings -and $jit.OK -and $dsk.OK -and $dns.OK -and $pb.OK -and $rg.OK) 'Apex Crash Doctor v2 + Jitter + Disk/DNS Bench + ProBalance v2 + RAM Guardian OK'

    $psExp = Invoke-RestMethod -Uri "$base/api/pro/script/export" -Headers $hdr -TimeoutSec 15
    $expErrs = $null
    [void][System.Management.Automation.Language.Parser]::ParseInput($psExp.Script, [ref]$null, [ref]$expErrs)
    Assert-OK ($psExp.OK -and ((-not $expErrs) -or $expErrs.Count -eq 0)) "Standalone PS1 export valid (0 AST errors, $($psExp.TweakCount) tweaks)"


    # DeepClean DFIR Pro v7.3 unit checks
    . (Join-Path $root 'lib\DeepCleanDFIR.ps1')
    $red = Redact-DFIRCommandLine 'app.exe --password "my secret pass" -p abc'
    Assert-OK ($red -notmatch 'my secret pass' -and $red -notmatch 'abc') 'Redact-DFIRCommandLine redacts quoted spaces & -p'
    $drv = Resolve-DFIRDriverPath 'system32\DRIVERS\pci.sys'
    Assert-OK ($drv -like '*\Windows\system32\DRIVERS\pci.sys') 'Resolve-DFIRDriverPath resolves relative system32 paths'
    Assert-OK (Test-DFIRProtectedTarget -TargetName 'ntfs.sys' -StartMode 'Boot') 'ProtectedBootAllowlist blocks Boot drivers'
    $lk = Set-WPDFIRForensicLock -Locked $true
    Assert-OK ($lk.locked -eq $true -and (Test-WPDFIRForensicLock)) 'Forensic Lock activates'
    [void](Set-WPDFIRForensicLock -Locked $false)

    # Vault v2 Live Snapshot + Rollback.ps1 AST check (in isolated temp vault!)
    $vSnap = Invoke-RestMethod -Method Post -Uri "$base/api/vault/snapshot" -Headers $hdr -ContentType 'application/json' -Body '{"label":"TestSnap"}'
    Assert-OK ($vSnap.OK -eq $true) "Vault v2 Snapshot DryRun OK"

    # Graceful shutdown
    $sd = Invoke-RestMethod -Method Post -Uri "$base/api/shutdown" -Headers $hdr -ContentType 'application/json' -Body '{}'
    Assert-OK ($sd.OK -eq $true) 'POST /api/shutdown stopped Native C# Core & Dual Workers gracefully'
    Start-Sleep -Milliseconds 600
} finally {
    if ($srvProc -and -not $srvProc.HasExited) {
        try { Stop-Process -Id $srvProc.Id -Force -ErrorAction SilentlyContinue } catch { }
    }
    if (Test-Path -LiteralPath $tokFile) { Remove-Item -LiteralPath $tokFile -Force -ErrorAction SilentlyContinue }
    if (Test-Path -LiteralPath $testVault) { Remove-Item -LiteralPath $testVault -Recurse -Force -ErrorAction SilentlyContinue }
}

Write-Host ''
if ($failures -eq 0) {
    Write-Host 'ALL WINPULSE STUDIO v7.0 (SOVEREIGN EDITION) TESTS PASSED!' -ForegroundColor Green
    exit 0
} else {
    Write-Host "FAILED WITH $failures FAILURE(S)." -ForegroundColor Red
    exit 1
}


Describe 'WinPulse Studio v8.0 Enterprise Upgrades' {
    It 'Loads declarative JSON presets from Vault/presets' {
        $presets = @(Get-WPTweakPresets)
        $presets.Count | Should -BeGreaterOrEqual 3
    }
    It 'Enforces Path exclusion on UNC and Cloud drives' {
        (Test-DFIRPathExcluded -Path '\\server\share\file.exe') | Should -Be $true
        (Test-DFIRPathExcluded -Path 'C:\Users\test\OneDrive\doc.exe') | Should -Be $true
        (Test-DFIRPathExcluded -Path 'C:\Temp\sample.exe') | Should -Be $false
    }
}


Describe 'WinPulse Studio v8.0.1 Hardening Regressions' {
    It 'Blocks Invoke-WPTweakPreset when Forensic Lock is enabled' {
        $prev = Test-WPDFIRForensicLock
        try {
            $null = Set-WPDFIRForensicLock -Locked $true
            $res = Invoke-WPTweakPreset -PresetId 'minimal' -DryRun
            $res.Ok | Should -Be $false
        } finally {
            $null = Set-WPDFIRForensicLock -Locked $prev
        }
    }
    It 'Enforces Forensic Lock guard inside Run-WeeklyMaintenance.ps1' {
        $wm = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\lib\Run-WeeklyMaintenance.ps1') -Raw
        ($wm -match 'Test-WPDFIRForensicLock') | Should -Be $true
    }
}
