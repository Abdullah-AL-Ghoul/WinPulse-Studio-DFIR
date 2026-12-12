#Requires -Version 5.1
<#
.SYNOPSIS
    WinPulse Studio v7.0 Persistent PowerShell Worker (JSON-Lines over stdin/stdout with @@WPJSON@@ framing).
    Dot-sources all lib\*.ps1 modules ONCE at startup and serves fast queries, mutations, and cached slices
    for the Native C# Core Engine (WinPulseCore.cs).
#>
param(
    [Parameter(Mandatory)][string]$Root,
    [string]$VaultDir = '',
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$script:WPStdIn  = New-Object System.IO.StreamReader([Console]::OpenStandardInput(), $utf8NoBom)
$script:WPStdOut = New-Object System.IO.StreamWriter([Console]::OpenStandardOutput(), $utf8NoBom)
$script:WPStdOut.AutoFlush = $true
$OutputEncoding = $utf8NoBom

$MAGIC = '@@WPJSON@@'

# Dot-source all engine libraries once
. (Join-Path $Root 'lib\SystemTelemetry.ps1')
. (Join-Path $Root 'lib\SafetyVault.ps1')
. (Join-Path $Root 'lib\ServiceDatabase.ps1')
. (Join-Path $Root 'lib\TweaksCatalog.ps1')
. (Join-Path $Root 'lib\AppsAndStartup.ps1')
. (Join-Path $Root 'lib\MonitorAndApps.ps1')
. (Join-Path $Root 'lib\ReliabilityAndBench.ps1')
. (Join-Path $Root 'lib\IntelligenceAndSecurity.ps1')
. (Join-Path $Root 'lib\AutomationEngine.ps1')
. (Join-Path $Root 'lib\ProTools.ps1')
. (Join-Path $Root 'lib\ApexEngine.ps1')
if (Test-Path -LiteralPath (Join-Path $Root 'lib\SovereignEngine.ps1')) {
    . (Join-Path $Root 'lib\SovereignEngine.ps1')
}
. (Join-Path $Root 'lib\DeepCleanDFIR.ps1')

Initialize-WPSafetyVault -BaseDir $Root -VaultDirOverride $VaultDir

function Get-WPBodyProp {
    param($Obj, [string]$Name, $Default = $null)
    if ($null -eq $Obj) { return $Default }
    try {
        if ($Obj -is [System.Collections.IDictionary]) {
            if ($Obj.Contains($Name)) { return $Obj[$Name] }
            return $Default
        }
        $p = $Obj.PSObject.Properties[$Name]
        if ($null -ne $p) { return $p.Value }
    } catch { }
    return $Default
}

function Write-WPReply {
    param(
        [int]$Id,
        [bool]$Ok = $true,
        [int]$Status = 200,
        [string]$Body = '{}',
        [string]$ContentType = 'application/json; charset=utf-8',
        [bool]$RebootRequired = $false,
        [string[]]$Dirty = @(),
        [string]$Msg = ''
    )
    $env = [PSCustomObject]@{
        id             = $Id
        ok             = $Ok
        status         = $Status
        body           = $Body
        contentType    = $ContentType
        rebootRequired = $RebootRequired
        dirty          = @($Dirty)
        msg            = $Msg
    }
    $line = $MAGIC + ($env | ConvertTo-Json -Depth 6 -Compress)
    $script:WPStdOut.WriteLine($line)
    $script:WPStdOut.Flush()
}

function ConvertTo-WPJsonSafe {
    param($Obj, [int]$Depth = 8)
    if ($null -eq $Obj) { return 'null' }
    return ($Obj | ConvertTo-Json -Depth $Depth -Compress)
}

function Invoke-WPSliceProducer {
    param([string]$Slice)
    switch ($Slice) {
        'profile'         { return (Get-WPStaticHardwareProfile -ForceRefresh) }
        'tweaks'          { return (Get-WPTweaksState) }
        'winget'          { return (Get-WPWinGetCatalog) }
        'services'        { return (Get-WPServicesAnalysis) }
        'recommendations' { return (Get-WPSmartRecommendations) }
        'security'        { return (Get-WPSecurityAudit) }
        'boot_analyzer'   { return (Get-WPBootAnalyzer) }
        'startup'         { return (Get-WPStartupAndTasks) }
        'apps'            { return (Get-WPAppsInventory) }
        'cleanup'         { return (Get-WPJunkAudit) }
        'monitor'         { return (Get-WPProcessesAndPorts) }
        'diagnostics'     { return (Get-WPDeepDiagnostics) }
        'battery'         { return (Get-WPBatteryHealth) }
        'msi'             { return (Get-WPMsiDevices) }
        'smart'           { return (Get-WPSmartDiskHealth) }
        'ai'              { return (Get-WPWin11AiStatus) }
        'detox'           { return (Get-WPMythDetoxAudit) }
        'power'           { return (Get-WPHiddenPowerSettings) }
        'autoruns'        { return (Get-WPAutorunsLite) }
        'ghosts'          { return (Get-WPGhostDevices) }
        'display'         { return (Get-WPDisplayInspector) }
        'leftovers'       { return (Get-WPLeftoverAppsRadar) }
        'winsxs'          { return (Get-WPWinSxSStatus) }
        'sleepstudy'      { return (Get-WPSleepStudyReport) }
        'drift'           { return (Get-WPDriftOverview) }
        default           { throw "Unknown slice: $Slice" }
    }
}

# Signal ready to C# host
$script:WPStdOut.WriteLine($MAGIC + '{"ready":true,"pid":' + $PID + '}')
$script:WPStdOut.Flush()

while ($true) {
    $line = $script:WPStdIn.ReadLine()
    if ($null -eq $line) { break }
    if ([string]::IsNullOrWhiteSpace($line)) { continue }

    $req = $null
    try { $req = $line | ConvertFrom-Json } catch { continue }

    $op = Get-WPBodyProp $req 'op' ''
    if ($op -eq 'exit') { break }

    $id     = [int](Get-WPBodyProp $req 'id' 0)
    $method = [string](Get-WPBodyProp $req 'method' 'GET')
    $route  = [string](Get-WPBodyProp $req 'route' '')
    $bJson  = [string](Get-WPBodyProp $req 'bodyJson' '')
    $ov     = [string](Get-WPBodyProp $req 'storageOverride' 'Auto')

    # Propagate StorageOverride dynamically into SystemTelemetry & downstream modules!
    $global:WPStorageOverride = $ov

    $body = $null
    if (-not [string]::IsNullOrWhiteSpace($bJson)) {
        try { $body = $bJson | ConvertFrom-Json } catch { $body = $null }
    }

    try {
        # 1. Background cache slice producer
        if ($route.StartsWith('/__slice/')) {
            $sliceName = $route.Substring(9)
            $data = Invoke-WPSliceProducer -Slice $sliceName
            Write-WPReply -Id $id -Ok $true -Status 200 -Body (ConvertTo-WPJsonSafe $data 8)
            continue
        }

        # 2. Internal automation tick
        if ($route -eq '/__internal/autotick') {
            $res = Invoke-WPAutomationTick -DryRun:$DryRun
            Write-WPReply -Id $id -Ok $true -Status 200 -Body (ConvertTo-WPJsonSafe $res 5)
            continue
        }

        $dirty  = @()
        $reboot = $false
        $status = 200
        $ctype  = 'application/json; charset=utf-8'
        $result = $null
        $rawStr = $null

        switch ("$method $route") {
            # === DIRECT GET ROUTES ===
            'GET /api/selftest' {
                $cm = Get-WPBodyProp $body 'cacheMeta' @{}
                $aw = [int](Get-WPBodyProp $body 'activeWorkers' 2)
                $result = Invoke-WPSelfTest -CacheMeta $cm -RunspaceActiveCount $aw
            }
            'GET /api/benchmarks'             { $result = Get-WPBenchmarksHistory }
            'GET /api/automation'             { $result = Get-WPAutomationState }
            'GET /api/update/check'           { $result = Get-WPUsbUpdateCheck }
            'GET /api/pro/hosts'              { $result = Get-WPHostsStatus }
            'GET /api/pro/space'              { $result = Get-WPDiskSpaceHunter }
            'GET /api/pro/shaders'            { $result = Get-WPShaderCacheAudit }
            'GET /api/pro/tunero'             { $result = Get-WPTuneroHardwareChecks }
            'GET /api/pro/defender/exclusions'{ $result = Get-WPDefenderExclusions }
            'GET /api/pro/wifi'               { $result = Get-WPWifiDiagnostics }
            'GET /api/pro/wifi/profiles'      { $result = Get-WPWifiProfiles -MaskKeys }
            'GET /api/pro/contextmenu'        { $result = Get-WPContextMenuItems }
            'GET /api/pro/browsers'           { $result = Get-WPBrowserAudit }
            'GET /api/pro/license'            { $result = Get-WPLicenseInfo -MaskKey }
            'GET /api/pro/script/export'      { $result = Export-WPStandaloneScript }
            'GET /api/apex/doctor'            { $result = Get-WPCrashDoctor }
            'GET /api/apex/firewall'          { $result = Get-WPFirewallBlocks }
            'GET /api/apex/duplicates'        { $result = Get-WPDuplicateFiles }
            'GET /api/apex/env-shortcuts'     { $result = Get-WPEnvAndShortcutAudit }
            'GET /api/apex/suspicious'        { $result = Get-WPSuspiciousProcesses }
            'GET /api/vault'                  { $result = Get-WPVaultOverview }
            'GET /api/config/export'          { $result = Export-WPUserConfig }
            'GET /api/report/html' {
                $rep = Export-WPComparisonReport -NoDiskWrite
                $rawStr = [string]$rep.Html
                $ctype  = 'text/html; charset=utf-8'
            }

            # === MUTATION POST ROUTES ===
            'POST /api/services/control' {
                $nm = [string](Get-WPBodyProp $body 'name' '')
                $ac = [string](Get-WPBodyProp $body 'action' '')
                if (-not $nm -or -not $ac) { $status = 400; $result = [PSCustomObject]@{ OK = $false; Message = 'Missing name or action.' } }
                else { $result = Set-WPServiceControl -Name $nm -Action $ac -DryRun:$DryRun; $dirty = @('services') }
            }
            'POST /api/services/smart-clean' {
                $mode = [string](Get-WPBodyProp $body 'mode' 'Safe')
                $result = Invoke-WPServiceSmartClean -Mode $mode -DryRun:$DryRun
                $dirty = @('services', 'recommendations')
            }
            'POST /api/tweaks/set' {
                $tid = [string](Get-WPBodyProp $body 'id' '')
                $en  = [bool](Get-WPBodyProp $body 'enable' $false)
                if (-not $tid) { $status = 400; $result = [PSCustomObject]@{ OK = $false; Message = 'Missing tweak id.' } }
                else {
                    $result = Set-WPTweakState -Id $tid -Enable $en -DryRun:$DryRun
                    $dirty = @('tweaks', 'recommendations', 'detox', 'ai')
                    if ($result.OK -and $tid -in @('ram_svchost_merge','cpu_hvci_off','cpu_vbs_off','cpu_spectre_off','gpu_hags_on','ram_lock_kernel_high')) { $reboot = $true }
                }
            }
            'POST /api/updates/mode' {
                $mode = [string](Get-WPBodyProp $body 'mode' 'Default')
                $result = Set-WPWindowsUpdateMode -Mode $mode -DryRun:$DryRun
                $dirty = @('tweaks', 'services')
            }
            'POST /api/actions/run' {
                $act = [string](Get-WPBodyProp $body 'action' '')
                $prm = Get-WPBodyProp $body 'params' $null
                if (-not $act) { $status = 400; $result = [PSCustomObject]@{ OK = $false; Message = 'Missing action.' } }
                else { $result = Invoke-WPQuickAction -Action $act -Params $prm -DryRun:$DryRun; $dirty = @('tweaks', 'recommendations', 'power') }
            }
            'POST /api/profiles/apply' {
                $prof = [string](Get-WPBodyProp $body 'profile' 'Safe')
                $result = Invoke-WPOneClickProfile -ProfileName $prof -DryRun:$DryRun
                $dirty = @('tweaks', 'services', 'recommendations')
            }
            'POST /api/startup/toggle' {
                $src = [string](Get-WPBodyProp $body 'source' '')
                $nm  = [string](Get-WPBodyProp $body 'name' '')
                $en  = [bool](Get-WPBodyProp $body 'enable' $false)
                if (-not $src -or -not $nm) { $status = 400; $result = [PSCustomObject]@{ OK = $false; Message = 'Missing source or name.' } }
                else { $result = Set-WPStartupItemState -Source $src -Name $nm -Enable $en -DryRun:$DryRun; $dirty = @('startup', 'boot_analyzer') }
            }
            'POST /api/tasks/toggle' {
                $tp = [string](Get-WPBodyProp $body 'taskPath' '')
                $tn = [string](Get-WPBodyProp $body 'taskName' '')
                $en = [bool](Get-WPBodyProp $body 'enable' $false)
                if (-not $tn) { $status = 400; $result = [PSCustomObject]@{ OK = $false; Message = 'Missing taskName.' } }
                else { $result = Set-WPScheduledTaskState -TaskPath $tp -TaskName $tn -Enable $en -DryRun:$DryRun; $dirty = @('startup', 'autoruns') }
            }
            'POST /api/apps/remove' {
                $kd = [string](Get-WPBodyProp $body 'kind' '')
                $ai = [string](Get-WPBodyProp $body 'id' '')
                if (-not $kd -or -not $ai) { $status = 400; $result = [PSCustomObject]@{ OK = $false; Message = 'Missing kind or id.' } }
                else { $result = Remove-WPAppItem -Kind $kd -Id $ai -DryRun:$DryRun; $dirty = @('apps', 'leftovers') }
            }
            'POST /api/winget/run' {
                $md  = [string](Get-WPBodyProp $body 'mode' 'install')
                $ids = @(Get-WPBodyProp $body 'ids' @())
                $result = Invoke-WPWinGetBatch -Mode $md -Ids $ids -DryRun:$DryRun
                $dirty = @('apps')
            }
            'POST /api/process/control' {
                $tp = [int](Get-WPBodyProp $body 'pid' 0)
                $ac = [string](Get-WPBodyProp $body 'action' '')
                $ex = [string](Get-WPBodyProp $body 'expectedName' '')
                if ($tp -le 0 -or -not $ac) { $status = 400; $result = [PSCustomObject]@{ OK = $false; Message = 'Missing pid or action.' } }
                else { $result = Set-WPProcessControl -TargetPid $tp -Action $ac -ExpectedName $ex -DryRun:$DryRun; $dirty = @('monitor') }
            }
            'POST /api/features/set' {
                $ft = [string](Get-WPBodyProp $body 'feature' '')
                $en = [bool](Get-WPBodyProp $body 'enable' $false)
                if (-not $ft) { $status = 400; $result = [PSCustomObject]@{ OK = $false; Message = 'Missing feature.' } }
                else { $result = Set-WPOptionalFeatureState -FeatureName $ft -Enable $en -DryRun:$DryRun; $dirty = @('diagnostics'); if ($result.OK) { $reboot = $true } }
            }
            'POST /api/bench/disk'           { $result = Invoke-WPDiskQuickBench -DryRun:$DryRun }
            'POST /api/bench/dns'            { $result = Invoke-WPDnsLatencyBench -DryRun:$DryRun }
            'POST /api/apps/clean-bloat'     { $result = Invoke-WPMassBloatClean -DryRun:$DryRun; $dirty = @('apps') }
            'POST /api/cleanup/run' {
                $ids = @(Get-WPBodyProp $body 'ids' @())
                $result = Invoke-WPJunkCleanup -Ids $ids -DryRun:$DryRun
                $dirty = @('cleanup', 'recommendations')
            }
            'POST /api/maintenance/launch' {
                $tl = [string](Get-WPBodyProp $body 'tool' '')
                $result = Invoke-WPMaintenanceTool -Tool $tl -DryRun:$DryRun
            }
            'POST /api/config/import' {
                $result = Import-WPUserConfig -ConfigObj $body -DryRun:$DryRun
                $dirty = @('tweaks', 'services')
            }
            'POST /api/vault/snapshot' {
                $lbl = [string](Get-WPBodyProp $body 'label' 'Manual')
                $lbl = ($lbl -replace '[^A-Za-z0-9_\-]', '_')
                if (-not $lbl) { $lbl = 'Manual' }
                $snap = New-WPSystemSnapshot -Label $lbl -DryRun:$DryRun
                $result = [PSCustomObject]@{ OK = $true; Snapshot = $snap; Message = "Snapshot '$($snap.Id)' created." }
            }
            'POST /api/vault/restore' {
                $sid = [string](Get-WPBodyProp $body 'snapshotId' '')
                $result = Invoke-WPSnapshotRestore -SnapshotId $sid -DryRun:$DryRun
                $dirty = @('tweaks', 'services', 'recommendations')
            }
            'POST /api/vault/restore-point'  { $result = New-WPRestorePoint -DryRun:$DryRun }
            'POST /api/vault/undo' {
                $eid = [string](Get-WPBodyProp $body 'entryId' '')
                $result = Undo-WPJournalEntry -EntryId $eid -DryRun:$DryRun
                $dirty = @('tweaks', 'services', 'recommendations', 'security')
            }
            'POST /api/benchmarks/run' {
                $tag = [string](Get-WPBodyProp $body 'tag' 'After')
                if ($tag -notin @('Before', 'After')) { $tag = 'After' }
                $result = Invoke-WPSystemBenchmark -Tag $tag -DryRun:$DryRun
            }
            'POST /api/report/export' {
                $rep = Export-WPComparisonReport
                $result = [PSCustomObject]@{ OK = $rep.OK; Path = $rep.Path; Message = $rep.Message }
            }
            'POST /api/security/fix' {
                $cid = [string](Get-WPBodyProp $body 'checkId' '')
                $result = Invoke-WPSecurityFix -CheckId $cid -DryRun:$DryRun
                $dirty = @('security', 'recommendations')
            }
            'POST /api/recommendations/apply-safe' {
                $result = Invoke-WPApplyRecommendedSafe -DryRun:$DryRun
                $dirty = @('tweaks', 'services', 'security', 'recommendations', 'cleanup')
            }
            'POST /api/automation/gamemode' {
                $en = [bool](Get-WPBodyProp $body 'enabled' $false)
                $wl = Get-WPBodyProp $body 'watchList' $null
                $tr = [bool](Get-WPBodyProp $body 'trimRam' $true)
                $bp = [bool](Get-WPBodyProp $body 'boostPower' $true)
                $result = Set-WPGameModeConfig -Enabled $en -WatchList $wl -TrimRamOnLaunch $tr -BoostPowerPlan $bp -DryRun:$DryRun
            }
            'POST /api/automation/rules/add' {
                $nm = [string](Get-WPBodyProp $body 'name' '')
                $pr = [string](Get-WPBodyProp $body 'priority' 'High')
                $result = Set-WPProcessRule -ProcessName $nm -Priority $pr -DryRun:$DryRun
            }
            'POST /api/automation/rules/remove' {
                $nm = [string](Get-WPBodyProp $body 'name' '')
                $result = Remove-WPProcessRule -ProcessName $nm -DryRun:$DryRun
            }
            'POST /api/automation/schedule' {
                $en  = [bool](Get-WPBodyProp $body 'enable' $false)
                $day = [string](Get-WPBodyProp $body 'dayOfWeek' 'Sunday')
                $tm  = [string](Get-WPBodyProp $body 'time' '03:00')
                $result = Set-WPScheduledMaintenance -Enable $en -DayOfWeek $day -Time $tm -DryRun:$DryRun
            }
            'POST /api/update/apply' {
                $sp = [string](Get-WPBodyProp $body 'sourcePath' '')
                $result = Invoke-WPUsbUpdate -SourcePath $sp -DryRun:$DryRun
            }
            'POST /api/pro/hosts/shield' {
                $en = [bool](Get-WPBodyProp $body 'enable' $false)
                $result = Set-WPHostsShield -Enable $en -DryRun:$DryRun
            }
            'POST /api/pro/hosts/add' {
                $ip = [string](Get-WPBodyProp $body 'ip' '')
                $hn = [string](Get-WPBodyProp $body 'host' '')
                $result = Add-WPHostsEntry -IP $ip -HostName $hn -DryRun:$DryRun
            }
            'POST /api/pro/hosts/remove' {
                $hn = [string](Get-WPBodyProp $body 'host' '')
                $result = Remove-WPHostsEntry -HostName $hn -DryRun:$DryRun
            }
            'POST /api/pro/msi/set' {
                $ip = [string](Get-WPBodyProp $body 'instancePath' '')
                $en = [bool](Get-WPBodyProp $body 'enable' $false)
                $result = Set-WPMsiMode -InstancePath $ip -Enable $en -DryRun:$DryRun
                $dirty = @('msi')
                if ($result.OK) { $reboot = $true }
            }
            'POST /api/pro/ping' {
                $tg = [string](Get-WPBodyProp $body 'target' '1.1.1.1')
                $cn = [int](Get-WPBodyProp $body 'count' 4)
                $result = Invoke-WPLivePing -Target $tg -Count $cn -DryRun:$DryRun
            }
            'POST /api/pro/rescue'           { $result = Invoke-WPRegistryRescue -DryRun:$DryRun }
            'POST /api/pro/drivers/backup'   { $result = Export-WPDriversBackup -DryRun:$DryRun }
            'POST /api/ram/standby-purge'    { $result = Invoke-WPStandbyPurge -DryRun:$DryRun }
            'GET /api/perf/memory-telemetry'  { $result = Get-WPMemoryDeepTelemetry }
            'POST /api/perf/mmagent' {
                $enMc = [bool](Get-WPBodyProp $body 'enable' $true)
                $result = Set-WPMMAgentState -EnableMemoryCompression $enMc -DryRun:$DryRun
            }
            'GET /api/storage/winsxs-inflight' { $result = Get-WPWinSxSInFlightStatus }
            'POST /api/storage/trim-now' {
                $dl = [string](Get-WPBodyProp $body 'drive' 'C')
                $result = Invoke-WPStorageTrimNow -DriveLetter $dl -DryRun:$DryRun
            }
            'POST /api/pro/space/recycle' {
                $fp = [string](Get-WPBodyProp $body 'path' '')
                $result = Remove-WPLargeFileSafe -FilePath $fp -DryRun:$DryRun
            }
            'POST /api/pro/shaders/clean'    { $result = Invoke-WPShaderCacheClean -DryRun:$DryRun }
            'POST /api/pro/defender/exclusions' {
                $ac = [string](Get-WPBodyProp $body 'action' '')
                $pt = [string](Get-WPBodyProp $body 'path' '')
                $result = Set-WPDefenderExclusion -Action $ac -Path $pt -DryRun:$DryRun
            }
            'POST /api/pro/wifi/forget' {
                $ss = [string](Get-WPBodyProp $body 'ssid' '')
                $result = Remove-WPWifiProfile -SSID $ss -DryRun:$DryRun
            }
            'POST /api/pro/wifi/reveal' {
                $ss = [string](Get-WPBodyProp $body 'ssid' '')
                $result = Get-WPWifiProfilePassword -SSID $ss
            }
            'POST /api/pro/license/reveal' {
                $result = Get-WPLicenseInfo
            }
            'POST /api/pro/contextmenu/set' {
                $cl = [string](Get-WPBodyProp $body 'clsid' '')
                $en = [bool](Get-WPBodyProp $body 'enable' $false)
                $result = Set-WPContextMenuItem -CLSID $cl -Enable $en -DryRun:$DryRun
            }
            'POST /api/pro/browsers/clean' {
                $ids = @(Get-WPBodyProp $body 'ids' @())
                $result = Invoke-WPBrowserClean -Ids $ids -DryRun:$DryRun
            }
            'POST /api/apex/jitter'          { $result = Invoke-WPJitterAndCpuBench -DryRun:$DryRun }
            'POST /api/apex/firewall/set' {
                $ac = [string](Get-WPBodyProp $body 'action' '')
                $ep = [string](Get-WPBodyProp $body 'exePath' '')
                $result = Set-WPAppFirewallBlock -Action $ac -ExePath $ep -DryRun:$DryRun
            }
            'POST /api/apex/shortcuts/clean' {
                $paths = @(Get-WPBodyProp $body 'paths' @())
                $result = Invoke-WPCleanBrokenShortcuts -Paths $paths -DryRun:$DryRun
            }
            'POST /api/apex/path/clean' {
                $result = Invoke-WPCleanDeadPathEntries -DryRun:$DryRun
            }

            # === v7.0 SOVEREIGN ENGINE POST ROUTES ===
            'POST /api/sovereign/ai/set' {
                $aid = [string](Get-WPBodyProp $body 'id' 'all')
                $en  = [bool](Get-WPBodyProp $body 'disable' $true)
                $result = Set-WPWin11AiPolicy -Id $aid -Disable $en -DryRun:$DryRun
                $dirty = @('ai', 'tweaks', 'drift')
            }
            'POST /api/sovereign/detox/fix' {
                $did = [string](Get-WPBodyProp $body 'id' '')
                $result = Invoke-WPMythDetoxFix -Id $did -DryRun:$DryRun
                $dirty = @('detox', 'tweaks', 'recommendations')
            }
            'POST /api/sovereign/power/set' {
                $pid2 = [string](Get-WPBodyProp $body 'id' '')
                $acv  = Get-WPBodyProp $body 'acValue' $null
                $dcv  = Get-WPBodyProp $body 'dcValue' $null
                $result = Set-WPHiddenPowerSetting -Id $pid2 -AcValue $acv -DcValue $dcv -DryRun:$DryRun
                $dirty = @('power')
            }
            'POST /api/sovereign/profile/live' {
                $md = [string](Get-WPBodyProp $body 'mode' 'Work')
                $result = Set-WPLiveModeProfile -Mode $md -DryRun:$DryRun
                $dirty = @('power', 'profile')
            }
            'POST /api/sovereign/drift/capture' {
                $lbl = [string](Get-WPBodyProp $body 'label' 'Baseline')
                $result = New-WPDriftSnapshot -Label $lbl -DryRun:$DryRun
                $dirty = @('drift')
            }
            'POST /api/sovereign/drift/diff' {
                $sid = [string](Get-WPBodyProp $body 'snapshotId' '')
                $result = Get-WPDriftDiff -BaselineId $sid
            }
            'POST /api/sovereign/drift/heal' {
                $sid = [string](Get-WPBodyProp $body 'snapshotId' '')
                $result = Invoke-WPHealDrift -BaselineId $sid -DryRun:$DryRun
                $dirty = @('drift', 'ai', 'tweaks', 'services')
            }
            'POST /api/sovereign/ghosts/clean' {
                $ids = @(Get-WPBodyProp $body 'instanceIds' @())
                $result = Remove-WPGhostDevices -InstanceIds $ids -DryRun:$DryRun
                $dirty = @('ghosts')
            }
            'POST /api/sovereign/leftovers/clean' {
                $paths = @(Get-WPBodyProp $body 'paths' @())
                $result = Remove-WPLeftoverFolders -Paths $paths -DryRun:$DryRun
                $dirty = @('leftovers')
            }
            'POST /api/sovereign/winsxs/clean' {
                $ac = [string](Get-WPBodyProp $body 'action' 'component_cleanup')
                $result = Invoke-WPWinSxSAction -Action $ac -DryRun:$DryRun
                $dirty = @('winsxs', 'cleanup')
            }
            'POST /api/sovereign/autoruns/disable' {
                $cat = [string](Get-WPBodyProp $body 'category' '')
                $tgt = [string](Get-WPBodyProp $body 'target' '')
                $result = Disable-WPAutorunItem -Category $cat -Target $tgt -DryRun:$DryRun
                $dirty = @('autoruns', 'startup')
            }

            # === v7.2 DEEPCLEAN DFIR INTEGRATED ROUTES ===
            'POST /api/dfir/forensic-lock' {
                $lk = [bool](Get-WPBodyProp $body 'locked' $true)
                $result = Set-WPDFIRForensicLock -Locked $lk
            }
            'POST /api/dfir/rollback' {
                $rid = [string](Get-WPBodyProp $body 'id' '')
                $result = Invoke-WPDFIRRollbackAction -Id $rid -DryRun:$DryRun
            }
            'GET /api/dfir/cases' { $result = Get-WPDFIRCases }
            'POST /api/dfir/cases/diff' {
                $b1 = [string](Get-WPBodyProp $body 'baseCaseId' '')
                $b2 = [string](Get-WPBodyProp $body 'targetCaseId' '')
                $result = Compare-WPDFIRCases -BaseCaseId $b1 -TargetCaseId $b2
            }
            'POST /api/dfir/bundle' { $result = Export-WPDFIRBundleZip }
            'GET /api/dfir/snapshot'         { $result = Get-WPDFIRSnapshot }
            'GET /api/dfir/usn-ads'          { $result = Get-DFIRNtfsUsnAndAds }
            'GET /api/dfir/prefetch-shim'    { $result = Get-DFIRPrefetchAndShimCache }
            'GET /api/dfir/memory-rwx'       { $result = Get-DFIRMemoryAnomalies }
            'GET /api/dfir/event-gaps'       { $result = Get-DFIREventGapsAndCorrelation }
            'GET /api/dfir/etw-sessions'     { $result = Get-DFIREtwSessions }
            'POST /api/dfir/cancel'          { $result = Request-WPDFIRCancelScan }
            'GET /api/dfir/notes'            { $result = Get-WPDFIRCaseNotes }
            'POST /api/dfir/notes' {
                $nt = [string](Get-WPBodyProp $body 'notes' '')
                $result = Set-WPDFIRCaseNotes -Notes $nt
            }
            'GET /api/dfir/iocs'             { $result = Get-WPDFIRIocs }
            'POST /api/dfir/iocs'            { $result = Set-WPDFIRIocs -IocObj $body }
            'GET /api/dfir/volatile-triage'  { $result = Get-DFIRVolatileNetworkAndUsers }
            'GET /api/dfir/userassist-usb'   { $result = Get-DFIRUserAssistAndUsb }
            'GET /api/dfir/timeline-csv' {
                $tl = Export-WPDFIRTimelineCsv
                $rawStr = [string]$tl.Csv
                $ctype  = 'text/csv; charset=utf-8'
            }
            'POST /api/tools/file-locks' {
                $fp = [string](Get-WPBodyProp $body 'path' '')
                $result = Get-WPFileLockHandles -Path $fp
            }
            'GET /api/tweaks/presets'        { $result = Get-WPTweakPresets }
            'POST /api/tweaks/preset-apply' {
                $pid = [string](Get-WPBodyProp $body 'presetId' 'minimal')
                $result = Invoke-WPTweakPreset -PresetId $pid -DryRun:$DryRun
            }
            'GET /api/dfir/report' {
                $rep = Export-WPDFIRReport
                $rawStr = [string]$rep.Html
                $ctype  = 'text/html; charset=utf-8'
            }
            'POST /api/dfir/scan' {
                $prof = [string](Get-WPBodyProp $body 'profile' 'standard')
                $fullCmd = [bool](Get-WPBodyProp $body 'fullCommandLine' $false)
                $result = Invoke-WPDFIRScan -Profile $prof -DryRun:$DryRun -IncludeFullCommandLine:$fullCmd
            }
            'POST /api/dfir/approvals/review' {
                $aid = [string](Get-WPBodyProp $body 'id' '')
                $dec = [string](Get-WPBodyProp $body 'decision' 'reject')
                $nt  = [string](Get-WPBodyProp $body 'note' '')
                $result = Invoke-WPDFIRApprovalReview -Id $aid -Decision $dec -Note $nt -DryRun:$DryRun
            }
            'POST /api/dfir/quarantine/restore' {
                $qid = [string](Get-WPBodyProp $body 'id' '')
                $result = Invoke-WPDFIRQuarantineRestore -QuarantineId $qid -DryRun:$DryRun
            }
            default {
                $status = 404
                $result = [PSCustomObject]@{ OK = $false; Message = "Route not found: $method $route" }
            }
        }

        if ($null -ne $rawStr) {
            Write-WPReply -Id $id -Ok $true -Status $status -Body $rawStr -ContentType $ctype -RebootRequired $reboot -Dirty $dirty -Msg 'OK'
        } else {
            $okFlag = $true
            $msgOut = ''
            if ($null -ne $result -and $result.PSObject.Properties['OK']) { $okFlag = [bool]$result.OK }
            if ($null -ne $result -and $result.PSObject.Properties['Message']) { $msgOut = [string]$result.Message }
            Write-WPReply -Id $id -Ok $okFlag -Status $status -Body (ConvertTo-WPJsonSafe $result 8) -ContentType $ctype -RebootRequired $reboot -Dirty $dirty -Msg $msgOut
        }
    } catch {
        $errObj = [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message }
        Write-WPReply -Id $id -Ok $false -Status 500 -Body (ConvertTo-WPJsonSafe $errObj 4) -Msg $_.Exception.Message
    }
}
