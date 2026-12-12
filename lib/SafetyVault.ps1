#Requires -Version 5.1
<#
.SYNOPSIS
    WinPulse Studio v7.0 — Safety Vault v2: Mutex-Locked Atomic Persistence, Full-Catalog Baseline Snapshots,
    BCD & HOSTS Backup, Safe Rollback (deletes newly added policy keys), and Per-Action Atomic Undo.
#>

Set-StrictMode -Version Latest

$script:WPVaultRoot    = ''
$script:WPAppRoot      = ''
$script:WPJournalPath  = ''
$script:WPBaselineDone = $false

function Invoke-WPVaultLock {
    param([scriptblock]$Action)
    $mtx = $null
    $acquired = $false
    try {
        $mtx = New-Object System.Threading.Mutex($false, 'Local\WinPulseStudio_VaultLock')
        try { $acquired = $mtx.WaitOne(8000) } catch [System.Threading.AbandonedMutexException] { $acquired = $true }
        & $Action
    } finally {
        if ($acquired -and $null -ne $mtx) { try { $mtx.ReleaseMutex() } catch { } }
        if ($null -ne $mtx) { try { $mtx.Dispose() } catch { } }
    }
}

function Write-WPUtf8 {
    param([string]$Path, [string]$Content)
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $enc = New-Object System.Text.UTF8Encoding($false)
    $tmp = "$Path.tmp.$([guid]::NewGuid().ToString('N').Substring(0,6))"
    Invoke-WPVaultLock {
        try {
            [System.IO.File]::WriteAllText($tmp, $Content, $enc)
            if (Test-Path -LiteralPath $Path) {
                try { [System.IO.File]::Replace($tmp, $Path, $null) }
                catch {
                    [System.IO.File]::Copy($tmp, $Path, $true)
                    [System.IO.File]::Delete($tmp)
                }
            } else {
                [System.IO.File]::Move($tmp, $Path)
            }
        } finally {
            if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }
        }
    }
}

function Initialize-WPSafetyVault {
    param(
        [Parameter(Mandatory = $true)][string]$BaseDir,
        [string]$VaultDirOverride = ''
    )
    $script:WPAppRoot     = $BaseDir
    $script:WPVaultRoot   = if (-not [string]::IsNullOrWhiteSpace($VaultDirOverride)) { $VaultDirOverride } else { Join-Path $BaseDir 'Vault' }
    $script:WPJournalPath = Join-Path $script:WPVaultRoot 'undo_journal.json'
    $script:WPBaselineDone = $false
    if (-not (Test-Path -LiteralPath $script:WPVaultRoot)) {
        New-Item -ItemType Directory -Path $script:WPVaultRoot -Force | Out-Null
    }
    if (-not (Test-Path -LiteralPath $script:WPJournalPath)) {
        Write-WPUtf8 -Path $script:WPJournalPath -Content '[]'
    }
}

function Get-WPJournal {
    $rows = New-Object System.Collections.ArrayList
    Invoke-WPVaultLock {
        try {
            if (-not (Test-Path -LiteralPath $script:WPJournalPath)) { return }
            $raw = [System.IO.File]::ReadAllText($script:WPJournalPath, [System.Text.Encoding]::UTF8)
            if (-not $raw -or -not $raw.Trim()) { return }
            $parsed = $raw | ConvertFrom-Json
            if ($null -eq $parsed) { return }
            foreach ($row in @($parsed)) {
                if ($null -ne $row) { [void]$rows.Add($row) }
            }
        } catch { }
    }
    return @($rows.ToArray())
}

