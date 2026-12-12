#Requires -Version 5.1
<#
.SYNOPSIS
    WinPulse Studio v7.0 Sovereign Edition — Flagship Offline Power Modules (100% Native PS 5.1 / Win32 / CIM, Zero External Drivers, Zero wmic.exe):
      1. Win11 24H2/25H2 AI & Recall Neutralizer (Policy-first, 100% Reversible)
      2. NVMe / SATA SMART Disk Health & Wear Inspector (Get-StorageReliabilityCounter + USB/RAID Passthrough Guard)
      3. Myth & Misconfig Detox Scanner (Detects & Fixes Harmful Internet Tweaks + Vanguard/HVCI Guard)
      4. Hidden Power Plan Unlocker & Hybrid P/E-Core Tuner + 1-Click Live Mode Switcher (Gaming/Work/Battery/Quiet/Revert)
      5. Autoruns-Lite Persistence & Threat Hunter (MITRE ATT&CK: WMI Subscriptions, IFEO, Winlogon, Unsigned Tasks, Browser Extensions)
      6. OS Drift Guard & Time-Machine Diff ("What Changed on My PC?" + 1-Click Heal Drift)
      7. Ghost / Phantom Disconnected PnP Device Cleaner
      8. Display EDID, HDR & True Refresh Rate Inspector
      9. Leftover AppData & Dead Registry Uninstaller Radar
     10. WinSxS & Servicing Suite (24H2/25H2-Safe — NO /ResetBase)
     11. Modern Standby SleepStudy & Battery Cycle XML Analyzer
#>

Set-StrictMode -Version Latest

# ==============================================================================
# 1. WIN11 24H2/25H2 AI & RECALL NEUTRALIZER (POLICY-FIRST, 100% REVERSIBLE)
# ==============================================================================
function Get-WPWin11AiPolicies {
    return @(
        @{
            Id='ai_recall'; TitleAr='تعطيل Windows Recall (لقطات الشاشة التلقائية)'; TitleEn='Disable Windows Recall Snapshots & AI Data Analysis'
            DescAr='يمنع التقاط وحفظ صور شاشتك بالذكاء الاصطناعي عبر Group Policy الآمن.'
            DescEn='Blocks Recall snapshot capture & local AI indexing via official WindowsAI Group Policy.'
            Check=@{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name='AllowRecallEnablement'; OffVal=0 }
            DisableOps=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name='AllowRecallEnablement'; Val=0; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name='DisableAIDataAnalysis'; Val=1; Type='DWord' },
                @{ Path='HKCU:\Software\Policies\Microsoft\Windows\WindowsAI'; Name='DisableAIDataAnalysis'; Val=1; Type='DWord' }
            )
            RestoreOps=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name='AllowRecallEnablement'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name='DisableAIDataAnalysis'; Remove=$true },
                @{ Path='HKCU:\Software\Policies\Microsoft\Windows\WindowsAI'; Name='DisableAIDataAnalysis'; Remove=$true }
            )
        },
        @{
            Id='ai_copilot'; TitleAr='تعطيل Windows Copilot (شريط المهام والاختصار)'; TitleEn='Disable Windows Copilot Policy'
            DescAr='يوقف Copilot عبر نهج المجموعة للمستخدم والنظام دون إتلاف مكونات ويندوز.'
            DescEn='Disables Copilot via HKLM & HKCU WindowsCopilot policy keys.'
            Check=@{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot'; Name='TurnOffWindowsCopilot'; OffVal=1 }
            DisableOps=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot'; Name='TurnOffWindowsCopilot'; Val=1; Type='DWord' },
                @{ Path='HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot'; Name='TurnOffWindowsCopilot'; Val=1; Type='DWord' }
            )
            RestoreOps=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot'; Name='TurnOffWindowsCopilot'; Remove=$true },
                @{ Path='HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot'; Name='TurnOffWindowsCopilot'; Remove=$true }
            )
        },
        @{
            Id='ai_clicktodo'; TitleAr='تعطيل Click to Do و Explorer AI Actions (24H2/25H2)'; TitleEn='Disable Click to Do & Explorer AI Actions (24H2/25H2)'
            DescAr='يوقف تحليل النصوص والصور الفوري على الشاشة وقائمة إجراءات الذكاء الاصطناعي في المستكشف.'
            DescEn='Disables Click to Do overlay analysis and File Explorer AI context actions.'
            Check=@{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name='DisableClickToDo'; OffVal=1 }
            DisableOps=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name='DisableClickToDo'; Val=1; Type='DWord' },
                @{ Path='HKCU:\Software\Policies\Microsoft\Windows\WindowsAI'; Name='DisableClickToDo'; Val=1; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name='DisableAIActions'; Val=1; Type='DWord' }
            )
            RestoreOps=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name='DisableClickToDo'; Remove=$true },
                @{ Path='HKCU:\Software\Policies\Microsoft\Windows\WindowsAI'; Name='DisableClickToDo'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name='DisableAIActions'; Remove=$true }
            )
        },
        @{
            Id='ai_paint'; TitleAr='تعطيل ذكاء الرسام Paint (Cocreator + Generative Fill)'; TitleEn='Disable Paint AI (Cocreator & Generative Fill)'
            DescAr='يعيد برنامج الرسام خفيفاً وسريعاً بدون ميزات التوليد السحابي.'
            DescEn='Disables Paint Cocreator, Generative Fill, and Image Creator via policy.'
            Check=@{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\Paint'; Name='DisableCocreator'; OffVal=1 }
            DisableOps=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\Paint'; Name='DisableCocreator'; Val=1; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\Paint'; Name='DisableGenerativeFill'; Val=1; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\Paint'; Name='DisableImageCreator'; Val=1; Type='DWord' }
            )
            RestoreOps=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\Paint'; Name='DisableCocreator'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\Paint'; Name='DisableGenerativeFill'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\Paint'; Name='DisableImageCreator'; Remove=$true }
            )
        },
        @{
            Id='ai_notepad'; TitleAr='تعطيل ميزات الذكاء الاصطناعي في المفكرة (Notepad AI)'; TitleEn='Disable Notepad Rewrite / AI Features'
            DescAr='يزيل أدوات الكتابة بالذكاء الاصطناعي من Notepad لإبقائه فورياً.'
            DescEn='Sets DisableAIFeatures=1 under WindowsNotepad policy.'
            Check=@{ Path='HKLM:\SOFTWARE\Policies\WindowsNotepad'; Name='DisableAIFeatures'; OffVal=1 }
            DisableOps=@( @{ Path='HKLM:\SOFTWARE\Policies\WindowsNotepad'; Name='DisableAIFeatures'; Val=1; Type='DWord' } )
            RestoreOps=@( @{ Path='HKLM:\SOFTWARE\Policies\WindowsNotepad'; Name='DisableAIFeatures'; Remove=$true } )
        },
        @{
            Id='ai_edge'; TitleAr='تعطيل Copilot و Sidebar داخل Microsoft Edge'; TitleEn='Disable Edge Copilot Button & Hubs Sidebar'
            DescAr='يوقف الشريط الجانبي وزر Copilot ومساعد التسوق داخل Edge.'
            DescEn='Disables Edge HubsSidebarEnabled and CopilotCDPPageContext.'
            Check=@{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name='HubsSidebarEnabled'; OffVal=0 }
            DisableOps=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name='HubsSidebarEnabled'; Val=0; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name='CopilotCDPPageContext'; Val=0; Type='DWord' }
            )
            RestoreOps=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name='HubsSidebarEnabled'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name='CopilotCDPPageContext'; Remove=$true }
            )
        }
    )
}

function Get-WPWin11AiStatus {
    $hw = Get-WPStaticHardwareProfile
    $items = @()
    $neutralized = 0
    foreach ($p in (Get-WPWin11AiPolicies)) {
        $cur = Get-WPRegValue $p.Check.Path $p.Check.Name $null
        $isOff = (Test-WPRegValMatch -Current $cur -Expected $p.Check.OffVal)
        if ($isOff) { $neutralized++ }
        $items += [PSCustomObject]@{
            Id = $p.Id; TitleAr = $p.TitleAr; TitleEn = $p.TitleEn; DescAr = $p.DescAr; DescEn = $p.DescEn
            Neutralized = $isOff; PolicyPath = "$($p.Check.Path)\$($p.Check.Name)"
        }
    }
    return [PSCustomObject]@{
        OSBuild          = $hw.OSBuild
        IsWin11_24H2Plus = $hw.Traits.IsWin11_24H2Plus
        NeutralizedCount = $neutralized
        TotalCount       = $items.Count
        Items            = $items
    }
}

