#Requires -Version 5.1
<#
.SYNOPSIS
    WinPulse Studio v7.0 — Hardened Automation Engine (Auto Game Mode, Sticky Process Priority Rules,
    Elevated Weekly Scheduled Maintenance & Secure Local/USB Offline Updater).
    Fixes:
      - In-memory state cache (zero 4s/6s disk reads!) + DryRun never writes automation.json
      - Weekly Maintenance task registers with -RunLevel Highest + AC-safe settings, saving state ONLY on success
      - Offline USB Updater blocks UNC shares (\\), verifies local canonical paths & manifest files
#>

Set-StrictMode -Version Latest

$script:WPAutoCache = $null

function Get-WPAutomationPath {
    return (Join-Path $script:WPVaultRoot 'automation.json')
}

function Get-WPDefaultAutomationState {
    return [PSCustomObject]@{
        GameMode = [PSCustomObject]@{
            Enabled          = $false
            WatchList        = @('cs2','VALORANT-Win64-Shipping','GTA5','r5apex','FortniteClient-Win64-Shipping','Cyberpunk2077','RocketLeague','dota2','League of Legends','eldenring')
            TrimRamOnLaunch  = $true
            BoostPowerPlan   = $true
            ActiveGame       = ''
            PreviousPlanGuid = ''
        }
        ProcessRules = @()
        WeeklySchedule = [PSCustomObject]@{
            Enabled   = $false
            DayOfWeek = 'Sunday'
            Time      = '03:00'
            TaskName  = 'WinPulse_Weekly_Maintenance'
        }
    }
}

function Get-WPAutomationState {
    if ($null -ne $script:WPAutoCache) { return $script:WPAutoCache }
    $path = Get-WPAutomationPath
    if (Test-Path -LiteralPath $path -ErrorAction SilentlyContinue) {
        try {
            $raw = [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8)
            if ($raw -and $raw.Trim()) {
                $obj = $raw | ConvertFrom-Json
                if ($null -ne $obj -and $obj.PSObject.Properties['GameMode']) {
                    if (-not $obj.PSObject.Properties['ProcessRules'] -or $null -eq $obj.ProcessRules) {
                        $obj | Add-Member -NotePropertyName ProcessRules -NotePropertyValue @() -Force
                    }
                    $script:WPAutoCache = $obj
                    return $obj
                }
            }
        } catch { }
    }
    $script:WPAutoCache = Get-WPDefaultAutomationState
    return $script:WPAutoCache
}

function Save-WPAutomationState {
    param($State, [switch]$DryRun)
    $script:WPAutoCache = $State
    if (-not $DryRun) {
        Write-WPUtf8 -Path (Get-WPAutomationPath) -Content ($State | ConvertTo-Json -Depth 6)
    }
}

function Set-WPGameModeConfig {
    param(
        [bool]$Enabled,
        [string[]]$WatchList = $null,
        [bool]$TrimRamOnLaunch = $true,
        [bool]$BoostPowerPlan = $true,
        [switch]$DryRun
    )
    if ((Get-Command Test-WPDFIRForensicLock -ErrorAction SilentlyContinue) -and [bool](Test-WPDFIRForensicLock)) {
        return [PSCustomObject]@{ Events = @('ForensicLockActive: Automation & RAM Working-Set trimming paused'); ActiveGame = '' }
    }
    $st = Get-WPAutomationState
    $st.GameMode.Enabled = $Enabled
    $st.GameMode.TrimRamOnLaunch = $TrimRamOnLaunch
    $st.GameMode.BoostPowerPlan = $BoostPowerPlan
    if ($null -ne $WatchList -and $WatchList.Count -gt 0) {
        $clean = @($WatchList | ForEach-Object { "$_".Trim() -replace '\.exe$','' } | Where-Object { $_ -ne '' } | Select-Object -Unique)
        $st.GameMode.WatchList = $clean
    }
    Save-WPAutomationState -State $st -DryRun:$DryRun
    return [PSCustomObject]@{ OK = $true; State = $st; Message = "Auto Game Mode $(if($Enabled){'ENABLED'}else{'DISABLED'}) ($($st.GameMode.WatchList.Count) watched games)." }
}