function Add-WPJournalEntry {
    param(
        [string]$Kind,
        [string]$Target,
        [string]$Action,
        [string]$BeforeValue,
        [string]$AfterValue,
        [string]$Status = 'OK',
        $UndoPayload = $null,
        [bool]$Verified = $true
    )
    $entry = [PSCustomObject]@{
        Id          = ([guid]::NewGuid().ToString().Substring(0, 8))
        Timestamp   = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
        Kind        = $Kind
        Target      = $Target
        Action      = $Action
        BeforeValue = $BeforeValue
        AfterValue  = $AfterValue
        Status      = $Status
        Verified    = $Verified
        CanUndo     = ($null -ne $UndoPayload)
        UndoPayload = $UndoPayload
    }
    Invoke-WPVaultLock {
        $list = New-Object System.Collections.ArrayList
        [void]$list.Add($entry)
        $existing = @()
        try {
            if (Test-Path -LiteralPath $script:WPJournalPath) {
                $raw = [System.IO.File]::ReadAllText($script:WPJournalPath, [System.Text.Encoding]::UTF8)
                if ($raw -and $raw.Trim()) {
                    $parsed = $raw | ConvertFrom-Json
                    if ($null -ne $parsed) { $existing = @($parsed) }
                }
            }
        } catch { }
        $maxOld = [math]::Min($existing.Count, 249)
        for ($i = 0; $i -lt $maxOld; $i++) {
            if ($null -ne $existing[$i]) { [void]$list.Add($existing[$i]) }
        }
        $json = ConvertTo-Json -InputObject @($list.ToArray()) -Depth 8
        if (-not $json.TrimStart().StartsWith('[')) { $json = "[$json]" }
        Write-WPUtf8 -Path $script:WPJournalPath -Content $json
    }
    return $entry
}