function Set-WPWin11AiPolicy {
    param([string]$Id = 'all', [bool]$Disable = $true, [switch]$DryRun)
    Ensure-WPAutoBaseline -DryRun:$DryRun
    $all = Get-WPWin11AiPolicies
    $targets = if ($Id -eq 'all') { $all } else { @($all | Where-Object { $_.Id -eq $Id }) }
    if ($targets.Count -eq 0) { return [PSCustomObject]@{ OK = $false; Message = "Unknown AI policy id: $Id" } }

    if ($DryRun) {
        return [PSCustomObject]@{ OK = $true; Count = $targets.Count; Message = "DryRun: Would $(if($Disable){'neutralize'}else{'restore'}) $($targets.Count) Win11 AI/Recall policy group(s)." }
    }
    try {
        foreach ($p in $targets) {
            $ops = if ($Disable) { $p.DisableOps } else { $p.RestoreOps }
            foreach ($op in $ops) {
                if ($op.ContainsKey('Remove') -and $op.Remove) { Remove-WPRegProp -Path $op.Path -Name $op.Name }
                else { Set-WPRegProp -Path $op.Path -Name $op.Name -Value $op.Val -Type $op.Type }
            }
        }
        [void](Add-WPJournalEntry -Kind 'AiPolicy' -Target $Id -Action $(if($Disable){'Neutralize'}else{'Restore'}) -BeforeValue '' -AfterValue "$($targets.Count) policies" -Status 'OK' -Verified $true)
        return [PSCustomObject]@{ OK = $true; Count = $targets.Count; Message = "$(if($Disable){'Neutralized'}else{'Restored'}) $($targets.Count) Windows 11 AI/Recall policy group(s)." }
    } catch { return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message } }
}

# ==============================================================================
# 2. NVMe / SATA SMART DISK HEALTH & WEAR INSPECTOR (USB/RAID HONEST GUARD)
# ==============================================================================
function Get-WPSmartDiskHealth {
    $drives = @()
    $predictFail = @{}
    try {
        foreach ($fp in @(Get-WPCim 'MSStorageDriver_FailurePredictStatus' -Namespace 'root\wmi')) {
            if ($fp.InstanceName) { $predictFail[$fp.InstanceName.ToLower()] = [bool]$fp.PredictFailure }
        }
    } catch { }

    try {
        foreach ($d in @(Get-PhysicalDisk -ErrorAction Stop)) {
            $bus = "$($d.BusType)"
            $rel = $null
            $smartBlocked = $false
            $smartNote = ''
            if ($bus -match '(?i)USB|RAID|SAS|Storage Spaces') {
                $smartBlocked = $true
                $smartNote = "SMART passthrough may be blocked by $bus controller/bridge."
            }
            try { $rel = Get-StorageReliabilityCounter -PhysicalDisk $d -ErrorAction Stop } catch { $smartBlocked = $true }
            $temp   = if ($rel -and $null -ne $rel.Temperature -and $rel.Temperature -gt 0) { [int]$rel.Temperature } else { $null }
            $tempMx = if ($rel -and $null -ne $rel.TemperatureMax -and $rel.TemperatureMax -gt 0) { [int]$rel.TemperatureMax } else { $null }
            $wear   = if ($rel -and $null -ne $rel.Wear) { [int]$rel.Wear } else { $null }
            $poh    = if ($rel -and $null -ne $rel.PowerOnHours) { [int64]$rel.PowerOnHours } else { $null }
            $rErr   = if ($rel -and $null -ne $rel.ReadErrorsUncorrected) { [int64]$rel.ReadErrorsUncorrected } else { 0 }
            $wErr   = if ($rel -and $null -ne $rel.WriteErrorsUncorrected) { [int64]$rel.WriteErrorsUncorrected } else { 0 }
            $rLat   = if ($rel -and $null -ne $rel.ReadLatencyMax) { [int64]$rel.ReadLatencyMax } else { $null }
            $wLat   = if ($rel -and $null -ne $rel.WriteLatencyMax) { [int64]$rel.WriteLatencyMax } else { $null }

            if ($null -eq $temp -and $null -eq $wear -and $null -eq $poh) {
                $smartBlocked = $true
                if (-not $smartNote) { $smartNote = 'SMART reliability counters unavailable (USB bridge, Intel VMD/RAID, or non-Admin).' }
            }

            $lifeRemaining = if ($null -ne $wear) { [math]::Max(0, 100 - $wear) } else { $null }
            $status = 'Healthy'
            if ("$($d.HealthStatus)" -ne 'Healthy' -or $rErr -gt 0 -or $wErr -gt 0 -or ($null -ne $wear -and $wear -ge 85)) { $status = 'Critical' }
            elseif (($null -ne $temp -and $temp -ge 65) -or ($null -ne $wear -and $wear -ge 60)) { $status = 'Warn' }
            elseif ($smartBlocked) { $status = 'Limited' }

            $drives += [PSCustomObject]@{
                DeviceId      = "$($d.DeviceId)"
                Model         = "$($d.FriendlyName)".Trim()
                MediaType     = "$($d.MediaType)"
                BusType       = $bus
                SizeGB        = [math]::Round($d.Size / 1GB, 1)
                HealthStatus  = "$($d.HealthStatus)"
                Status        = $status
                TempC         = $temp
                TempMaxC      = $tempMx
                WearPct       = $wear
                LifeLeftPct   = $lifeRemaining
                PowerOnHours  = $poh
                ReadErrors    = $rErr
                WriteErrors   = $wErr
                ReadLatMaxMs  = $rLat
                WriteLatMaxMs = $wLat
                SmartBlocked  = $smartBlocked
                Note          = $smartNote
            }
        }
    } catch { }
    return [PSCustomObject]@{ Drives = $drives; Count = $drives.Count }
}