function Set-WPProcessRule {
    param(
        [Parameter(Mandatory = $true)][string]$ProcessName,
        [ValidateSet('High','AboveNormal','Normal','BelowNormal','Idle')][string]$Priority,
        [switch]$DryRun
    )
    $clean = $ProcessName.Trim() -replace '\.exe$',''
    if (-not $clean -or $clean -notmatch '^[A-Za-z0-9_\-\. ]+$') {
        return [PSCustomObject]@{ OK = $false; Message = 'Invalid process name.' }
    }
    $st = Get-WPAutomationState
    $list = @($st.ProcessRules | Where-Object { $_.Name -ne $clean })
    $list += [PSCustomObject]@{ Name = $clean; Priority = $Priority }
    $st.ProcessRules = $list
    Save-WPAutomationState -State $st -DryRun:$DryRun
    return [PSCustomObject]@{ OK = $true; Rules = $st.ProcessRules; Message = "Saved sticky rule: '$clean' -> $Priority." }
}

function Remove-WPProcessRule {
    param([Parameter(Mandatory = $true)][string]$ProcessName, [switch]$DryRun)
    $clean = $ProcessName.Trim() -replace '\.exe$',''
    $st = Get-WPAutomationState
    $st.ProcessRules = @($st.ProcessRules | Where-Object { $_.Name -ne $clean })
    Save-WPAutomationState -State $st -DryRun:$DryRun
    return [PSCustomObject]@{ OK = $true; Rules = $st.ProcessRules; Message = "Removed sticky rule for '$clean'." }
}

function Invoke-WPAutomationTick {
    param([switch]$DryRun)
    $st = Get-WPAutomationState
    $rules = @($st.ProcessRules)
    if (-not $st.GameMode.Enabled -and $rules.Count -eq 0) {
        return [PSCustomObject]@{ Events = @(); ActiveGame = '' }
    }

    $events = @()
    $procs = @(Get-Process -ErrorAction SilentlyContinue)
    foreach ($tp in @($procs | Select-Object -First 60)) { try { if ($tp.Path -and $tp.Path -match '(?i)\\Temp\\') { $events += "ThreatWatch: Temp-path process $($tp.ProcessName) ($($tp.Id))" } } catch {} }
    try {
        foreach ($rule in $rules) {
            foreach ($p in @($procs | Where-Object { $_.ProcessName -ieq $rule.Name })) {
                try {
                    if ("$($p.PriorityClass)" -ne $rule.Priority) {
                        if (-not $DryRun) {
                            $p.PriorityClass = [System.Diagnostics.ProcessPriorityClass]::($rule.Priority)
                        }
                        $events += "PriorityRule: $($p.ProcessName)($($p.Id)) -> $($rule.Priority)"
                    }
                } catch { }
            }
        }

        if ($st.GameMode.Enabled) {
            $matched = $null
            foreach ($g in @($st.GameMode.WatchList)) {
                $hit = $procs | Where-Object { $_.ProcessName -ieq $g } | Select-Object -First 1
                if ($hit) { $matched = $hit; break }
            }
            if ($matched -and -not $st.GameMode.ActiveGame) {
                $prevGuid = ''
                try {
                    $ap = (& powercfg.exe /getactivescheme 2>$null | Out-String)
                    if ($ap -match '([0-9a-fA-F\-]{36})') { $prevGuid = $Matches[1] }
                } catch { }
                $st.GameMode.ActiveGame = $matched.ProcessName
                $st.GameMode.PreviousPlanGuid = $prevGuid
                if (-not $DryRun) {
                    if ($st.GameMode.BoostPowerPlan) { [void](Invoke-WPQuickAction -Action 'power_ultimate' -DryRun:$false) }
                    if ($st.GameMode.TrimRamOnLaunch) { [void](Invoke-WPStandbyPurge -DryRun:$false) }
                    try { $matched.PriorityClass = [System.Diagnostics.ProcessPriorityClass]::High } catch { }
                }
                Save-WPAutomationState -State $st -DryRun:$DryRun
                $events += "GameMode ENGAGED for '$($matched.ProcessName)'"
            } elseif (-not $matched -and $st.GameMode.ActiveGame) {
                $oldGame = $st.GameMode.ActiveGame
                $restoreGuid = $st.GameMode.PreviousPlanGuid
                $st.GameMode.ActiveGame = ''
                if (-not $DryRun -and $restoreGuid -match '^[0-9a-fA-F\-]{36}$') {
                    & powercfg.exe /setactive $restoreGuid 2>$null | Out-Null
                }
                Save-WPAutomationState -State $st -DryRun:$DryRun
                $events += "GameMode RESTORED after '$oldGame' exited"
            }
        }
    } finally {
        foreach ($p in $procs) { try { $p.Dispose() } catch { } }
    }

    return [PSCustomObject]@{ Events = $events; ActiveGame = $st.GameMode.ActiveGame }
}

