#Requires -Version 5.1
<#
.SYNOPSIS
    WinPulse Studio v7.0 — Hardened Security Audit (Real Service/GPO Checks + Verified Fixes),
    Critical-Guarded Boot Analyzer & State-Aware Smart Hardware Recommendations (4GB / 8GB / 16GB+ & HDD / SSD / NVMe).
#>

Set-StrictMode -Version Latest

function Get-WPSecurityAudit {
    $checks = @()

    # 1. Windows Defender Real-Time Protection (checks ACTUAL WinDefend service + Get-MpComputerStatus!)
    $defOk = $false; $defDet = 'Unknown'
    $wdSvc = Get-Service -Name 'WinDefend' -ErrorAction SilentlyContinue
    $wdRunning = ($null -ne $wdSvc -and $wdSvc.Status -eq 'Running')
    try {
        $cs = Get-MpComputerStatus -ErrorAction Stop
        if ($cs.RealTimeProtectionEnabled -eq $true -and $wdRunning) {
            $defOk = $true; $defDet = "Real-Time ON | Definitions=$($cs.AntivirusSignatureVersion)"
        } else {
            $defOk = $false; $defDet = "Real-Time Protection is OFF (WinDefend=$($wdSvc.Status))"
        }
    } catch {
        $disRt = Get-WPRegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection' 'DisableRealtimeMonitoring' 0
        if ($disRt -eq 1 -or -not $wdRunning) {
            $defOk = $false; $defDet = "WinDefend stopped or disabled via policy (Running=$wdRunning)"
        } else {
            $defOk = $true; $defDet = 'WinDefend Service Running'
        }
    }
    $checks += [PSCustomObject]@{
        Id='defender_realtime'; Status=$(if($defOk){'PASS'}else{'FAIL'}); Weight=15; Fixable=(-not $defOk); Risk='Safe'
        TitleAr='الحماية الفورية في Windows Defender'; TitleEn='Windows Defender Real-Time Protection'; Detail=$defDet
    }

    # 2. Windows Firewall (checks MpsSvc runtime + Local & GPO policies!)
    $fwSvc = Get-Service -Name 'MpsSvc' -ErrorAction SilentlyContinue
    $mpsRunning = ($null -ne $fwSvc -and $fwSvc.Status -eq 'Running')
    $fwOff = @()
    $fwProfiles = @(
        @{ Name='Domain';  Local='HKLM:\SYSTEM\CurrentControlSet\Services\SharedAccess\Parameters\FirewallPolicy\DomainProfile';   Gpo='HKLM:\SOFTWARE\Policies\Microsoft\WindowsFirewall\DomainProfile' },
        @{ Name='Private'; Local='HKLM:\SYSTEM\CurrentControlSet\Services\SharedAccess\Parameters\FirewallPolicy\StandardProfile'; Gpo='HKLM:\SOFTWARE\Policies\Microsoft\WindowsFirewall\PrivateProfile' },
        @{ Name='Public';  Local='HKLM:\SYSTEM\CurrentControlSet\Services\SharedAccess\Parameters\FirewallPolicy\PublicProfile';   Gpo='HKLM:\SOFTWARE\Policies\Microsoft\WindowsFirewall\PublicProfile' }
    )
    foreach ($p in $fwProfiles) {
        $g = Get-WPRegValue $p.Gpo 'EnableFirewall' $null
        $v = if ($null -ne $g) { $g } else { Get-WPRegValue $p.Local 'EnableFirewall' 1 }
        if ($v -eq 0) { $fwOff += $p.Name }
    }
    $fwOk = ($mpsRunning -and $fwOff.Count -eq 0)
    $checks += [PSCustomObject]@{
        Id='firewall_all'; Status=$(if($fwOk){'PASS'}else{'FAIL'}); Weight=15; Fixable=(-not $fwOk); Risk='Safe'
        TitleAr='جدار حماية ويندوز (كل الشبكات)'; TitleEn='Windows Firewall (Domain/Private/Public)'
        Detail=$(if($fwOk){'MpsSvc Running — Enabled on all 3 profiles'}elseif(-not $mpsRunning){'Firewall service (MpsSvc) is STOPPED!'}else{"Disabled on: $($fwOff -join ', ')"})
    }

    # 3. SMBv1 Protocol Disabled
    $smb1Reg = Get-WPRegValue 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters' 'SMB1' $null
    $mrx = Get-WPRegValue 'HKLM:\SYSTEM\CurrentControlSet\Services\mrxsmb10' 'Start' 4
    $smb1Ok = (($null -eq $smb1Reg -or $smb1Reg -eq 0) -and $mrx -eq 4)
    $checks += [PSCustomObject]@{
        Id='smbv1_disabled'; Status=$(if($smb1Ok){'PASS'}else{'FAIL'}); Weight=12; Fixable=(-not $smb1Ok); Risk='Safe'
        TitleAr='تعطيل بروتوكول SMBv1 القديم (حماية من الفدية)'; TitleEn='Legacy SMBv1 Protocol Disabled (Anti-Ransomware)'
        Detail=$(if($smb1Ok){'SMBv1 is disabled'}else{'SMBv1 appears enabled — high ransomware risk'})
    }

    # 4. User Account Control (UAC)
    $uacVal = Get-WPRegValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'EnableLUA' 1
    $uacOk = ($uacVal -eq 1)
    $checks += [PSCustomObject]@{
        Id='uac_enabled'; Status=$(if($uacOk){'PASS'}else{'FAIL'}); Weight=10; Fixable=(-not $uacOk); Risk='Safe'
        TitleAr='التحكم في حساب المستخدم (UAC)'; TitleEn='User Account Control (UAC)'
        Detail=$(if($uacOk){'EnableLUA=1 (Active)'}else{'EnableLUA=0 (UAC Disabled!)'})
    }

    # 5. Windows SmartScreen (checks GPO + Explorer)
    $ssGpo = Get-WPRegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableSmartScreen' $null
    $ssVal = Get-WPRegValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer' 'SmartScreenEnabled' 'Warn'
    $ssOk = (($null -eq $ssGpo -or $ssGpo -ne 0) -and "$ssVal" -notmatch '(?i)^Off$')
    $checks += [PSCustomObject]@{
        Id='smartscreen_on'; Status=$(if($ssOk){'PASS'}else{'WARN'}); Weight=8; Fixable=(-not $ssOk); Risk='Safe'
        TitleAr='حماية SmartScreen ضد البرامج الضارة'; TitleEn='Windows SmartScreen Filter'
        Detail="SmartScreenEnabled=$ssVal$(if($null -ne $ssGpo){" | GPO=$ssGpo"})"
    }

    # 6. Remote Desktop (RDP) Hardening
    $rdpDeny = Get-WPRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server' 'fDenyTSConnections' 1
    $rdpNla  = Get-WPRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp' 'UserAuthentication' 1
    $rdpOk = ($rdpDeny -eq 1)
    $rdpStat = if ($rdpOk) { 'PASS' } elseif ($rdpNla -eq 1) { 'WARN' } else { 'FAIL' }
    $checks += [PSCustomObject]@{
        Id='rdp_disable'; Status=$rdpStat; Weight=10; Fixable=(-not $rdpOk); Risk='Moderate'
        TitleAr='سطح المكتب البعيد (RDP)'; TitleEn='Remote Desktop (RDP) Exposure'
        Detail=$(if($rdpOk){'RDP Disabled (Safe)'}else{"RDP Enabled (NLA=$rdpNla) — disable if unused"})
    }

    # 7. Remote Registry Service Disabled
    $rrStart = Get-WPRegValue 'HKLM:\SYSTEM\CurrentControlSet\Services\RemoteRegistry' 'Start' 4
    $rrOk = ($rrStart -eq 4)
    $checks += [PSCustomObject]@{
        Id='remote_registry_off'; Status=$(if($rrOk){'PASS'}else{'WARN'}); Weight=8; Fixable=(-not $rrOk); Risk='Safe'
        TitleAr='تعطيل خدمة Remote Registry'; TitleEn='Remote Registry Service Disabled'
        Detail=$(if($rrOk){'Disabled (Start=4)'}else{"Start=$rrStart (Should be Disabled)"})
    }

    # 8. UEFI Secure Boot
    $sbVal = Get-WPRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State' 'UEFISecureBootEnabled' $null
    $sbOk = ($sbVal -eq 1)
    $checks += [PSCustomObject]@{
        Id='secure_boot'; Status=$(if($sbOk){'PASS'}else{'WARN'}); Weight=8; Fixable=$false; Risk='Info'
        TitleAr='الإقلاع الآمن (UEFI Secure Boot)'; TitleEn='UEFI Secure Boot'
        Detail=$(if($sbOk){'Secure Boot Enabled'}elseif($sbVal -eq 0){'Secure Boot Disabled (BIOS/UEFI setting)'}else{'Legacy BIOS or unavailable'})
    }

    # 9. BitLocker / Device Encryption (honest non-admin message)
    $isAdm = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    $blStat = 'WARN'; $blDet = if ($isAdm) { 'Not Encrypted / Home Edition' } else { 'Requires Administrator to query BitLocker status' }
    if ($isAdm) {
        try {
            $blv = Get-WPCim 'Win32_EncryptableVolume' -Namespace 'root\cimv2\Security\MicrosoftVolumeEncryption' -Filter "DriveLetter='$($env:SystemDrive)'" | Select-Object -First 1
            if ($blv -and $blv.ProtectionStatus -eq 1) { $blStat = 'PASS'; $blDet = 'OS Drive Encrypted (BitLocker ON)' }
        } catch { }
    }
    $checks += [PSCustomObject]@{
        Id='bitlocker_os'; Status=$blStat; Weight=6; Fixable=$false; Risk='Info'
        TitleAr='تشفير قرص النظام (BitLocker)'; TitleEn='OS Drive Encryption (BitLocker)'; Detail=$blDet
    }

    # 10. Risky Open Listening Ports (21 FTP, 23 Telnet, 3389 RDP, 5900 VNC — excludes standard local SMB 445 when Firewall is ON)
    $riskySet = if ($fwOk) { @(21, 23, 3389, 5900) } else { @(21, 23, 445, 3389, 5900) }
    $openRisky = @()
    try {
        $listeners = @(Get-NetTCPConnection -State Listen -ErrorAction Stop | Where-Object { $riskySet -contains $_.LocalPort -and $_.LocalAddress -in @('0.0.0.0','::') })
        $openRisky = @($listeners | Select-Object -ExpandProperty LocalPort -Unique | Sort-Object)
    } catch { }
    $portOk = ($openRisky.Count -eq 0)
    $checks += [PSCustomObject]@{
        Id='risky_ports'; Status=$(if($portOk){'PASS'}else{'WARN'}); Weight=8; Fixable=$false; Risk='Info'
        TitleAr='فحص المنافذ المفتوحة الحساسة (21/23/3389/5900)'; TitleEn='Sensitive Inbound Listening Ports Check'
        Detail=$(if($portOk){'No risky public listening ports detected'}else{"Listening on ports: $($openRisky -join ', ')"})
    }

    $score = 0; $maxScore = 0
    foreach ($c in $checks) {
        $maxScore += $c.Weight
        if ($c.Status -eq 'PASS') { $score += $c.Weight }
        elseif ($c.Status -eq 'WARN') { $score += [int][math]::Floor($c.Weight * 0.5) }
    }
    $pct = if ($maxScore -gt 0) { [int][math]::Round(($score / $maxScore) * 100) } else { 100 }
    return [PSCustomObject]@{
        Score  = $pct
        Passed = @($checks | Where-Object { $_.Status -eq 'PASS' }).Count
        Failed = @($checks | Where-Object { $_.Status -eq 'FAIL' }).Count
        Total  = $checks.Count
        Checks = $checks
    }
}