# ==============================================================================
# 3. MYTH & MISCONFIG DETOX SCANNER (DETECTS & FIXES HARMFUL INTERNET TWEAKS!)
# ==============================================================================
function Get-WPMythDetoxAudit {
    $hw = Get-WPStaticHardwareProfile
    $issues = New-Object System.Collections.ArrayList

    # 1. Check BCD for forced useplatformclock or disabledynamictick
    $bcdTxt = ''
    try { $bcdTxt = (& bcdedit.exe /enum '{current}' 2>$null | Out-String) } catch { }
    if ($bcdTxt -match '(?im)^\s*useplatformclock\s+Yes') {
        [void]$issues.Add([PSCustomObject]@{
            Id='detox_hpet'; Severity='High'; Fixable=$true
            TitleAr='تم رصد إجبار مؤقت HPET (useplatformclock = Yes)'
            TitleEn='Forced Legacy HPET Timer Detected (bcdedit useplatformclock=Yes)'
            ImpactAr='يسبب ارتفاع DPC Latency وتقطيع الإطارات في Windows 10/11 الحديثة.'
            ImpactEn='Degrades frame pacing & increases DPC latency vs modern invariant TSC.'
        })
    }
    if ($hw.Traits.IsLaptop -and $bcdTxt -match '(?im)^\s*disabledynamictick\s+Yes') {
        [void]$issues.Add([PSCustomObject]@{
            Id='detox_dyntick'; Severity='Warn'; Fixable=$true
            TitleAr='تم رصد disabledynamictick = Yes على لابتوب'
            TitleEn='disabledynamictick=Yes Active on Laptop'
            ImpactAr='يمنع المعالج من دخول حالات توفير الطاقة C-States ويستنزف البطارية 20-40%.'
            ImpactEn='Prevents deep CPU C-states, draining laptop battery 20-40% faster & raising heat.'
        })
    }
    if ($bcdTxt -match '(?im)^\s*numproc\s+\d+') {
        [void]$issues.Add([PSCustomObject]@{
            Id='detox_numproc'; Severity='Critical'; Fixable=$true
            TitleAr='تم رصد تقييد أنوية المعالج في msconfig (numproc مفعّل!)'
            TitleEn='msconfig CPU Core Cap Detected (numproc active!)'
            ImpactAr='خرافة "فتح كل الأنوية" في msconfig تقفل عدد الأنوية فعلياً وتبطئ الجهاز!'
            ImpactEn='The msconfig "Number of Processors" myth actually CAPS CPU cores on upgrade/boot!'
        })
    }

    # 2. Memory Management myths (LargeSystemCache=1, ClearPageFileAtShutdown=1, DisablePagingExecutive=1 on <16GB, Pagefile=0)
    $mmKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'
    if ((Get-WPRegValue $mmKey 'LargeSystemCache' 0) -eq 1) {
        [void]$issues.Add([PSCustomObject]@{
            Id='detox_largesyscache'; Severity='High'; Fixable=$true
            TitleAr='خرافة LargeSystemCache = 1 مفعّلة (تخنق الرام في الألعاب)'
            TitleEn='LargeSystemCache=1 Myth Detected (Starves Games/Apps of RAM)'
            ImpactAr='مخصصة لسيرفرات الملفات فقط وتستهلك الذاكرة الفيزيائية بلا فائدة.'
            ImpactEn='Designed for Windows file servers; steals RAM from desktop apps & games.'
        })
    }
    if ((Get-WPRegValue $mmKey 'ClearPageFileAtShutdown' 0) -eq 1) {
        [void]$issues.Add([PSCustomObject]@{
            Id='detox_clearpf'; Severity='Warn'; Fixable=$true
            TitleAr='خرافة ClearPageFileAtShutdown = 1 مفعّلة (تؤخر الإغلاق 20+ ثانية)'
            TitleEn='ClearPageFileAtShutdown=1 Active (Adds 15-30s Shutdown Delay)'
            ImpactAr='لا تعطي أي أداء إضافي وتجعل إغلاق الجهاز بطيئاً جداً.'
            ImpactEn='Zero performance benefit while forcing multi-GB zeroing on every shutdown.'
        })
    }
    if (-not $hw.Traits.IsHighRAM -and (Get-WPRegValue $mmKey 'DisablePagingExecutive' 0) -eq 1) {
        [void]$issues.Add([PSCustomObject]@{
            Id='detox_pagingexec'; Severity='High'; Fixable=$true
            TitleAr='DisablePagingExecutive = 1 مفعّل على رام أقل من 16GB!'
            TitleEn='DisablePagingExecutive=1 Active on <16GB RAM!'
            ImpactAr='يحجز الرام للنواة ويزيد خطر نفاد الذاكرة وتجمد المتصفح والألعاب.'
            ImpactEn='Locks kernel drivers into scarce RAM, increasing OOM crash risk.'
        })
    }
    $pfVal = Get-WPRegValue $mmKey 'PagingFiles' $null
    $pfEmpty = ($null -ne $pfVal -and @($pfVal | Where-Object { "$_" -ne '' }).Count -eq 0)
    if ($pfEmpty) {
        [void]$issues.Add([PSCustomObject]@{
            Id='detox_pagefile'; Severity='Critical'; Fixable=$true
            TitleAr='ملف الترحيل Pagefile معطّل بالكامل (خطر تعطل الألعاب OOM!)'
            TitleEn='Windows Pagefile Is Completely Disabled (Crash Hazard!)'
            ImpactAr='تعطيل Pagefile يسبب خروج الألعاب المفاجئ حتى على أجهزة 32GB رام.'
            ImpactEn='Windows commit-charge accounting requires a pagefile; disabling causes random CTDs.'
        })
    }

    # 3. Network stack myths (TCP Auto-Tuning disabled or RSS disabled!)
    $tcpOut = ''
    try { $tcpOut = (& netsh.exe int tcp show global 2>$null | Out-String) } catch { }
    if ($tcpOut -match '(?i)Receive Window Auto-Tuning Level\s*:\s*disabled') {
        [void]$issues.Add([PSCustomObject]@{
            Id='detox_autotuning'; Severity='High'; Fixable=$true
            TitleAr='خرافة تعطيل TCP Auto-Tuning (تخنق سرعة الإنترنت والفايبر!)'
            TitleEn='TCP Window Auto-Tuning Is DISABLED (Cripples Gigabit/Fiber Speeds!)'
            ImpactAr='تعطيل Auto-Tuning يخفض سرعة التحميل بنسبة 50-80%!'
            ImpactEn='Disabling TCP Auto-Tuning bottlenecks WAN download throughput by 50-80%.'
        })
    }
    if ($tcpOut -match '(?i)Receive-Side Scaling State\s*:\s*disabled') {
        [void]$issues.Add([PSCustomObject]@{
            Id='detox_rss'; Severity='High'; Fixable=$true
            TitleAr='Receive-Side Scaling (RSS) معطّل (ضغط شبكة على نواة واحدة!)'
            TitleEn='Network RSS Is DISABLED (Bottlenecks Core 0 & Raises DPC Latency!)'
            ImpactAr='تعطيل RSS يجبر نواة واحدة فقط على معالجة كل حزم الإنترنت.'
            ImpactEn='Disabling RSS forces all network packets onto CPU Core 0, causing DPC spikes.'
        })
    }

    # 4. Vanguard Anti-Cheat + HVCI Disabled conflict check!
    $hvci = Get-WPRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' 'Enabled' 1
    if ($hw.Traits.HasVanguard -and $hvci -eq 0) {
        [void]$issues.Add([PSCustomObject]@{
            Id='detox_vanguard_hvci'; Severity='High'; Fixable=$true
            TitleAr='تعارض Riot Vanguard: عزل النواة HVCI معطّل (خطأ VAN: RESTRICTION)'
            TitleEn='Riot Vanguard Conflict: Memory Integrity (HVCI) Is Disabled'
            ImpactAr='تم رصد Riot Vanguard (Valorant/LoL) — تعطيل HVCI قد يمنع تشغيل اللعبة!'
            ImpactEn='Riot Vanguard detected — disabled HVCI can trigger VAN: RESTRICTION blocks.'
        })
    }

    return [PSCustomObject]@{
        Clean  = ($issues.Count -eq 0)
        Count  = $issues.Count
        Issues = @($issues.ToArray())
    }
}

function Invoke-WPMythDetoxFix {
    param([Parameter(Mandatory = $true)][string]$Id, [switch]$DryRun)
    Ensure-WPAutoBaseline -DryRun:$DryRun
    if ($DryRun) {
        return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would fix harmful tweak/misconfig '$Id' back to optimal modern Windows defaults." }
    }
    try {
        $mmKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'
        switch ($Id) {
            'detox_hpet'          { & bcdedit.exe /deletevalue useplatformclock 2>$null | Out-Null }
            'detox_dyntick'       { & bcdedit.exe /deletevalue disabledynamictick 2>$null | Out-Null }
            'detox_numproc'       { & bcdedit.exe /deletevalue numproc 2>$null | Out-Null }
            'detox_largesyscache' { Set-WPRegProp $mmKey 'LargeSystemCache' 0 'DWord' }
            'detox_clearpf'       { Set-WPRegProp $mmKey 'ClearPageFileAtShutdown' 0 'DWord' }
            'detox_pagingexec'    { Set-WPRegProp $mmKey 'DisablePagingExecutive' 0 'DWord' }
            'detox_pagefile'      { Set-WPRegProp $mmKey 'PagingFiles' @('?:\pagefile.sys') 'MultiString' }
            'detox_autotuning'    { & netsh.exe int tcp set global autotuninglevel=normal 2>$null | Out-Null }
            'detox_rss'           { & netsh.exe int tcp set global rss=enabled 2>$null | Out-Null }
            'detox_vanguard_hvci' { Set-WPRegProp 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' 'Enabled' 1 'DWord' }
            default               { return [PSCustomObject]@{ OK = $false; Message = "Unknown detox id: $Id" } }
        }
        [void](Add-WPJournalEntry -Kind 'Detox' -Target $Id -Action 'FixedMyth' -BeforeValue 'Misconfigured' -AfterValue 'OptimalDefault' -Status 'OK' -Verified $true)
        return [PSCustomObject]@{ OK = $true; Message = "Detox applied for '$Id' — restored optimal Windows default (restart recommended for BCD/kernel changes)." }
    } catch { return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message } }
}

# ==============================================================================
# 4. HIDDEN POWER PLAN UNLOCKER, HYBRID P/E-CORE TUNER & LIVE MODE SWITCHER
# ==============================================================================
function Get-WPHiddenPowerDefs {
    return @(
        @{
            Id='cpu_boost_mode'; Sub='54533251-82be-4824-96c1-47b60b740d00'; Set='be337238-0d82-4146-a960-4f3749d470c7'
            TitleAr='وضع التيربو للمعالج (CPU Boost Mode — يخفض حرارة اللابتوب 15°C!)'
            TitleEn='Processor Performance Boost Mode (Drops Laptop Temps 10-20°C!)'
            Options=@(@{Val=0;Label='Disabled (Cool/Quiet)'}, @{Val=1;Label='Enabled'}, @{Val=2;Label='Aggressive (Max FPS)'}, @{Val=4;Label='Efficient Aggressive'})
        },
        @{
            Id='core_parking_min'; Sub='54533251-82be-4824-96c1-47b60b740d00'; Set='0cca53ea-bea4-43ea-8fd4-2e6da4e573e6'
            TitleAr='الحد الأدنى للأنوية النشطة (Core Parking Min %)'
            TitleEn='Processor Core Parking Minimum Cores (%)'
            Options=@(@{Val=10;Label='10% (Battery)'}, @{Val=50;Label='50% (Balanced)'}, @{Val=100;Label='100% (No Parking / Gaming)'})
        },
        @{
            Id='hybrid_short_policy'; Sub='54533251-82be-4824-96c1-47b60b740d00'; Set='bae08b81-2d5e-4688-ad6a-13243356654b'
            TitleAr='توجيه الخيوط السريعة في المعالجات الهجينة (Hybrid P-Core / E-Core)'
            TitleEn='Hybrid CPU Short-Thread Scheduling Policy (P-Core vs E-Core)'
            Options=@(@{Val=0;Label='All Processors'}, @{Val=2;Label='Prefer Performant (P-Cores)'}, @{Val=4;Label='Prefer Efficient (E-Cores)'}, @{Val=5;Label='Auto (OS Director)'})
        },
        @{
            Id='nvme_idle_timeout'; Sub='0012ee47-9041-4b5d-9b77-535fba8b1442'; Set='d639518a-e56d-4345-8af2-b9f32fb26109'
            TitleAr='مهلة خمول قرص NVMe الرئيسي (ms — يمنع تقطيع NVMe)'
            TitleEn='Primary NVMe Idle Timeout (ms — Fixes NVMe Wake Stutters)'
            Options=@(@{Val=0;Label='0ms (Instant / Desktop)'}, @{Val=100;Label='100ms (Balanced)'}, @{Val=500;Label='500ms (Power Save)'})
        },
        @{
            Id='pcie_aspm'; Sub='501a4d13-42af-4429-9fd1-a8218c268e20'; Set='ee12f906-d277-404b-b6da-e5fa1a576df5'
            TitleAr='إدارة طاقة منافذ PCIe (Link State ASPM)'
            TitleEn='PCI Express Link State Power Management (ASPM)'
            Options=@(@{Val=0;Label='Off (Max Perf / Desktop)'}, @{Val=1;Label='Moderate Power Savings'}, @{Val=2;Label='Maximum Power Savings (Laptop)'})
        },
        @{
            Id='usb_suspend'; Sub='2a737441-1930-4402-8d77-b2bebba308a3'; Set='48e6b7a6-50f5-4782-a5d4-53bb8f07e226'
            TitleAr='التعليق الانتقائي لمنافذ USB (USB Selective Suspend)'
            TitleEn='USB Selective Suspend Setting (Fixes Mouse/Audio Drops)'
            Options=@(@{Val=0;Label='Disabled (Zero USB Drops)'}, @{Val=1;Label='Enabled (Battery Save)'})
        }
    )
}