function Set-WPScheduledMaintenance {
    param(
        [bool]$Enable,
        [ValidateSet('Sunday','Monday','Tuesday','Wednesday','Thursday','Friday','Saturday')][string]$DayOfWeek = 'Sunday',
        [string]$Time = '03:00',
        [switch]$DryRun
    )
    if ($Time -notmatch '^\d{2}:\d{2}$') { $Time = '03:00' }
    $st = Get-WPAutomationState
    $taskName = 'WinPulse_Weekly_Maintenance'
    $rootDir = if ($script:WPAppRoot) { $script:WPAppRoot } else { Split-Path -Parent $script:WPVaultRoot }
    $maintScript = Join-Path $rootDir 'lib\Run-WeeklyMaintenance.ps1'

    if ($DryRun) {
        [void](Add-WPJournalEntry -Kind 'Automation' -Target $taskName -Action $(if($Enable){"Schedule:$DayOfWeek@$Time"}else{'RemoveSchedule'}) -BeforeValue '' -AfterValue 'DryRun' -Status 'DryRun' -Verified $true)
        return [PSCustomObject]@{ OK = $true; State = $st; Message = "DryRun: Would $(if($Enable){"register elevated weekly task '$taskName' every $DayOfWeek at $Time (AC power preferred)"}else{"remove task '$taskName'"})" }
    }

    try {
        if ($Enable) {
            $act  = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$maintScript`""
            $trg  = New-ScheduledTaskTrigger -Weekly -DaysOfWeek $DayOfWeek -At $Time
            $prin = New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType Interactive -RunLevel Highest
            $set  = New-ScheduledTaskSettingsSet -StartWhenAvailable -DisallowHardTerminate:$false
            Register-ScheduledTask -TaskName $taskName -Action $act -Trigger $trg -Principal $prin -Settings $set -Force -ErrorAction Stop | Out-Null
            $st.WeeklySchedule.Enabled = $true; $st.WeeklySchedule.DayOfWeek = $DayOfWeek; $st.WeeklySchedule.Time = $Time
            Save-WPAutomationState -State $st
            [void](Add-WPJournalEntry -Kind 'Automation' -Target $taskName -Action "Scheduled:$DayOfWeek@$Time" -BeforeValue '' -AfterValue 'Enabled(Elevated)' -Status 'OK' -Verified $true)
            return [PSCustomObject]@{ OK = $true; State = $st; Message = "Elevated weekly maintenance scheduled every $DayOfWeek at $Time." }
        } else {
            Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue
            $st.WeeklySchedule.Enabled = $false
            Save-WPAutomationState -State $st
            [void](Add-WPJournalEntry -Kind 'Automation' -Target $taskName -Action 'Removed' -BeforeValue '' -AfterValue 'Disabled' -Status 'OK' -Verified $true)
            return [PSCustomObject]@{ OK = $true; State = $st; Message = "Removed weekly maintenance task '$taskName'." }
        }
    } catch {
        return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message }
    }
}

function Get-WPUsbUpdateCheck {
    param([string]$CustomPath = '')
    $rootDir = if ($script:WPAppRoot) { $script:WPAppRoot } else { Split-Path -Parent $script:WPVaultRoot }
    $localVer = '7.0.0'
    $lvFile = Join-Path $rootDir 'version.json'
    if (Test-Path -LiteralPath $lvFile) {
        try { $localVer = (([System.IO.File]::ReadAllText($lvFile, [System.Text.Encoding]::UTF8)) | ConvertFrom-Json).Version } catch { }
    }

    $candidates = @()
    if ($CustomPath -and -not $CustomPath.StartsWith('\\') -and (Test-Path -LiteralPath $CustomPath)) { $candidates += $CustomPath }
    foreach ($di in [System.IO.DriveInfo]::GetDrives()) {
        if ($di.DriveType -eq [System.IO.DriveType]::Removable -and $di.IsReady) {
            $p = Join-Path $di.Name 'WinPulse-Studio'
            if (Test-Path -LiteralPath (Join-Path $p 'version.json')) { $candidates += $p }
        }
    }

    $found = @()
    foreach ($c in @($candidates | Select-Object -Unique)) {
        if ($c.TrimEnd('\') -ieq $rootDir.TrimEnd('\')) { continue }
        try {
            $rm = ([System.IO.File]::ReadAllText((Join-Path $c 'version.json'), [System.Text.Encoding]::UTF8)) | ConvertFrom-Json
            $isNewer = ([version]$rm.Version -gt [version]$localVer)
            $found += [PSCustomObject]@{ SourcePath = $c; Version = $rm.Version; ReleaseDate = $rm.ReleaseDate; IsNewer = $isNewer }
        } catch { }
    }

    return [PSCustomObject]@{
        LocalVersion = $localVer
        Sources      = $found
        UpdateFound  = (@($found | Where-Object { $_.IsNewer }).Count -gt 0)
    }
}

function Invoke-WPUsbUpdate {
    param(
        [Parameter(Mandatory = $true)][string]$SourcePath,
        [switch]$DryRun
    )
    # Security: strictly block UNC network paths (\\attacker\share) and non-local paths!
    if ([string]::IsNullOrWhiteSpace($SourcePath) -or $SourcePath.Trim().StartsWith('\\') -or $SourcePath -notmatch '^[A-Za-z]:\\') {
        return [PSCustomObject]@{ OK = $false; Message = 'Security block: Only verified local or USB drive paths (e.g. E:\WinPulse-Studio) are permitted.' }
    }
    $fullSrc = [System.IO.Path]::GetFullPath($SourcePath).TrimEnd('\')
    $rootDir = if ($script:WPAppRoot) { $script:WPAppRoot } else { Split-Path -Parent $script:WPVaultRoot }
    if (-not (Test-Path -LiteralPath (Join-Path $fullSrc 'Start-WinPulseServer.ps1')) -or
        -not (Test-Path -LiteralPath (Join-Path $fullSrc 'version.json'))) {
        return [PSCustomObject]@{ OK = $false; Message = "Invalid WinPulse update package at: $fullSrc" }
    }
    # Require removable drive in live mode to prevent arbitrary local folder code-overwrite
    $driveRoot = [System.IO.Path]::GetPathRoot($fullSrc)
    $di = New-Object System.IO.DriveInfo($driveRoot)
    if (-not $DryRun -and $di.DriveType -ne [System.IO.DriveType]::Removable) {
        return [PSCustomObject]@{ OK = $false; Message = "Security block: Source drive '$driveRoot' is not a Removable USB drive." }
    }
    if ($DryRun) {
        return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would sync verified WinPulse files from '$fullSrc' into '$rootDir' (preserving Vault/)." }
    }
    $copied = 0
    $allowedTop = @('Start-WinPulseServer.ps1','version.json','Launch-WinPulse.bat','core','lib','ui')
    foreach ($f in @(Get-ChildItem -LiteralPath $fullSrc -Recurse -File | Where-Object { $_.FullName -notmatch '\\Vault\\' -and $_.Name -ne 'WinPulseStudio.exe' })) {
        $rel = $f.FullName.Substring($fullSrc.Length).TrimStart('\')
        $top = ($rel -split '\\')[0]
        if ($top -notin $allowedTop) { continue }
        $dst = Join-Path $rootDir $rel
        $dstDir = Split-Path -Parent $dst
        if (-not (Test-Path -LiteralPath $dstDir)) { New-Item -ItemType Directory -Path $dstDir -Force | Out-Null }
        Copy-Item -LiteralPath $f.FullName -Destination $dst -Force -ErrorAction Stop
        $copied++
    }
    return [PSCustomObject]@{ OK = $true; FilesCopied = $copied; Message = "Verified & updated $copied file(s) from USB '$fullSrc' (Vault/ preserved). Restart WinPulse." }
}