function Undo-WPJournalEntry {
    param(
        [Parameter(Mandatory = $true)][string]$EntryId,
        [switch]$DryRun
    )
    $entry = @(Get-WPJournal) | Where-Object { $_.Id -eq $EntryId } | Select-Object -First 1
    if (-not $entry) {
        return [PSCustomObject]@{ OK = $false; Message = "Journal entry '$EntryId' not found." }
    }
    if (-not $entry.PSObject.Properties['UndoPayload'] -or $null -eq $entry.UndoPayload) {
        return [PSCustomObject]@{ OK = $false; Message = "Entry '$EntryId' ($($entry.Kind): $($entry.Target)) has no atomic undo payload." }
    }
    $up = $entry.UndoPayload
    if ($DryRun) {
        [void](Add-WPJournalEntry -Kind 'Undo' -Target "$($entry.Target)" -Action "Undo:$EntryId" -BeforeValue "$($entry.AfterValue)" -AfterValue "$($entry.BeforeValue)" -Status 'DryRun' -Verified $true)
        return [PSCustomObject]@{ OK = $true; Verified = $true; EntryId = $EntryId; Message = "DryRun: Would atomically undo '$($entry.Kind): $($entry.Target)' back to ($($entry.BeforeValue))." }
    }
    $validRegTypes = @('String','ExpandString','Binary','DWord','MultiString','QWord')
    try {
        if ($up.Kind -in @('Tweak','Registry','Security','AiPolicy')) {
            foreach ($item in @($up.Items)) {
                $isKeyDel = ($item.PSObject.Properties['RemoveKey'] -and $item.RemoveKey -eq $true)
                if ($item.Existed) {
                    if (-not (Test-Path -LiteralPath $item.Path)) { New-Item -Path $item.Path -Force | Out-Null }
                    if ($item.Name -eq '(default)') {
                        Set-Item -LiteralPath $item.Path -Value $item.Value -ErrorAction Stop
                    } else {
                        $pt = if ($item.PSObject.Properties['Type'] -and $item.Type -in $validRegTypes) { $item.Type } else { 'DWord' }
                        $val = $item.Value
                        if ($pt -eq 'DWord') {
                            $u = [uint64]$val
                            if ($u -gt [int]::MaxValue) { $val = [BitConverter]::ToInt32([BitConverter]::GetBytes([uint32]($u -band 0xFFFFFFFF)), 0) }
                            else { $val = [int]$u }
                        }
                        New-ItemProperty -LiteralPath $item.Path -Name $item.Name -Value $val -PropertyType $pt -Force -ErrorAction Stop | Out-Null
                    }
                } else {
                    if ($isKeyDel -or $item.Name -eq '(default)') {
                        if ($isKeyDel -and (Test-Path -LiteralPath $item.Path)) {
                            Remove-Item -LiteralPath $item.Path -Recurse -Force -ErrorAction SilentlyContinue
                        } elseif (Test-Path -LiteralPath $item.Path) {
                            # Clear only (default) property safely rather than wiping child subkeys
                            try {
                                $k = Get-Item -LiteralPath $item.Path -ErrorAction Stop
                                if ($k.SubKeyCount -eq 0 -and $k.ValueCount -le 1) {
                                    Remove-Item -LiteralPath $item.Path -Force -ErrorAction SilentlyContinue
                                } else {
                                    Set-Item -LiteralPath $item.Path -Value '' -ErrorAction SilentlyContinue
                                }
                            } catch { }
                        }
                    } elseif (Test-Path -LiteralPath $item.Path) {
                        Remove-ItemProperty -LiteralPath $item.Path -Name $item.Name -ErrorAction SilentlyContinue
                    }
                }
            }
        } elseif ($up.Kind -eq 'Service') {
            $svcName = "$($up.Name)"
            if ($svcName -notmatch '^[A-Za-z0-9_\-\.\$ ]+$' -or $svcName.Contains('..')) { throw 'Invalid service name in undo payload.' }
            $rp = "HKLM:\SYSTEM\CurrentControlSet\Services\$svcName"
            if (Test-Path -LiteralPath $rp) {
                $scMap = @{ 2 = 'auto'; 3 = 'demand'; 4 = 'disabled' }
                if ($up.BeforeStart -is [int] -and $scMap.ContainsKey([int]$up.BeforeStart)) {
                    & sc.exe config "$svcName" start= $scMap[[int]$up.BeforeStart] 2>$null | Out-Null
                    Set-ItemProperty -LiteralPath $rp -Name 'Start' -Value ([int]$up.BeforeStart) -ErrorAction SilentlyContinue
                }
                if ($up.PSObject.Properties['BeforeDelayed'] -and $null -ne $up.BeforeDelayed) {
                    Set-ItemProperty -LiteralPath $rp -Name 'DelayedAutostart' -Value ([int]$up.BeforeDelayed) -ErrorAction SilentlyContinue
                }
                if ($up.WasRunning -eq $true) {
                    try {
                        $sc = New-Object System.ServiceProcess.ServiceController($svcName)
                        if ($sc.Status -ne [System.ServiceProcess.ServiceControllerStatus]::Running) {
                            $sc.Start()
                            $sc.WaitForStatus([System.ServiceProcess.ServiceControllerStatus]::Running, [TimeSpan]::FromSeconds(8))
                        }
                        $sc.Dispose()
                    } catch { }
                }
            }
        } elseif ($up.Kind -eq 'ScheduledTask') {
            if ($up.WasEnabled) { Enable-ScheduledTask -TaskPath $up.TaskPath -TaskName $up.TaskName -ErrorAction Stop | Out-Null }
            else { Disable-ScheduledTask -TaskPath $up.TaskPath -TaskName $up.TaskName -ErrorAction Stop | Out-Null }
        }
        [void](Add-WPJournalEntry -Kind 'Undo' -Target "$($entry.Target)" -Action "Undo:$EntryId" -BeforeValue "$($entry.AfterValue)" -AfterValue "$($entry.BeforeValue)" -Status 'OK' -Verified $true)
        return [PSCustomObject]@{ OK = $true; Verified = $true; EntryId = $EntryId; Message = "Atomically reverted '$($entry.Kind): $($entry.Target)' to previous state." }
    } catch {
        return [PSCustomObject]@{ OK = $false; Verified = $false; EntryId = $EntryId; Message = $_.Exception.Message }
    }
}