function Get-WPHiddenPowerSettings {
    $items = @()
    foreach ($d in (Get-WPHiddenPowerDefs)) {
        $ac = $null; $dc = $null
        try {
            $out = (& powercfg.exe /query SCHEME_CURRENT $d.Sub $d.Set 2>$null | Out-String)
            if ($out -match '(?im)AC.*0x([0-9a-fA-F]+)') { $ac = [Convert]::ToInt32($Matches[1], 16) }
            if ($out -match '(?im)DC.*0x([0-9a-fA-F]+)') { $dc = [Convert]::ToInt32($Matches[1], 16) }
        } catch { }
        $items += [PSCustomObject]@{
            Id = $d.Id; TitleAr = $d.TitleAr; TitleEn = $d.TitleEn
            CurrentAC = $ac; CurrentDC = $dc; Options = $d.Options
        }
    }
    $liveMode = 'Default'
    $lmPath = Join-Path $script:WPVaultRoot 'livemode.json'
    if (Test-Path -LiteralPath $lmPath -ErrorAction SilentlyContinue) {
        try { $liveMode = ([System.IO.File]::ReadAllText($lmPath, [System.Text.Encoding]::UTF8) | ConvertFrom-Json).ActiveMode } catch { }
    }
    return [PSCustomObject]@{ ActiveLiveMode = $liveMode; Settings = $items }
}

function Set-WPHiddenPowerSetting {
    param([Parameter(Mandatory = $true)][string]$Id, $AcValue = $null, $DcValue = $null, [switch]$DryRun)
    $def = Get-WPHiddenPowerDefs | Where-Object { $_.Id -eq $Id } | Select-Object -First 1
    if (-not $def) { return [PSCustomObject]@{ OK = $false; Message = "Unknown hidden power setting: $Id" } }
    if ($DryRun) {
        return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would unhide '$Id' and apply AC=$AcValue / DC=$DcValue on SCHEME_CURRENT." }
    }
    try {
        & powercfg.exe /attributes $def.Sub $def.Set -ATTRIB_HIDE 2>$null | Out-Null
        if ($null -ne $AcValue) { & powercfg.exe /setacvalueindex SCHEME_CURRENT $def.Sub $def.Set ([int]$AcValue) 2>$null | Out-Null }
        if ($null -ne $DcValue) { & powercfg.exe /setdcvalueindex SCHEME_CURRENT $def.Sub $def.Set ([int]$DcValue) 2>$null | Out-Null }
        & powercfg.exe /setactive SCHEME_CURRENT 2>$null | Out-Null
        [void](Add-WPJournalEntry -Kind 'Power' -Target $Id -Action "AC=$AcValue,DC=$DcValue" -BeforeValue '' -AfterValue 'AppliedLive' -Status 'OK' -Verified $true)
        return [PSCustomObject]@{ OK = $true; Message = "Applied hidden power setting '$Id' (AC=$AcValue, DC=$DcValue) live without reboot!" }
    } catch { return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message } }
}

function Set-WPLiveModeProfile {
    param([ValidateSet('Gaming','Work','Battery','UltraQuiet','Revert')][string]$Mode, [switch]$DryRun)
    $lmPath = Join-Path $script:WPVaultRoot 'livemode.json'
    if ($DryRun) {
        return [PSCustomObject]@{ OK = $true; Mode = $Mode; Message = "DryRun: Would switch Live Profile to '$Mode' (instant power/boost/core-parking bundle)." }
    }
    try {
        $prevGuid = ''
        $ap = (& powercfg.exe /getactivescheme 2>$null | Out-String)
        if ($ap -match '([0-9a-fA-F\-]{36})') { $prevGuid = $Matches[1] }

        if ($Mode -eq 'Revert') {
            if (Test-Path -LiteralPath $lmPath) {
                $saved = [System.IO.File]::ReadAllText($lmPath, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
                if ($saved.PrevGuid -match '^[0-9a-fA-F\-]{36}$') { & powercfg.exe /setactive $saved.PrevGuid 2>$null | Out-Null }
            }
            Set-WPHiddenPowerSetting -Id 'cpu_boost_mode' -AcValue 2 -DcValue 4 | Out-Null
            Set-WPHiddenPowerSetting -Id 'core_parking_min' -AcValue 50 -DcValue 10 | Out-Null
            Write-WPUtf8 -Path $lmPath -Content (@{ ActiveMode='Default'; PrevGuid=$prevGuid } | ConvertTo-Json -Compress)
            return [PSCustomObject]@{ OK = $true; Mode = 'Default'; Message = 'Reverted Live Profile back to previous Windows defaults.' }
        }

        if (-not (Test-Path -LiteralPath $lmPath)) {
            Write-WPUtf8 -Path $lmPath -Content (@{ ActiveMode=$Mode; PrevGuid=$prevGuid } | ConvertTo-Json -Compress)
        }
        switch ($Mode) {
            'Gaming' {
                Set-WPHiddenPowerSetting -Id 'cpu_boost_mode' -AcValue 2 -DcValue 2 | Out-Null
                Set-WPHiddenPowerSetting -Id 'core_parking_min' -AcValue 100 -DcValue 100 | Out-Null
                Set-WPHiddenPowerSetting -Id 'usb_suspend' -AcValue 0 -DcValue 0 | Out-Null
                [void](Invoke-WPStandbyPurge)
            }
            'Work' {
                Set-WPHiddenPowerSetting -Id 'cpu_boost_mode' -AcValue 4 -DcValue 4 | Out-Null
                Set-WPHiddenPowerSetting -Id 'core_parking_min' -AcValue 50 -DcValue 25 | Out-Null
            }
            'Battery' {
                Set-WPHiddenPowerSetting -Id 'cpu_boost_mode' -AcValue 4 -DcValue 0 | Out-Null
                Set-WPHiddenPowerSetting -Id 'core_parking_min' -AcValue 25 -DcValue 10 | Out-Null
                Set-WPHiddenPowerSetting -Id 'pcie_aspm' -AcValue 1 -DcValue 2 | Out-Null
                Set-WPHiddenPowerSetting -Id 'usb_suspend' -AcValue 1 -DcValue 1 | Out-Null
            }
            'UltraQuiet' {
                Set-WPHiddenPowerSetting -Id 'cpu_boost_mode' -AcValue 0 -DcValue 0 | Out-Null
                Set-WPHiddenPowerSetting -Id 'core_parking_min' -AcValue 10 -DcValue 10 | Out-Null
                & powercfg.exe /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR SYSCOOLPOL 0 2>$null | Out-Null
                & powercfg.exe /setactive SCHEME_CURRENT 2>$null | Out-Null
            }
        }
        Write-WPUtf8 -Path $lmPath -Content (@{ ActiveMode=$Mode; PrevGuid=$prevGuid } | ConvertTo-Json -Compress)
        [void](Add-WPJournalEntry -Kind 'LiveProfile' -Target $Mode -Action 'Switch' -BeforeValue '' -AfterValue $Mode -Status 'OK' -Verified $true)
        return [PSCustomObject]@{ OK = $true; Mode = $Mode; Message = "Live Profile switched to '$Mode' immediately!" }
    } catch { return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message } }
}