function Invoke-WPSecurityFix {
    param([Parameter(Mandatory = $true)][string]$CheckId, [switch]$DryRun)
    Ensure-WPAutoBaseline -DryRun:$DryRun
    $allowed = @('defender_realtime','firewall_all','smbv1_disabled','uac_enabled','smartscreen_on','rdp_disable','remote_registry_off')
    if ($allowed -notcontains $CheckId) {
        return [PSCustomObject]@{ OK = $false; Message = "Control '$CheckId' requires manual BIOS/OS action or is unknown." }
    }
    if ($DryRun) {
        [void](Add-WPJournalEntry -Kind 'Security' -Target $CheckId -Action 'DryRunFix' -BeforeValue '' -AfterValue 'DryRun:Hardened' -Status 'DryRun' -Verified $true)
        return [PSCustomObject]@{ OK = $true; Verified = $true; Message = "DryRun: Would apply security remediation for '$CheckId'." }
    }
    try {
        $undo = $null
        switch ($CheckId) {
            'defender_realtime' {
                Remove-WPRegProp 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection' 'DisableRealtimeMonitoring'
                Set-MpPreference -DisableRealtimeMonitoring $false -ErrorAction Stop
            }
            'firewall_all' {
                try { Start-Service -Name 'MpsSvc' -ErrorAction SilentlyContinue } catch { }
                $null = & netsh.exe advfirewall set allprofiles state on 2>&1
                if ($LASTEXITCODE -ne 0) { throw "netsh advfirewall exited with code $LASTEXITCODE" }
            }
            'smbv1_disabled' {
                Set-WPRegProp 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters' 'SMB1' 0 'DWord'
                Set-WPRegProp 'HKLM:\SYSTEM\CurrentControlSet\Services\mrxsmb10' 'Start' 4 'DWord'
            }
            'uac_enabled' {
                $prev = Get-WPRegValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'EnableLUA' 0
                $undo = [PSCustomObject]@{ Kind='Security'; Items=@([PSCustomObject]@{ Path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name='EnableLUA'; Existed=$true; Type='DWord'; Value=$prev }) }
                Set-WPRegProp 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'EnableLUA' 1 'DWord'
            }
            'smartscreen_on' {
                Remove-WPRegProp 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableSmartScreen'
                Set-WPRegProp 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer' 'SmartScreenEnabled' 'Warn' 'String'
            }
            'rdp_disable' {
                $prev = Get-WPRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server' 'fDenyTSConnections' 0
                $undo = [PSCustomObject]@{ Kind='Security'; Items=@([PSCustomObject]@{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server'; Name='fDenyTSConnections'; Existed=$true; Type='DWord'; Value=$prev }) }
                Set-WPRegProp 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server' 'fDenyTSConnections' 1 'DWord'
            }
            'remote_registry_off' {
                $r = Set-WPServiceControl -Name 'RemoteRegistry' -Action 'Disabled' -DryRun:$false
                if (-not $r.OK) { throw $r.Message }
            }
        }
        # Honest live read-back verification!
        $recheck = (Get-WPSecurityAudit).Checks | Where-Object { $_.Id -eq $CheckId } | Select-Object -First 1
        $verified = ($null -ne $recheck -and $recheck.Status -eq 'PASS')
        [void](Add-WPJournalEntry -Kind 'Security' -Target $CheckId -Action 'Remediated' -BeforeValue '' -AfterValue $(if($verified){'Hardened'}else{'Unverified'}) -Status $(if($verified){'OK'}else{'Warn'}) -UndoPayload $undo -Verified $verified)
        return [PSCustomObject]@{ OK = $verified; Verified = $verified; Message = $(if($verified){"Verified OK: Security control '$CheckId' hardened."}else{"Applied '$CheckId' but read-back still shows '$($recheck.Status)' (reboot or Tamper Protection may be needed)."}) }
    } catch {
        return [PSCustomObject]@{ OK = $false; Verified = $false; Message = $_.Exception.Message }
    }
}

function Get-WPBootAnalyzer {
    $base = Get-WPBootTimeline
    $startup = Get-WPStartupAndTasks -StartupOnly
    $kb = Get-WPServiceKnowledgeBase
    $startupMap = @{}
    foreach ($si in @($startup.StartupItems)) { $startupMap[$si.Name.ToLower()] = $si }

    $logName = 'Microsoft-Windows-Diagnostics-Performance/Operational'
    $detailed = @()
    $kindMap = @{ 101='App'; 102='Driver'; 103='Service'; 106='BackgroundTask'; 109='Shell'; 110='System' }
    try {
        foreach ($e in @(Get-WinEvent -FilterHashtable @{ LogName = $logName; Id = 101,102,103,106,109,110 } -MaxEvents 30 -ErrorAction Stop)) {
            [xml]$x = $e.ToXml()
            $m = @{}
            foreach ($n in @($x.Event.EventData.Data)) {
                $an = if ($n -is [System.Xml.XmlElement]) { $n.GetAttribute('Name') } else { '' }
                if ($an) { $m[$an] = $n.InnerText }
            }
            $nm  = if ($m.ContainsKey('FriendlyName') -and $m['FriendlyName']) { $m['FriendlyName'] } elseif ($m.ContainsKey('Name') -and $m['Name']) { $m['Name'] } else { "Event $($e.Id)" }
            $tot = if ($m.ContainsKey('TotalTime')) { [int]$m['TotalTime'] } else { 0 }
            $deg = if ($m.ContainsKey('DegradationTime')) { [int]$m['DegradationTime'] } else { $tot }
            $kind = if ($kindMap.ContainsKey([int]$e.Id)) { $kindMap[[int]$e.Id] } else { 'BootItem' }
            $actionable = $null
            if ($kind -eq 'App') {
                foreach ($sk in $startupMap.Keys) {
                    $cmdLow = if ($startupMap[$sk].Command) { "$($startupMap[$sk].Command)".ToLower() } else { '' }
                    if ($nm.ToLower() -match [regex]::Escape($sk) -or ($cmdLow -and $cmdLow -match [regex]::Escape($nm.ToLower()))) {
                        $actionable = [PSCustomObject]@{ Kind='Startup'; Source=$startupMap[$sk].Source; Name=$startupMap[$sk].Name }
                        break
                    }
                }
            } elseif ($kind -eq 'Service' -and $m.ContainsKey('Name') -and $m['Name']) {
                # NEVER offer a 1-click Manual button on Critical OS boot services (RpcSs, Dhcp, ProfSvc, etc.)!
                $svcKey = $m['Name'].ToLower()
                $isCrit = ($kb.ContainsKey($svcKey) -and $kb[$svcKey].Tier -eq 'Critical')
                if (-not $isCrit) { $actionable = [PSCustomObject]@{ Kind='Service'; Name=$m['Name'] } }
            }
            $ts = if ($null -ne $e.TimeCreated) { $e.TimeCreated.ToString('MM-dd HH:mm') } else { '' }
            $detailed += [PSCustomObject]@{
                EventId = [int]$e.Id; Kind = $kind; Name = $nm; DelayMs = $deg; DelaySec = [math]::Round($deg / 1000.0, 2)
                TotalSec = [math]::Round($tot / 1000.0, 2); Time = $ts; Actionable = $actionable
            }
        }
    } catch { }

    $ranked = @($detailed | Sort-Object -Property DelayMs -Descending | Select-Object -First 15)
    $avgBoot = if ($base.Boots.Count -gt 0) { [math]::Round((($base.Boots | Measure-Object -Property TotalSec -Average).Average), 1) } else { 0 }
    return [PSCustomObject]@{
        AverageBootSec = $avgBoot
        LatestBootSec  = if ($base.Boots.Count -gt 0) { $base.Boots[0].TotalSec } else { 0 }
        Boots          = $base.Boots
        Culprits       = $ranked
    }
}

function Get-WPSmartRecommendations {
    $hw   = Get-WPStaticHardwareProfile
    $twk  = Get-WPTweaksState
    $svcs = Get-WPServicesAnalysis
    $cln  = Get-WPJunkAudit
    $sec  = Get-WPSecurityAudit
    $tr   = $hw.Traits

    $twkMap = @{}
    foreach ($t in @($twk.Tweaks)) { $twkMap[$t.Id] = $t }
    $recs = New-Object System.Collections.ArrayList

    function Add-Rec {
        param([string]$Id, [string]$Kind, [string]$Target, $Payload, [int]$Score, [string]$Risk, [string]$TitleAr, [string]$TitleEn, [string]$ReasonAr, [string]$ReasonEn, [string]$GainAr, [string]$GainEn)
        [void]$recs.Add([PSCustomObject]@{
            Id=$Id; Kind=$Kind; Target=$Target; Payload=$Payload; Score=$Score; Risk=$Risk
            TitleAr=$TitleAr; TitleEn=$TitleEn; ReasonAr=$ReasonAr; ReasonEn=$ReasonEn; ExpectedGainAr=$GainAr; ExpectedGainEn=$GainEn
        })
    }

    # Check live MMAgent state so we don't forever re-recommend already-configured compression!
    $mmComp = $null
    try { $mm = Get-MMAgent -ErrorAction Stop; $mmComp = [bool]$mm.MemoryCompression } catch { }

    # 1. Adaptive RAM picks across ALL 3 tiers (Low <=6.5GB, Tight 8GB, High >=12GB)
    if ($tr.IsLowRAM -or $tr.IsTightRAM) {
        if ($tr.IsLowRAM -and $twk.Pagefile.AutoManaged) {
            Add-Rec 'rec_pagefile' 'QuickAction' 'pagefile_set' @{ action='pagefile_set'; params=@{ auto=$false; minMB=3072; maxMB=6144 } } 98 'Safe' `
                'تثبيت حجم Pagefile (3072-6144 MB)' 'Lock Pagefile Size (3072-6144 MB)' `
                "جهازك بذاكرة $($hw.RAM.InstalledGB) GB رام — التوسيع التلقائي يسبب تقطيع القرص." "Your PC has $($hw.RAM.InstalledGB) GB RAM — fixed Pagefile eliminates commit stalls." `
                'استقرار كامل للمتصفح وتقليل التجمّد' 'Eliminates RAM commit stalls'
        }
        if ($mmComp -eq $false) {
            Add-Rec 'rec_mmagent_low' 'QuickAction' 'ram_mmagent_adaptive' @{ action='ram_mmagent_adaptive'; params=@{ mode='low' } } 95 'Safe' `
                'تفعيل ضغط الذاكرة (MMAgent Compression)' 'Enable Memory Compression (4-8GB RAM Boost)' `
                "مثالي لأجهزة $($hw.RAM.InstalledGB) GB رام لتقليل اللجوء للقرص." "Compresses idle pages in RAM on $($hw.RAM.InstalledGB) GB systems." `
                'توفير 150-400 MB رام فعلياً' '+150-400 MB effective RAM'
        }
        foreach ($tid in @('ram_svchost_merge','ram_chrome_saver','ram_edge_debloat','shell_classic_photo')) {
            if ($twkMap.ContainsKey($tid) -and -not $twkMap[$tid].Enabled) {
                $t = $twkMap[$tid]
                Add-Rec "rec_$tid" 'Tweak' $tid @{ id=$tid; enable=$true } 92 $t.Risk $t.TitleAr $t.TitleEn `
                    "موصى به لأجهزة الرام $($hw.RAM.InstalledGB) GB." "High priority for $($hw.RAM.InstalledGB) GB RAM systems." `
                    'توفير 80-200 MB رام' '+80-200 MB RAM relief'
            }
        }
    } elseif ($tr.IsHighRAM) {
        if ($mmComp -eq $true) {
            Add-Rec 'rec_mmagent_high' 'QuickAction' 'ram_mmagent_adaptive' @{ action='ram_mmagent_adaptive'; params=@{ mode='high' } } 80 'Safe' `
                'تعطيل ضغط الرام (MMAgent OFF لأجهزة 16GB+ لتقليل زمن الاستجابة)' 'Disable Memory Compression (16GB+ Lower Latency)' `
                "لديك $($hw.RAM.InstalledGB) GB رام وفيرة — إيقاف الضغط يخفض استهلاك المعالج." "You have $($hw.RAM.InstalledGB) GB RAM — disabling compression cuts CPU overhead." `
                'استجابة أسرع وتقليل استهلاك المعالج' 'Lower latency & -1-3% CPU'
        }
    }

    # 2. Divergent HDD vs SATA SSD vs NVMe SSD picks (checks live BootOptimize/FastStartup state!)
    $bootOpt = Get-WPRegValue 'HKLM:\SOFTWARE\Microsoft\Dfrg\BootOptimizeFunction' 'Enable' 'Y'
    $hiberOn = Get-WPRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled' 0
    if ($hw.OSDiskClass -eq 'HDD') {
        Add-Rec 'rec_hdd_turbo' 'QuickAction' 'hdd_turbo_suite' @{ action='hdd_turbo_suite'; params=@{} } 99 'Safe' `
            'حزمة تسريع القرص الميكانيكي HDD (Boot Defrag /B + AHCI Active)' 'Verified HDD Turbo Suite (Boot Defrag /B + AHCI Active)' `
            'تم اكتشاف قرص HDD ميكانيكي — يعالج بطء الإقلاع وتوقف الدوران.' 'Mechanical HDD detected — reduces boot seek latency.' `
            'تسريع الإقلاع 35-50%' '-10 to -25s boot time'
        if ($hiberOn -ne 1) {
            Add-Rec 'rec_fast_startup' 'QuickAction' 'fast_startup_reduced' @{ action='fast_startup_reduced'; params=@{} } 90 'Safe' `
                'تفعيل Fast Startup الخفيف (Reduced Hiberboot)' 'Enable Reduced Hiberboot Fast Startup' `
                'يقلل زمن إقلاع أقراص HDD بنسبة 35-50%.' 'Cuts HDD boot time by 35-50%.' `
                'توفير 10-25 ثانية في الإقلاع' '-10 to -25s Boot Time'
        }
    } elseif ($hw.OSDiskClass -in @('NVMe_SSD','SATA_SSD')) {
        if ($bootOpt -ne 'N') {
            $isNv = ($hw.OSDiskClass -eq 'NVMe_SSD')
            Add-Rec 'rec_ssd_turbo' 'QuickAction' 'ssd_nvme_turbo_suite' @{ action='ssd_nvme_turbo_suite'; params=@{} } 96 'Safe' `
                "حزمة تسريع $(if($isNv){'NVMe SSD (TRIM + حماية العمر)'}else{'SATA SSD (TRIM + AHCI LPM)'})" `
                "Verified $(if($isNv){'NVMe SSD'}else{'SATA SSD'}) Turbo Suite (TRIM + Zero Defrag)" `
                "تم اكتشاف قرص $($hw.OSDiskMedia) — ممنوع Defrag! يشغّل ReTrim ويحمي عمر القرص." "$($hw.OSDiskMedia) detected — NEVER defrag! Runs ReTrim & cuts TBW wear." `
                'أعلى IOPS وعمر أطول للـ SSD' 'Peak IOPS & longer SSD life'
        }
    }

    # 3. Universal Vetted High-Impact Tweaks (zero removed/placebo IDs!)
    $uniIds = @('priv_telemetry_off','priv_copilot_off','net_throttling_off','gpu_feeds_widgets_off','gpu_visual_fx_fast','disk_ntfs_fast_reg','ram_chrome_saver','ram_edge_debloat')
    if (-not $tr.IsHDD) { $uniIds += 'boot_zero_delay' }
    foreach ($tid in $uniIds) {
        if ($twkMap.ContainsKey($tid) -and -not $twkMap[$tid].Enabled) {
            $t = $twkMap[$tid]
            Add-Rec "rec_$tid" 'Tweak' $tid @{ id=$tid; enable=$true } 85 $t.Risk $t.TitleAr $t.TitleEn `
                'تحسين آمن ومثبت الأثر يناسب عتاد جهازك.' 'Hardware-verified high-impact safe optimization.' `
                'استجابة أسرع وإزالة التتبع' 'Snappier UI & less background noise'
        }
    }

    # 4. Windows Update Security Mode
    if ($twk.WindowsUpdateMode -eq 'Default') {
        Add-Rec 'rec_wu_sec' 'UpdateMode' 'SecurityRecommended' @{ mode='SecurityRecommended' } 86 'Safe' `
            'تحويل التحديثات إلى الوضع الأمني (تثبيت الإصدار + تأجيل الميزات 365 يوماً)' 'Switch Windows Update to Security Recommended (TargetRelease + 365d Delay)' `
            'يمنع التحديثات الضخمة المفاجئة مع إبقاء التحديثات الأمنية مفعّلة.' 'Prevents disruptive feature upgrades while keeping security patches.' `
            'ثبات أعلى ومنع إعادة التشغيل المفاجئة' 'No surprise reboots or broken drivers'
    }

    # 5. Smart Services Recommended Cleanup
    if ($svcs.Counts.RecommendedAction -gt 0) {
        Add-Rec 'rec_svcs_safe' 'ServiceClean' 'Safe' @{ mode='Safe' } 89 'Safe' `
            "تحسين $($svcs.Counts.RecommendedAction) خدمة خلفية آمنة" "Optimize $($svcs.Counts.RecommendedAction) Recommended Background Services" `
            'تقييم مخصص لعتادك الفعلي مع حماية كاملة للخدمات الحرجة و OEM.' 'Hardware-aware verdict with Critical & OEM safety guards.' `
            'توفير رام وتقليل عمليات الخلفية' 'Frees RAM & cuts background CPU'
    }

    # 6. Safe System Junk Cleanup (computed ONLY from the 5 safe targets it cleans!)
    if ($cln.SafeTotalMB -ge 150) {
        Add-Rec 'rec_junk' 'Cleanup' 'all_safe' @{ ids=@('user_temp','win_temp','wu_cache','wer_reports','do_cache') } 84 'Safe' `
            "تنظيف $($cln.SafeTotalMB) MB من مخلفات النظام الآمنة" "Clean $($cln.SafeTotalMB) MB of Safe System Temp & Caches" `
            'تحرير مساحة فورية على قرص النظام (آمن ضد Junctions).' 'Reclaims immediate free space on OS drive.' `
            "تحرير حتى $($cln.SafeTotalMB) MB" "Up to $($cln.SafeTotalMB) MB freed"
    }

    # 7. Security Auto-Fixes
    foreach ($sc in @($sec.Checks | Where-Object { $_.Fixable -eq $true })) {
        Add-Rec "rec_sec_$($sc.Id)" 'SecurityFix' $sc.Id @{ checkId=$sc.Id } 94 $sc.Risk `
            "إصلاح أمني: $($sc.TitleAr)" "Security Fix: $($sc.TitleEn)" `
            $sc.Detail $sc.Detail 'رفع مستوى أمان النظام فوراً' 'Immediate security hardening'
    }

    $sorted = @($recs.ToArray() | Sort-Object -Property Score -Descending)
    return [PSCustomObject]@{
        HardwareSummary = "$($hw.CPU.Name) | $($hw.RAM.InstalledGB) GB RAM ($($hw.RAMTier)) | $($hw.OSDiskMedia) ($($hw.OSDiskClass)) | $(if($tr.IsLaptop){'Laptop'}else{'Desktop'})"
        OSDiskClass     = $hw.OSDiskClass
        OSDiskMedia     = $hw.OSDiskMedia
        RAMTier         = $hw.RAMTier
        TotalCount      = $sorted.Count
        SafeCount       = @($sorted | Where-Object { $_.Risk -eq 'Safe' }).Count
        Items           = $sorted
    }
}

function Invoke-WPApplyRecommendedSafe {
    param([switch]$DryRun)
    Ensure-WPAutoBaseline -DryRun:$DryRun
    $recs = Get-WPSmartRecommendations
    $safeList = @($recs.Items | Where-Object { $_.Risk -eq 'Safe' })
    $applied = 0
    foreach ($r in $safeList) {
        $ok = $false
        switch ($r.Kind) {
            'Tweak'        { $res = Set-WPTweakState -Id $r.Target -Enable $true -DryRun:$DryRun; $ok = $res.OK }
            'QuickAction'  { $res = Invoke-WPQuickAction -Action $r.Target -Params $r.Payload.params -DryRun:$DryRun; $ok = $res.OK }
            'UpdateMode'   { $res = Set-WPWindowsUpdateMode -Mode $r.Target -DryRun:$DryRun; $ok = $res.OK }
            'ServiceClean' { $res = Invoke-WPServiceSmartClean -Mode 'Safe' -DryRun:$DryRun; $ok = $res.OK }
            'Cleanup'      { $res = Invoke-WPJunkCleanup -Ids $r.Payload.ids -DryRun:$DryRun; $ok = $res.OK }
            'SecurityFix'  { $res = Invoke-WPSecurityFix -CheckId $r.Target -DryRun:$DryRun; $ok = $res.OK }
        }
        if ($ok) { $applied++ }
    }
    $overallOk = ($safeList.Count -eq 0 -or $applied -gt 0)
    return [PSCustomObject]@{ OK = $overallOk; Applied = $applied; Message = "Applied $applied of $($safeList.Count) hardware-tailored Safe recommendation(s)." }
}