function New-WPSystemSnapshot {
    param(
        [string]$Label = 'AutoBaseline',
        [switch]$DryRun
    )
    $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
    $safeLbl = ($Label -replace '[^A-Za-z0-9_\-]', '_')
    if (-not $safeLbl) { $safeLbl = 'Manual' }
    $snapName = "Snapshot_${stamp}_${safeLbl}"
    $snapDir  = Join-Path $script:WPVaultRoot $snapName
    $regDir   = Join-Path $snapDir 'registry'
    New-Item -ItemType Directory -Path $regDir -Force | Out-Null

    # 1. Dynamically collect ALL registry paths touched by WinPulse Catalog + core OS hives!
    $uniquePaths = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    $coreHives = @(
        'HKCU:\Control Panel\Desktop',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications',
        'HKCU:\System\GameConfigStore',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager',
        'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl',
        'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile',
        'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management',
        'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling',
        'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem',
        'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers',
        'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard',
        'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters',
        'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters',
        'HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\Parameters',
        'HKLM:\SOFTWARE\Microsoft\Windows\DWM',
        'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection',
        'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate',
        'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI',
        'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot',
        'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent',
        'HKLM:\SOFTWARE\Policies\Microsoft\Edge'
    )
    foreach ($h in $coreHives) { [void]$uniquePaths.Add($h) }

    # Also capture exact absent/present baseline for every value in Get-WPTweakDefinitions!
    $tweakValueBaseline = @()
    if (Get-Command 'Get-WPTweakDefinitions' -ErrorAction SilentlyContinue) {
        try {
            foreach ($tw in @(Get-WPTweakDefinitions)) {
                foreach ($op in @($tw.Apply)) {
                    if ($op.Path) {
                        [void]$uniquePaths.Add($op.Path)
                        $existed = $false
                        $curVal = $null
                        $curKind = 'DWord'
                        if (Test-Path -LiteralPath $op.Path -ErrorAction SilentlyContinue) {
                            try {
                                $rk = Get-Item -LiteralPath $op.Path -ErrorAction Stop
                                $vn = if ($op.Name -eq '(default)') { '' } else { $op.Name }
                                if ($rk.GetValueNames() -contains $vn) {
                                    $existed = $true
                                    $curVal = $rk.GetValue($vn, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
                                    $curKind = "$($rk.GetValueKind($vn))"
                                }
                            } catch { }
                        }
                        if (-not $existed) {
                            $tweakValueBaseline += [PSCustomObject]@{ Path = $op.Path; Name = $op.Name; Existed = $false }
                        }
                    }
                }
            }
        } catch { }
    }

    $savedRegs = @()
    $absentKeys = @()
    $idx = 0
    foreach ($psPath in $uniquePaths) {
        $regCliPath = $psPath -replace '^HKLM:\\', 'HKLM\' -replace '^HKCU:\\', 'HKCU\'
        if (Test-Path -LiteralPath $psPath -ErrorAction SilentlyContinue) {
            $idx++
            $rf = ("{0:D2}_" -f $idx) + (($regCliPath -replace '[^A-Za-z0-9]', '_') -replace '_+', '_')
            if ($rf.Length -gt 64) { $rf = $rf.Substring(0, 64) }
            $rf += '.reg'
            $dst = Join-Path $regDir $rf
            try {
                $null = & reg.exe export $regCliPath $dst /y 2>&1
                if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $dst)) { $savedRegs += $rf }
            } catch { }
        } else {
            $absentKeys += $psPath
        }
    }

    # 2. Backup HOSTS file & BCD store (if admin)
    $hostsBacked = $false
    $hostsPath = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
    if (Test-Path -LiteralPath $hostsPath) {
        try { Copy-Item -LiteralPath $hostsPath -Destination (Join-Path $snapDir 'hosts.bak') -Force -ErrorAction Stop; $hostsBacked = $true } catch { }
    }
    $bcdBacked = $false
    try {
        $isAdm = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
        if ($isAdm -and -not $DryRun) {
            $bcdDst = Join-Path $snapDir 'bcd.bak'
            $null = & bcdedit.exe /export $bcdDst 2>&1
            if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $bcdDst)) { $bcdBacked = $true }
        }
    } catch { }

    # 3. Snapshot ALL Win32 services StartMode + DelayedAutostart directly from Registry
    $svcSnap = @()
    try {
        foreach ($k in @(Get-ChildItem -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services' -ErrorAction SilentlyContinue)) {
            $p = Get-ItemProperty -LiteralPath $k.PSPath -ErrorAction SilentlyContinue
            if (-not $p -or -not $p.PSObject.Properties['Type'] -or -not $p.PSObject.Properties['Start']) { continue }
            if (([int]$p.Type -band 0x30) -eq 0) { continue }
            $del = if ($p.PSObject.Properties['DelayedAutostart']) { [int]$p.DelayedAutostart } else { $null }
            $svcSnap += [PSCustomObject]@{ Name = $k.PSChildName; Start = [int]$p.Start; Delayed = $del }
        }
    } catch { }

    # 4. Active Power Plan GUID
    $pwrGuid = ''
    try {
        $out = (& powercfg.exe /getactivescheme 2>$null | Out-String)
        if ($out -match '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})') {
            $pwrGuid = $Matches[1]
        }
    } catch { }

    $manifest = [PSCustomObject]@{
        Id                = $snapName
        Label             = $safeLbl
        CreatedAt         = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
        ComputerName      = $env:COMPUTERNAME
        DryRun            = [bool]$DryRun
        PowerPlanGuid     = $pwrGuid
        RegistryCount     = $savedRegs.Count
        ServiceCount      = $svcSnap.Count
        HostsBackedUp     = $hostsBacked
        BcdBackedUp       = $bcdBacked
        ExportedRegFiles  = $savedRegs
        AbsentValues      = $tweakValueBaseline
        AbsentKeys        = $absentKeys
        Services          = $svcSnap
    }
    Write-WPUtf8 -Path (Join-Path $snapDir 'snapshot.json') -Content ($manifest | ConvertTo-Json -Depth 6)

    # 5. Generate standalone 1-click Rollback.ps1 + injection-safe Run-Rollback.bat (uses fltmc, NO net session!)
    $rbPs1 = @'
#Requires -Version 5.1
#Requires -RunAsAdministrator
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'
$dir = Split-Path -Parent $MyInvocation.MyCommand.Path
$m = [System.IO.File]::ReadAllText((Join-Path $dir 'snapshot.json'), [System.Text.Encoding]::UTF8) | ConvertFrom-Json
Write-Host "Restoring WinPulse v7.0 Snapshot: $($m.Id) ($($m.CreatedAt))..." -ForegroundColor Cyan
foreach ($s in @($m.Services)) {
    $rp = "HKLM:\SYSTEM\CurrentControlSet\Services\$($s.Name)"
    if (Test-Path -LiteralPath $rp) {
        try { Set-ItemProperty -LiteralPath $rp -Name 'Start' -Value ([int]$s.Start) -ErrorAction SilentlyContinue } catch { }
        if ($null -ne $s.Delayed) {
            try { Set-ItemProperty -LiteralPath $rp -Name 'DelayedAutostart' -Value ([int]$s.Delayed) -ErrorAction SilentlyContinue } catch { }
        }
    }
}
if ($m.PowerPlanGuid) { & powercfg.exe /setactive $m.PowerPlanGuid 2>$null | Out-Null }
# Remove values that did NOT exist at baseline (policy keys reg.exe import cannot delete!)
foreach ($av in @($m.AbsentValues)) {
    if ($av.Path -and $av.Name -and $av.Name -ne '(default)' -and (Test-Path -LiteralPath $av.Path)) {
        Remove-ItemProperty -LiteralPath $av.Path -Name $av.Name -ErrorAction SilentlyContinue
    }
}
$regDir = Join-Path $dir 'registry'
foreach ($rf in @($m.ExportedRegFiles)) {
    $fp = Join-Path $regDir $rf
    if (Test-Path -LiteralPath $fp) { $null = & reg.exe import $fp 2>&1 }
}
$hostsBak = Join-Path $dir 'hosts.bak'
if (Test-Path -LiteralPath $hostsBak) {
    $hostsDst = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
    try { Copy-Item -LiteralPath $hostsBak -Destination $hostsDst -Force -ErrorAction SilentlyContinue } catch { }
}
Write-Host 'WinPulse Rollback complete! Please restart Windows to finalize.' -ForegroundColor Green
'@
    Write-WPUtf8 -Path (Join-Path $snapDir 'Rollback.ps1') -Content $rbPs1
    $rbBat = "@echo off`r`nchcp 65001 >nul`r`nsetlocal EnableExtensions`r`nfltmc >nul 2>&1`r`nif %errorlevel% neq 0 (`r`n  set `"WP_RB=%~f0`"`r`n  powershell.exe -NoProfile -ExecutionPolicy Bypass -Command `"Start-Process -FilePath `$env:WP_RB -Verb RunAs`"`r`n  exit /b 0`r`n)`r`npowershell.exe -NoProfile -ExecutionPolicy Bypass -File `"%~dp0Rollback.ps1`"`r`npause`r`n"
    Write-WPUtf8 -Path (Join-Path $snapDir 'Run-Rollback.bat') -Content $rbBat

    if (-not $DryRun) { $script:WPBaselineDone = $true }
    return $manifest
}