# ==============================================================================
# 5. AUTORUNS-LITE PERSISTENCE & THREAT HUNTER (MITRE ATT&CK MAPPED)
# ==============================================================================
function Get-WPAutorunsLite {
    $items = New-Object System.Collections.ArrayList

    # A) WMI Event Subscriptions (T1546.003)
    try {
        foreach ($c in @(Get-WPCim '__EventConsumer' -Namespace 'root\subscription')) {
            $cmd = if ($c.PSObject.Properties['CommandLineTemplate']) { "$($c.CommandLineTemplate)" } elseif ($c.PSObject.Properties['ScriptText']) { '[ActiveScript]' } else { "$($c.CimClass.CimClassName)" }
            [void]$items.Add([PSCustomObject]@{ Category='WMI-Subscription'; Mitre='T1546.003'; Name="$($c.Name)"; Target=$cmd; Risk='High'; Signed='N/A' })
        }
    } catch { }

    # B) IFEO Debugger / GlobalFlag Hijacks (T1546.012)
    $ifeoBase = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'
    if (Test-Path -LiteralPath $ifeoBase -ErrorAction SilentlyContinue) {
        foreach ($sub in @(Get-ChildItem -LiteralPath $ifeoBase -ErrorAction SilentlyContinue)) {
            $dbg = Get-WPRegValue $sub.PSPath 'Debugger' $null
            if ($dbg -and "$dbg" -notmatch '(?i)vsjitdebugger|ntsd') {
                [void]$items.Add([PSCustomObject]@{ Category='IFEO-Debugger'; Mitre='T1546.012'; Name=$sub.PSChildName; Target="$dbg"; Risk='High'; Signed='Check' })
            }
        }
    }

    # C) Winlogon Shell / Userinit Anomalies (T1547.004)
    $wlKey = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
    $sh = "$(Get-WPRegValue $wlKey 'Shell' 'explorer.exe')".Trim()
    $ui = "$(Get-WPRegValue $wlKey 'Userinit' 'C:\Windows\system32\userinit.exe,')".Trim()
    if ($sh -and $sh -ine 'explorer.exe') {
        [void]$items.Add([PSCustomObject]@{ Category='Winlogon'; Mitre='T1547.004'; Name='Shell'; Target=$sh; Risk='High'; Signed='Alert' })
    }
    if ($ui -and $ui -notmatch '(?i)^[A-Z]:\\windows\\system32\\userinit\.exe,?$') {
        [void]$items.Add([PSCustomObject]@{ Category='Winlogon'; Mitre='T1547.004'; Name='Userinit'; Target=$ui; Risk='High'; Signed='Alert' })
    }

    # D) Suspicious Scheduled Tasks (powershell/mshta/wscript/AppData/Temp)
    try {
        foreach ($t in @(Get-ScheduledTask -ErrorAction Stop | Where-Object { $_.State -ne 'Disabled' -and $_.TaskPath -notlike '\Microsoft\Windows\*' })) {
            if (-not $t.Actions -or $t.Actions.Count -eq 0) { continue }
            $a0 = $t.Actions[0]
            if (-not $a0.PSObject.Properties['Execute']) { continue }
            $exec = "$($a0.Execute) $(if($a0.PSObject.Properties['Arguments']){$a0.Arguments})".Trim()
            if ($exec -match '(?i)powershell|pwsh|mshta|wscript|cscript|rundll32|regsvr32|\\AppData\\|\\Temp\\|\\Users\\Public\\') {
                $risk = if ($exec -match '(?i)-enc|-encodedcommand|mshta|\\Temp\\|\\Users\\Public\\') { 'High' } else { 'Info' }
                [void]$items.Add([PSCustomObject]@{ Category='ScheduledTask'; Mitre='T1053.005'; Name="$($t.TaskPath)$($t.TaskName)"; Target=$exec; Risk=$risk; Signed='Task' })
            }
        }
    } catch { }

    # E) Offline Browser Extensions Audit (Chrome/Edge/Brave + GPO ExtensionInstallForcelist)
    $browserExtDirs = @(
        @{ Browser='Chrome'; Dir=(Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data\Default\Extensions') },
        @{ Browser='Edge';   Dir=(Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\User Data\Default\Extensions') },
        @{ Browser='Brave';  Dir=(Join-Path $env:LOCALAPPDATA 'BraveSoftware\Brave-Browser\User Data\Default\Extensions') }
    )
    foreach ($be in $browserExtDirs) {
        if (-not (Test-Path -LiteralPath $be.Dir -ErrorAction SilentlyContinue)) { continue }
        foreach ($extId in @(Get-ChildItem -LiteralPath $be.Dir -Directory -ErrorAction SilentlyContinue | Select-Object -First 25)) {
            $verDir = Get-ChildItem -LiteralPath $extId.FullName -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
            if (-not $verDir) { continue }
            $mf = Join-Path $verDir.FullName 'manifest.json'
            if (-not (Test-Path -LiteralPath $mf)) { continue }
            try {
                $mo = [System.IO.File]::ReadAllText($mf, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
                $nm = if ($mo.PSObject.Properties['name'] -and "$($mo.name)" -notmatch '^__MSG_') { "$($mo.name)" } else { $extId.Name }
                $upd = if ($mo.PSObject.Properties['update_url']) { "$($mo.update_url)" } else { '' }
                $nonStore = ($upd -and $upd -notmatch '(?i)google\.com|microsoft\.com|edge\.microsoft\.com|brave\.com')
                [void]$items.Add([PSCustomObject]@{
                    Category="BrowserExt-$($be.Browser)"; Mitre='T1176'; Name=$nm; Target="$($extId.Name)$(if($upd){" ($upd)"})"
                    Risk=$(if($nonStore){'High'}else{'Info'}); Signed=$(if($nonStore){'Non-Store'}else{'Store'})
                })
            } catch { }
        }
    }

    $arr = @($items.ToArray() | Sort-Object @{ Expression = { if ($_.Risk -eq 'High') { 0 } else { 1 } } }, Category, Name)
    return [PSCustomObject]@{ HighRiskCount = @($arr | Where-Object { $_.Risk -eq 'High' }).Count; TotalCount = $arr.Count; Items = $arr }
}

function Disable-WPAutorunItem {
    param([string]$Category, [string]$Target, [switch]$DryRun)
    if ((Get-Command Test-DFIRProtectedTarget -ErrorAction SilentlyContinue) -and (Test-DFIRProtectedTarget -TargetName $Target)) {
        return [PSCustomObject]@{ OK = $false; Message = "Blocked by Protected Boot Allowlist: '$Target'." }
    }
    if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would safely disable/quarantine [$Category] '$Target'." } }
    Ensure-WPAutoBaseline -DryRun:$DryRun
    try {
        if ($Category -eq 'IFEO-Debugger') {
            if ($Target -notmatch '^[A-Za-z0-9_\-\.]+$') { return [PSCustomObject]@{ OK = $false; Message = 'Invalid IFEO target.' } }
            Remove-WPRegProp -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\$Target" -Name 'Debugger'
            [void](Add-WPJournalEntry -Kind 'Security' -Target "IFEO:$Target" -Action 'RemoveDebugger' -BeforeValue 'Hijacked' -AfterValue 'Cleared' -Status 'OK' -Verified $true)
            return [PSCustomObject]@{ OK = $true; Message = "Removed IFEO Debugger hijack from '$Target'." }
        } elseif ($Category -eq 'ScheduledTask') {
            $idx = $Target.LastIndexOf('\')
            $tp = if ($idx -ge 0) { $Target.Substring(0, $idx + 1) } else { '\' }
            $tn = if ($idx -ge 0) { $Target.Substring($idx + 1) } else { $Target }
            return (Set-WPScheduledTaskState -TaskPath $tp -TaskName $tn -Enable $false)
        }
        return [PSCustomObject]@{ OK = $false; Message = "Manual inspection recommended for category '$Category'." }
    } catch { return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message } }
}

# ==============================================================================
# 6. OS DRIFT GUARD & TIME-MACHINE DIFF ("WHAT CHANGED ON MY PC?")
# ==============================================================================
function Get-WPDriftDir {
    $d = Join-Path $script:WPVaultRoot 'drift'
    if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
    return $d
}

function Capture-WPSemanticState {
    $aiSt  = Get-WPWin11AiStatus
    $twk   = Get-WPTweaksState
    $hosts = Get-WPHostsStatus
    $svcs  = @{}
    foreach ($k in @(Get-ChildItem -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services' -ErrorAction SilentlyContinue)) {
        $p = Get-ItemProperty -LiteralPath $k.PSPath -ErrorAction SilentlyContinue
        if ($p -and $p.PSObject.Properties['Type'] -and $p.PSObject.Properties['Start'] -and (([int]$p.Type -band 0x30) -ne 0)) {
            $svcs[$k.PSChildName] = [int]$p.Start
        }
    }
    $apps = @()
    foreach ($up in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*')) {
        foreach ($it in @(Get-ItemProperty -Path $up -ErrorAction SilentlyContinue)) {
            if ($it.PSObject.Properties['DisplayName'] -and "$($it.DisplayName)".Trim()) { $apps += "$($it.DisplayName)".Trim() }
        }
    }
    $apps = @($apps | Select-Object -Unique | Sort-Object)
    $enabledTweaks = @($twk.Tweaks | Where-Object { $_.Enabled } | ForEach-Object { $_.Id } | Sort-Object)
    $neutralizedAi = @($aiSt.Items | Where-Object { $_.Neutralized } | ForEach-Object { $_.Id } | Sort-Object)

    return [PSCustomObject]@{
        CapturedAt     = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
        HostsShield    = $hosts.ShieldActive
        UpdateMode     = $twk.WindowsUpdateMode
        EnabledTweaks  = $enabledTweaks
        NeutralizedAi  = $neutralizedAi
        AppCount       = $apps.Count
        Apps           = $apps
        ServiceStarts  = $svcs
    }
}

function Get-WPDriftOverview {
    $dir = Get-WPDriftDir
    $snaps = @()
    foreach ($f in @(Get-ChildItem -LiteralPath $dir -Filter 'drift_*.json' -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 15)) {
        try {
            $o = [System.IO.File]::ReadAllText($f.FullName, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
            $snaps += [PSCustomObject]@{
                Id = $o.Id; Label = $o.Label; CapturedAt = $o.State.CapturedAt
                TweaksCount = @($o.State.EnabledTweaks).Count; AiCount = @($o.State.NeutralizedAi).Count; AppCount = $o.State.AppCount
            }
        } catch { }
    }
    return [PSCustomObject]@{ Snapshots = $snaps; Count = $snaps.Count }
}

function New-WPDriftSnapshot {
    param([string]$Label = 'Baseline', [switch]$DryRun)
    $safeLbl = ($Label -replace '[^A-Za-z0-9_\-]', '_'); if (-not $safeLbl) { $safeLbl = 'Baseline' }
    $id = "drift_$(Get-Date -Format 'yyyyMMdd_HHmmss')_$safeLbl"
    if ($DryRun) {
        return [PSCustomObject]@{ OK = $true; Id = $id; Message = "DryRun: Would capture semantic OS Drift baseline '$id' (Apps, Services, Tweaks, AI Policies, HOSTS)." }
    }
    $st = Capture-WPSemanticState
    $obj = [PSCustomObject]@{ Id = $id; Label = $safeLbl; State = $st }
    Write-WPUtf8 -Path (Join-Path (Get-WPDriftDir) "$id.json") -Content ($obj | ConvertTo-Json -Depth 6 -Compress)
    return [PSCustomObject]@{ OK = $true; Id = $id; Message = "Captured semantic OS Drift baseline '$id' ($($st.AppCount) apps, $(@($st.EnabledTweaks).Count) tweaks)." }
}

function Get-WPDriftDiff {
    param([string]$BaselineId = '')
    $dir = Get-WPDriftDir
    $file = $null
    if ($BaselineId -and $BaselineId -match '^drift_[A-Za-z0-9_\-]+$') {
        $cand = Join-Path $dir "$BaselineId.json"
        if (Test-Path -LiteralPath $cand) { $file = Get-Item -LiteralPath $cand }
    }
    if (-not $file) { $file = Get-ChildItem -LiteralPath $dir -Filter 'drift_*.json' -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1 }
    if (-not $file) {
        return [PSCustomObject]@{ OK = $true; HasBaseline = $false; Changes = @(); Message = 'Capture a Drift Baseline first to track Windows Update or app changes!' }
    }
    $base = ([System.IO.File]::ReadAllText($file.FullName, [System.Text.Encoding]::UTF8) | ConvertFrom-Json)
    $now  = Capture-WPSemanticState
    $changes = New-Object System.Collections.ArrayList

    # Drifted Tweaks (were ON in baseline, now OFF -> e.g. reset by Windows Update!)
    foreach ($tid in @($base.State.EnabledTweaks)) {
        if ($now.EnabledTweaks -notcontains $tid) {
            [void]$changes.Add([PSCustomObject]@{ Category='Tweak'; Type='Drifted'; Target=$tid; Detail='Was ENABLED in baseline, now reverted by OS/Update' })
        }
    }
    # Drifted AI Policies
    foreach ($aid in @($base.State.NeutralizedAi)) {
        if ($now.NeutralizedAi -notcontains $aid) {
            [void]$changes.Add([PSCustomObject]@{ Category='AiPolicy'; Type='Drifted'; Target=$aid; Detail='Was NEUTRALIZED in baseline, re-enabled by Windows Update!' })
        }
    }
    # Newly Installed / Removed Apps
    $baseApps = @($base.State.Apps)
    foreach ($a in @($now.Apps)) {
        if ($baseApps -notcontains $a) { [void]$changes.Add([PSCustomObject]@{ Category='App'; Type='Added'; Target=$a; Detail='Newly installed since baseline' }) }
    }
    foreach ($a in $baseApps) {
        if ($now.Apps -notcontains $a) { [void]$changes.Add([PSCustomObject]@{ Category='App'; Type='Removed'; Target=$a; Detail='Removed since baseline' }) }
    }
    # Hosts Shield drift
    if ($base.State.HostsShield -eq $true -and $now.HostsShield -eq $false) {
        [void]$changes.Add([PSCustomObject]@{ Category='HostsShield'; Type='Drifted'; Target='HostsShield'; Detail='HOSTS Telemetry Shield was cleared!' })
    }

    return [PSCustomObject]@{
        OK = $true; HasBaseline = $true; BaselineId = $base.Id; BaselineAt = $base.State.CapturedAt
        ChangeCount = $changes.Count; Changes = @($changes.ToArray() | Select-Object -First 60)
    }
}

function Invoke-WPHealDrift {
    param([string]$BaselineId = '', [switch]$DryRun)
    $diff = Get-WPDriftDiff -BaselineId $BaselineId
    if (-not $diff.HasBaseline) { return [PSCustomObject]@{ OK = $false; Message = 'No drift baseline found to heal from.' } }
    $drifted = @($diff.Changes | Where-Object { $_.Type -eq 'Drifted' })
    if ($drifted.Count -eq 0) { return [PSCustomObject]@{ OK = $true; Healed = 0; Message = 'Zero policy drift detected — your system still matches your baseline!' } }
    if ($DryRun) { return [PSCustomObject]@{ OK = $true; Healed = $drifted.Count; Message = "DryRun: Would re-apply $($drifted.Count) drifted setting(s) from baseline '$($diff.BaselineId)'." } }

    $ok = 0
    foreach ($c in $drifted) {
        switch ($c.Category) {
            'Tweak'       { if ((Set-WPTweakState -Id $c.Target -Enable $true).OK) { $ok++ } }
            'AiPolicy'    { if ((Set-WPWin11AiPolicy -Id $c.Target -Disable $true).OK) { $ok++ } }
            'HostsShield' { if ((Set-WPHostsShield -Enable $true).OK) { $ok++ } }
        }
    }
    return [PSCustomObject]@{ OK = $true; Healed = $ok; Message = "Healed $ok of $($drifted.Count) drifted setting(s) back to baseline '$($diff.BaselineId)'!" }
}

# ==============================================================================
# 7. GHOST / PHANTOM DISCONNECTED PnP DEVICE CLEANER
# ==============================================================================
function Get-WPGhostDevices {
    $safeClasses = @('USB','HIDClass','Monitor','MEDIA','Net','Bluetooth','Printer','Image','Ports','WPD')
    $ghosts = @()
    try {
        foreach ($d in @(Get-PnpDevice -ErrorAction Stop | Where-Object { $_.Status -eq 'Unknown' -and $safeClasses -contains $_.Class } | Select-Object -First 60)) {
            $ghosts += [PSCustomObject]@{
                Name = if ($d.FriendlyName) { $d.FriendlyName } else { $d.InstanceId }
                Class = $d.Class; InstanceId = $d.InstanceId
            }
        }
    } catch { }
    return [PSCustomObject]@{ Count = $ghosts.Count; Devices = $ghosts }
}

function Remove-WPGhostDevices {
    param([string[]]$InstanceIds = @(), [switch]$DryRun)
    $aud = Get-WPGhostDevices
    $targets = if ($InstanceIds -and $InstanceIds.Count -gt 0) { @($aud.Devices | Where-Object { $InstanceIds -contains $_.InstanceId }) } else { $aud.Devices }
    if ($targets.Count -eq 0) { return [PSCustomObject]@{ OK = $true; Removed = 0; Message = 'No disconnected ghost devices selected.' } }
    if ($DryRun) { return [PSCustomObject]@{ OK = $true; Removed = $targets.Count; Message = "DryRun: Would cleanly remove $($targets.Count) disconnected ghost device(s) via pnputil." } }
    $ok = 0
    foreach ($g in $targets) {
        try {
            $null = & pnputil.exe /remove-device "$($g.InstanceId)" 2>&1
            if ($LASTEXITCODE -eq 0) { $ok++ }
        } catch { }
    }
    [void](Add-WPJournalEntry -Kind 'Hardware' -Target 'GhostDevices' -Action 'Clean' -BeforeValue "$($targets.Count) ghosts" -AfterValue "Removed $ok" -Status 'OK' -Verified $true)
    return [PSCustomObject]@{ OK = $true; Removed = $ok; Message = "Cleaned $ok disconnected phantom device(s)." }
}

# ==============================================================================
# 8. DISPLAY EDID, HDR & TRUE REFRESH RATE INSPECTOR
# ==============================================================================
function Get-WPDisplayInspector {
    $displays = @()
    $edidNames = @()
    try {
        foreach ($m in @(Get-WPCim 'WmiMonitorID' -Namespace 'root\wmi')) {
            $mfg = ([System.Text.Encoding]::ASCII.GetString(@($m.ManufacturerName | Where-Object { $_ -gt 0 }))).Trim()
            $usr = ([System.Text.Encoding]::ASCII.GetString(@($m.UserFriendlyName | Where-Object { $_ -gt 0 }))).Trim()
            $yr  = if ($m.YearOfManufacture) { [int]$m.YearOfManufacture } else { 0 }
            $edidNames += [PSCustomObject]@{ Manufacturer = $mfg; Model = $(if($usr){$usr}else{'Generic Display'}); Year = $yr }
        }
    } catch { }

    $idx = 0
    foreach ($g in @(Get-WPCim 'Win32_VideoController')) {
        if (-not $g.CurrentHorizontalResolution) { continue }
        $hz = if ($g.CurrentRefreshRate) { [int]$g.CurrentRefreshRate } else { 60 }
        $maxHz = if ($g.MaxRefreshRate) { [int]$g.MaxRefreshRate } else { $hz }
        $ed = if ($idx -lt $edidNames.Count) { $edidNames[$idx] } else { $null }
        $subOpt = (($maxHz - $hz) -ge 15 -and $hz -le 65)
        $displays += [PSCustomObject]@{
            Adapter      = "$($g.Name)".Trim()
            PanelModel   = if ($ed) { "$($ed.Manufacturer) $($ed.Model)".Trim() } else { 'Primary Display' }
            Year         = if ($ed) { $ed.Year } else { 0 }
            Resolution   = "$($g.CurrentHorizontalResolution)x$($g.CurrentVerticalResolution)"
            CurrentHz    = $hz
            MaxHz        = $maxHz
            BitsPerPixel = if ($g.CurrentBitsPerPixel) { [int]$g.CurrentBitsPerPixel } else { 32 }
            SubOptimalHz = $subOpt
        }
        $idx++
    }
    return [PSCustomObject]@{ Displays = $displays; Count = $displays.Count }
}

# ==============================================================================
# 9. LEFTOVER APPDATA UNINSTALLER RADAR (SAFE RECYCLE BIN)
# ==============================================================================
function Get-WPLeftoverAppsRadar {
    $installedTokens = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($up in @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )) {
        foreach ($it in @(Get-ItemProperty -Path $up -ErrorAction SilentlyContinue)) {
            foreach ($prop in @('DisplayName','Publisher')) {
                if ($it.PSObject.Properties[$prop] -and $it.$prop) {
                    foreach ($w in ("$($it.$prop)" -split '[^A-Za-z0-9]+')) {
                        if ($w.Length -ge 3) { [void]$installedTokens.Add($w) }
                    }
                }
            }
        }
    }
    $protectedDirs = @(
        'Microsoft','Windows','Packages','Temp','Programs','D3DSCache','ConnectedDevicesPlatform','Publishers',
        'PeerDistRepub','Comms','Google','Mozilla','BraveSoftware','Opera Software','NVIDIA','AMD','Intel',
        'WinPulseStudio','Identities','Adobe','NuGet','npm','npm-cache','pip','uv','git','GitHub','Code','Cursor',
        'CrashDumps','ElevatedDiagnostics','History','INetCache','INetCookies','Low','PlaceholderTileLogoFolder','VirtualStore'
    )
    $leftovers = @()
    foreach ($base in @($env:LOCALAPPDATA, $env:APPDATA)) {
        if (-not $base -or -not (Test-Path -LiteralPath $base)) { continue }
        foreach ($d in @(Get-ChildItem -LiteralPath $base -Directory -ErrorAction SilentlyContinue | Select-Object -First 80)) {
            if ($protectedDirs -contains $d.Name -or $d.Name.StartsWith('.') -or $d.Name.Length -lt 4) { continue }
            if ($d.Attributes -band [System.IO.FileAttributes]::ReparsePoint) { continue }
            $matched = $false
            foreach ($w in ($d.Name -split '[^A-Za-z0-9]+')) {
                if ($w.Length -ge 4 -and $installedTokens.Contains($w)) { $matched = $true; break }
            }
            if (-not $matched) {
                $sz = Get-WPFolderBytes -Path $d.FullName -MaxFiles 1500
                if ($sz.SizeMB -ge 2) {
                    $leftovers += [PSCustomObject]@{ Name = $d.Name; Path = $d.FullName; SizeMB = $sz.SizeMB; Modified = $d.LastWriteTime.ToString('yyyy-MM-dd') }
                }
            }
        }
    }
    return [PSCustomObject]@{ Count = $leftovers.Count; Items = @($leftovers | Sort-Object -Property SizeMB -Descending | Select-Object -First 25) }
}

function Remove-WPLeftoverFolders {
    param([string[]]$Paths = @(), [switch]$DryRun)
    if (-not $Paths -or $Paths.Count -eq 0) { return [PSCustomObject]@{ OK = $false; Message = 'Select at least one leftover folder.' } }
    $okRoots = @(([System.IO.Path]::GetFullPath($env:LOCALAPPDATA).TrimEnd('\') + '\'), ([System.IO.Path]::GetFullPath($env:APPDATA).TrimEnd('\') + '\'))
    $valid = @()
    foreach ($p in $Paths) {
        if (-not (Test-Path -LiteralPath $p -PathType Container -ErrorAction SilentlyContinue)) { continue }
        $full = [System.IO.Path]::GetFullPath($p)
        $inAppData = $false
        foreach ($r in $okRoots) { if ($full.StartsWith($r, [System.StringComparison]::OrdinalIgnoreCase)) { $inAppData = $true } }
        if ($inAppData -and -not (Test-WPHasReparseAncestor -FullPath $full) -and $full -notmatch '(?i)\\(Microsoft|Windows|Packages|WinPulseStudio)(\\|$)') {
            $valid += $full
        }
    }
    if ($valid.Count -eq 0) { return [PSCustomObject]@{ OK = $false; Message = 'No safe AppData leftover folders matched.' } }
    if ($DryRun) { return [PSCustomObject]@{ OK = $true; Removed = $valid.Count; Message = "DryRun: Would safely move $($valid.Count) leftover folder(s) to Recycle Bin." } }
    $ok = 0
    foreach ($v in $valid) { if (Invoke-WPSilentRecycleFile -FullPath $v) { $ok++ } }
    return [PSCustomObject]@{ OK = $true; Removed = $ok; Message = "Safely moved $ok leftover folder(s) to Recycle Bin." }
}

# ==============================================================================
# 10. WinSxS COMPONENT STORE & SERVICING SUITE (24H2/25H2 SAFE — NO /ResetBase!)
# ==============================================================================
function Get-WPWinSxSStatus {
    $hiberPath = Join-Path $env:SystemDrive 'hiberfil.sys'
    $hiberGB = 0
    try { if (Test-Path -LiteralPath $hiberPath) { $hiberGB = [math]::Round((Get-Item -LiteralPath $hiberPath -Force).Length / 1GB, 2) } } catch { }
    $doPath = Join-Path $env:SystemRoot 'ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache'
    $wuPath = Join-Path $env:SystemRoot 'SoftwareDistribution\Download'
    $doSz = (Get-WPFolderBytes -Path $doPath).SizeMB
    $wuSz = (Get-WPFolderBytes -Path $wuPath).SizeMB
    return [PSCustomObject]@{
        HiberfilGB  = $hiberGB
        DOCacheMB   = $doSz
        WUCacheMB   = $wuSz
        SafeNoteAr  = 'تنظيف WinSxS هنا آمن لـ Win11 24H2/25H2 (يستخدم StartComponentCleanup فقط بدون /ResetBase الخطير).'
        SafeNoteEn  = '24H2/25H2-safe servicing: uses StartComponentCleanup without risky /ResetBase.'
    }
}

function Invoke-WPWinSxSAction {
    param([ValidateSet('analyze','component_cleanup','do_orphan_clean','hiber_reduced','hiber_off')][string]$Action, [switch]$DryRun)
    if ($Action -ne 'analyze' -and (Get-Command Test-WPDFIRForensicLock -ErrorAction SilentlyContinue) -and (Test-WPDFIRForensicLock)) {
        return [PSCustomObject]@{ OK = $false; Message = 'Blocked by DFIR Forensic Lock (Read-Only Investigation Mode).' }
    }
    if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would run safe WinSxS/Servicing action '$Action'." } }
    try {
        switch ($Action) {
            'analyze' {
                $out = (& dism.exe /Online /Cleanup-Image /AnalyzeComponentStore 2>&1 | Out-String).Trim()
                return [PSCustomObject]@{ OK = ($LASTEXITCODE -eq 0); Output = $out; Message = "DISM AnalyzeComponentStore exited ($LASTEXITCODE)." }
            }
            'component_cleanup' {
                $out = (& dism.exe /Online /Cleanup-Image /StartComponentCleanup 2>&1 | Out-String).Trim()
                return [PSCustomObject]@{ OK = ($LASTEXITCODE -eq 0); Message = "DISM StartComponentCleanup exited ($LASTEXITCODE)." }
            }
            'do_orphan_clean' {
                Stop-Service -Name 'DoSvc','wuauserv' -Force -ErrorAction SilentlyContinue
                $doPath = Join-Path $env:SystemRoot 'ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache'
                $freed = [math]::Round((Remove-WPFolderContentsSafe -RootPath $doPath) / 1MB, 1)
                Start-Service -Name 'DoSvc','wuauserv' -ErrorAction SilentlyContinue
                return [PSCustomObject]@{ OK = $true; FreedMB = $freed; Message = "Cleared $freed MB of locked Delivery Optimization orphan cache." }
            }
            'hiber_reduced' {
                & powercfg.exe /h on 2>$null | Out-Null; & powercfg.exe /h /type reduced 2>$null | Out-Null
                return [PSCustomObject]@{ OK = $true; Message = 'Hibernation switched to Reduced Hiberboot (~20% RAM size).' }
            }
            'hiber_off' {
                & powercfg.exe /h off 2>$null | Out-Null
                return [PSCustomObject]@{ OK = $true; Message = 'Hibernation disabled and hiberfil.sys freed.' }
            }
        }
    } catch { return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message } }
}

# ==============================================================================
# 11. MODERN STANDBY SLEEPSTUDY & BATTERY CYCLE ANALYZER
# ==============================================================================
function Get-WPSleepStudyReport {
    $bat = Get-WPBatteryHealth
    $hw  = Get-WPStaticHardwareProfile
    if (-not $bat.HasBattery) {
        return [PSCustomObject]@{ HasBattery = $false; IsModernStandby = $false; Summary = 'Desktop PC (AC Mains — no battery/Modern Standby sleep drain).'; Sessions = @() }
    }
    return [PSCustomObject]@{
        HasBattery      = $true
        IsModernStandby = $hw.Traits.IsModernStandby
        HealthPct       = $bat.HealthPct
        WearPct         = $bat.WearPct
        CycleCount      = $bat.CycleCount
        DesignMWh       = $bat.DesignMWh
        FullChargeMWh   = $bat.FullChargeMWh
        Summary         = "Battery Health: $(if($null -ne $bat.HealthPct){"$($bat.HealthPct)%"}else{'N/A'}) | Cycles: $($bat.CycleCount) | Modern Standby S0ix: $($hw.Traits.IsModernStandby)"
        Sessions        = @()
    }
}


# ==============================================================================
# 12. PART 2 DEEP TELEMETRY: MMAGENT, COMMIT CHARGE, WINSXS INFLIGHT & SSD RETRIM
# ==============================================================================
function Get-WPMemoryDeepTelemetry {
    $mc = $null; $pc = $null; $ap = $null
    try {
        if (Get-Command Get-MMAgent -ErrorAction SilentlyContinue) {
            $mm = Get-MMAgent -ErrorAction SilentlyContinue
            $mc = [bool]$mm.MemoryCompression
            $pc = [bool]$mm.PageCombining
            $ap = [bool]$mm.ApplicationPreLaunch
        }
    } catch { }
    $os = $null; $pfList = @()
    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
        $pfList = @(Get-CimInstance Win32_PageFileUsage -ErrorAction SilentlyContinue | ForEach-Object {
            [PSCustomObject]@{
                Name         = [string]$_.Name
                AllocatedMB  = [int]$_.AllocatedBaseSize
                CurrentMB    = [int]$_.CurrentUsage
                PeakMB       = [int]$_.PeakUsage
            }
        })
    } catch { }
    $totalRamMB = if ($os) { [math]::Round([double]$os.TotalVisibleMemorySize / 1024, 0) } else { 0 }
    $freeRamMB  = if ($os) { [math]::Round([double]$os.FreePhysicalMemory / 1024, 0) } else { 0 }
    $commitLimitMB = if ($os) { [math]::Round([double]$os.TotalVirtualMemorySize / 1024, 0) } else { 0 }
    $commitFreeMB  = if ($os) { [math]::Round([double]$os.FreeVirtualMemory / 1024, 0) } else { 0 }
    return [PSCustomObject]@{
        OK                   = $true
        MemoryCompression    = $mc
        PageCombining        = $pc
        ApplicationPreLaunch = $ap
        TotalRamMB           = $totalRamMB
        FreeRamMB            = $freeRamMB
        CommitUsedMB         = [math]::Max(0, $commitLimitMB - $commitFreeMB)
        CommitLimitMB        = $commitLimitMB
        Pagefiles            = $pfList
    }
}

function Set-WPMMAgentState {
    param([bool]$EnableMemoryCompression = $true, [switch]$DryRun)
    if ((Get-Command Test-WPDFIRForensicLock -ErrorAction SilentlyContinue) -and (Test-WPDFIRForensicLock)) {
        return [PSCustomObject]@{ OK = $false; Message = 'Blocked by DFIR Forensic Lock (Read-Only Investigation Mode).' }
    }
    if ($DryRun) {
        return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would set MMAgent MemoryCompression=$EnableMemoryCompression." }
    }
    try {
        if ($EnableMemoryCompression) { Enable-MMAgent -MemoryCompression -ErrorAction Stop }
        else                          { Disable-MMAgent -MemoryCompression -ErrorAction Stop }
        [void](Add-WPJournalEntry -Kind 'RAM' -Target 'MMAgent.MemoryCompression' -Action 'Set' -BeforeValue '' -AfterValue "$EnableMemoryCompression" -Status 'OK')
        return [PSCustomObject]@{ OK = $true; MemoryCompression = $EnableMemoryCompression; Message = "MMAgent MemoryCompression set to $EnableMemoryCompression." }
    } catch {
        return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message }
    }
}

function Get-WPWinSxSInFlightStatus {
    $winSxS = Join-Path $env:SystemRoot 'WinSxS'
    $inFlight = Join-Path $winSxS 'Temp\InFlight'
    $pending  = Join-Path $winSxS 'Temp\PendingDeletes'
    $calcSize = {
        param([string]$p)
        if (-not (Test-Path -LiteralPath $p)) { return 0 }
        try {
            $sum = (Get-ChildItem -LiteralPath $p -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
            if ($null -eq $sum) { return 0 }
            return [math]::Round([double]$sum / 1MB, 2)
        } catch { return 0 }
    }
    $inFlightMB = & $calcSize $inFlight
    $pendingMB  = & $calcSize $pending
    return [PSCustomObject]@{
        OK            = $true
        InFlightPath  = $inFlight
        InFlightMB    = $inFlightMB
        PendingMB     = $pendingMB
        LeakDetected  = ($inFlightMB -ge 250)
        Message       = "WinSxS Temp\InFlight: $inFlightMB MB | PendingDeletes: $pendingMB MB"
    }
}

function Invoke-WPStorageTrimNow {
    param([string]$DriveLetter = 'C', [switch]$DryRun)
    if ((Get-Command Test-WPDFIRForensicLock -ErrorAction SilentlyContinue) -and (Test-WPDFIRForensicLock)) {
        return [PSCustomObject]@{ OK = $false; Message = 'Blocked by DFIR Forensic Lock (Read-Only Investigation Mode).' }
    }
    $dl = ($DriveLetter -replace '[^A-Za-z]', '').ToUpper()
    if (-not $dl) { $dl = 'C' }
    $isHdd = $false
    try {
        $part = Get-Partition -DriveLetter $dl -ErrorAction SilentlyContinue
        if ($part) {
            $pd = Get-PhysicalDisk -ErrorAction SilentlyContinue | Where-Object { $_.DeviceId -eq [string]$part.DiskNumber } | Select-Object -First 1
            if ($pd -and $pd.MediaType -eq 'HDD') { $isHdd = $true }
        }
    } catch { }
    if ($isHdd) {
        return [PSCustomObject]@{ OK = $false; Message = "Blocked: Drive ${dl}: is an HDD; ReTrim is strictly for SSD/NVMe." }
    }
    if ($DryRun) {
        return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would run SSD ReTrim on ${dl}: (Optimize-Volume -ReTrim)." }
    }
    try {
        Optimize-Volume -DriveLetter $dl -ReTrim -ErrorAction Stop
        [void](Add-WPJournalEntry -Kind 'Storage' -Target "${dl}:" -Action 'ReTrim' -BeforeValue '' -AfterValue 'SSD ReTrim' -Status 'OK')
        return [PSCustomObject]@{ OK = $true; Message = "SSD TRIM (ReTrim) completed on ${dl}:." }
    } catch {
        return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message }
    }
}