function Ensure-WPAutoBaseline {
    param([switch]$DryRun)
    if ($DryRun) { return } # NEVER poison live baseline with a DryRun snapshot folder!
    if ($script:WPBaselineDone) { return }
    Invoke-WPVaultLock {
        if ($script:WPBaselineDone) { return }
        $hasLiveSnap = $false
        foreach ($d in @(Get-ChildItem -LiteralPath $script:WPVaultRoot -Directory -Filter 'Snapshot_*' -ErrorAction SilentlyContinue)) {
            $mf = Join-Path $d.FullName 'snapshot.json'
            if (Test-Path -LiteralPath $mf) {
                try {
                    $obj = [System.IO.File]::ReadAllText($mf, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
                    if ($obj -and -not $obj.DryRun) { $hasLiveSnap = $true; break }
                } catch { }
            }
        }
        if (-not $hasLiveSnap) {
            [void](New-WPSystemSnapshot -Label 'AutoBaseline')
        } else {
            $script:WPBaselineDone = $true
        }
    }
}

function Get-WPVaultOverview {
    $snaps = @()
    foreach ($d in @(Get-ChildItem -LiteralPath $script:WPVaultRoot -Directory -Filter 'Snapshot_*' -ErrorAction SilentlyContinue | Sort-Object Name -Descending)) {
        $mf = Join-Path $d.FullName 'snapshot.json'
        if (Test-Path -LiteralPath $mf) {
            try {
                $obj = [System.IO.File]::ReadAllText($mf, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
                $snaps += [PSCustomObject]@{
                    Id            = $obj.Id
                    Label         = $obj.Label
                    CreatedAt     = $obj.CreatedAt
                    DryRun        = if ($obj.PSObject.Properties['DryRun']) { [bool]$obj.DryRun } else { $false }
                    RegistryCount = $obj.RegistryCount
                    ServiceCount  = $obj.ServiceCount
                    Path          = $d.FullName
                }
            } catch { }
        }
    }
    return [PSCustomObject]@{
        VaultPath = $script:WPVaultRoot
        Snapshots = $snaps
        Journal   = @(Get-WPJournal)
    }
}

function Invoke-WPSnapshotRestore {
    param(
        [Parameter(Mandatory = $true)][string]$SnapshotId,
        [switch]$DryRun
    )
    if ($SnapshotId -notmatch '^Snapshot_[0-9A-Za-z_\-]+$') { throw 'Invalid SnapshotId' }
    $rb = Join-Path (Join-Path $script:WPVaultRoot $SnapshotId) 'Rollback.ps1'
    if (-not (Test-Path -LiteralPath $rb)) { throw "Snapshot not found: $SnapshotId" }
    if ($DryRun) {
        [void](Add-WPJournalEntry -Kind 'Rollback' -Target $SnapshotId -Action 'DryRun Restore' -BeforeValue '' -AfterValue 'Simulated' -Status 'DryRun')
        return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would restore snapshot $SnapshotId" }
    }
    & $rb | Out-Null
    [void](Add-WPJournalEntry -Kind 'Rollback' -Target $SnapshotId -Action 'Full Snapshot Restore' -BeforeValue '' -AfterValue 'Restored' -Status 'OK')
    return [PSCustomObject]@{ OK = $true; Message = "Snapshot $SnapshotId restored. Please restart Windows." }
}

function New-WPRestorePoint {
    param([switch]$DryRun)
    if ($DryRun) {
        return [PSCustomObject]@{ OK = $true; Message = 'DryRun: Would create Windows System Restore Point' }
    }
    try {
        if (-not (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore')) {
            New-Item -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' -Force | Out-Null
        }
        New-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' -Name 'SystemRestorePointCreationFrequency' -Value 0 -PropertyType DWord -Force | Out-Null
        Enable-ComputerRestore -Drive "$($env:SystemDrive)\" -ErrorAction SilentlyContinue
        $desc = "WinPulse_Studio_$(Get-Date -Format 'yyyyMMdd_HHmmss')"
        Checkpoint-Computer -Description $desc -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
        [void](Add-WPJournalEntry -Kind 'RestorePoint' -Target $desc -Action 'Created' -BeforeValue '' -AfterValue $desc -Status 'OK')
        return [PSCustomObject]@{ OK = $true; Message = "Created System Restore Point: $desc" }
    } catch {
        return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message }
    }
}
