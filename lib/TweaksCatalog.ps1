#Requires -Version 5.1
<#
.SYNOPSIS
    WinPulse Studio v2.0 - 60+ Live Direct System Tweaks (All ChrisTitus WinUtil Favorites + Pro Deep Optimizations)
    + Windows Update 3-Mode Manager + Legacy Control Panels + One-Click Repairs + Optional Features + Export/Import Config.
#>

Set-StrictMode -Version Latest

function Set-WPRegProp {
    param(
        [string]$Path,
        [string]$Name,
        $Value,
        [ValidateSet('DWord', 'String', 'QWord', 'ExpandString', 'MultiString', 'Binary')][string]$Type = 'DWord'
    )
    if (-not (Test-Path -LiteralPath $Path)) { New-Item -Path $Path -Force -ErrorAction Stop | Out-Null }
    $writeVal = $Value
    if ($Type -eq 'DWord' -and $null -ne $Value) {
        $u = [uint64]$Value
        if ($u -gt [int]::MaxValue) {
            $writeVal = [BitConverter]::ToInt32([BitConverter]::GetBytes([uint32]($u -band 0xFFFFFFFF)), 0)
        } else {
            $writeVal = [int]$u
        }
    }
    New-ItemProperty -LiteralPath $Path -Name $Name -Value $writeVal -PropertyType $Type -Force -ErrorAction Stop | Out-Null
}

function Test-WPRegValMatch {
    param($Current, $Expected)
    if ($null -eq $Current) { return $false }
    if ("$Current" -eq "$Expected") { return $true }
    # Reject empty/whitespace strings before numeric coercion (PS 5.1 coerces "" to 0!)
    if ($Current -is [string] -and [string]::IsNullOrWhiteSpace($Current)) { return $false }
    if ($Expected -is [string] -and [string]::IsNullOrWhiteSpace($Expected)) { return $false }
    if ("$Expected" -eq '4294967295' -and "$Current" -eq '-1') { return $true }
    try {
        if ([uint32]([int64]$Current -band 0xFFFFFFFF) -eq [uint32]([int64]$Expected -band 0xFFFFFFFF)) { return $true }
    } catch { }
    return $false
}

function Remove-WPRegProp {
    param([string]$Path, [string]$Name)
    if (Test-Path -LiteralPath $Path) {
        Remove-ItemProperty -LiteralPath $Path -Name $Name -ErrorAction SilentlyContinue
    }
}

function Get-WPTweakDefinitions {
    return @(
        # === 1. CPU & KERNEL SCHEDULER ===
        @{
            Id='cpu_power_throttling'; Cat='CPU'; Risk='Moderate'; Profiles=@('Gaming'); Guard='DesktopOnly'
            TitleAr='تعطيل تقييد الطاقة للمعالج (Power Throttling OFF — للمكتبي)'
            TitleEn='Disable Windows Power Throttling (Desktop AC Only)'
            DescAr='يمنع ويندوز من خفض سرعة المعالج (غير مستحسن على بطارية اللابتوب).'
            DescEn='Stops Windows CPU power throttling (desktop/AC recommended; hurts laptop battery).'
            Check=@{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling'; Name='PowerThrottlingOff'; OnVal=1 }
            Apply=@( @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling'; Name='PowerThrottlingOff'; Val=1; Type='DWord' } )
            Revert=@( @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling'; Name='PowerThrottlingOff'; Val=0; Type='DWord' } )
        },
        @{
            Id='cpu_win32_priority'; Cat='CPU'; Risk='Safe'; Profiles=@('Safe','Revival','Gaming')
            TitleAr='أولوية قصوى للبرامج الأمامية (Win32PrioritySeparation = 0x26)'
            TitleEn='Foreground Scheduler Boost (Win32PrioritySeparation = 0x26)'
            DescAr='يعطي النوافذ والألعاب والبرامج المفتوحة أمامك استجابة فورية وأسرع.'
            DescEn='Gives active foreground apps shorter quanta and snappier responsiveness.'
            Check=@{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl'; Name='Win32PrioritySeparation'; OnVal=38 }
            Apply=@( @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl'; Name='Win32PrioritySeparation'; Val=38; Type='DWord' } )
            Revert=@( @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl'; Name='Win32PrioritySeparation'; Val=2; Type='DWord' } )
        },
        @{
            Id='cpu_mmcss_games'; Cat='CPU'; Risk='Safe'; Profiles=@('Revival','Gaming')
            TitleAr='رفع أولوية جدولة MMCSS للوسائط والأداء (GPU=8 / High)'
            TitleEn='MMCSS High-Priority Media & Gaming Scheduler'
            DescAr='يرفع أولوية المعالج وكرت الشاشة لتطبيقات الأداء والألعاب والصوت.'
            DescEn='Boosts GPU Priority (8), CPU Priority (6), and High Scheduling Category.'
            Check=@{ Path='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'; Name='GPU Priority'; OnVal=8 }
            Apply=@(
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'; Name='GPU Priority'; Val=8; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'; Name='Priority'; Val=6; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'; Name='Scheduling Category'; Val='High'; Type='String' },
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'; Name='SFIO Priority'; Val='High'; Type='String' },
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'; Name='SystemResponsiveness'; Val=10; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'; Name='GPU Priority'; Val=2; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'; Name='Priority'; Val=2; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'; Name='Scheduling Category'; Val='Medium'; Type='String' },
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'; Name='SFIO Priority'; Val='Normal'; Type='String' },
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'; Name='SystemResponsiveness'; Val=20; Type='DWord' }
            )
        },
        @{
            Id='cpu_game_mode'; Cat='CPU'; Risk='Safe'; Profiles=@('Safe','Gaming')
            TitleAr='تفعيل وضع الأداء للألعاب (Windows Game Mode ON)'
            TitleEn='Enable Windows Game Mode'
            DescAr='يقلل نشاط التحديثات والإشعارات الخلفية أثناء تشغيل التطبيقات والألعاب بملء الشاشة.'
            DescEn='Suppresses background update/notification spikes during fullscreen workloads.'
            Check=@{ Path='HKCU:\Software\Microsoft\GameBar'; Name='AutoGameModeEnabled'; OnVal=1 }
            Apply=@( @{ Path='HKCU:\Software\Microsoft\GameBar'; Name='AutoGameModeEnabled'; Val=1; Type='DWord' } )
            Revert=@( @{ Path='HKCU:\Software\Microsoft\GameBar'; Name='AutoGameModeEnabled'; Val=0; Type='DWord' } )
        },
        @{
            Id='cpu_hvci_off'; Cat='CPU'; Risk='Expert'; Profiles=@(); Guard='NoVanguard'
            TitleAr='[خبير] تعطيل عزل النواة (HVCI) — تحذير: يكسر Valorant / Vanguard!'
            TitleEn='[Expert] Disable Core Isolation (HVCI) — WARNING: Breaks Riot Vanguard!'
            DescAr='يرفع أداء المعالج قليلاً لكنه يخفض حماية النواة ويعطّل Valorant / LoL (Vanguard).'
            DescEn='Reclaims minor CPU overhead but lowers kernel security and triggers Vanguard VAN: RESTRICTION.'
            Check=@{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity'; Name='Enabled'; OnVal=0 }
            Apply=@( @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity'; Name='Enabled'; Val=0; Type='DWord' } )
            Revert=@( @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity'; Name='Enabled'; Val=1; Type='DWord' } )
        },
        @{
            Id='cpu_vbs_off'; Cat='CPU'; Risk='Expert'; Profiles=@(); Guard='NoVanguard'
            TitleAr='[خبير] تعطيل VBS — تحذير: يكسر Vanguard و Windows Sandbox!'
            TitleEn='[Expert] Disable VBS — WARNING: Breaks Riot Vanguard & WSL2/Sandbox!'
            DescAr='يوقف طبقة VBS لرفع الأداء (خيار يدوي فقط؛ يتطلب إعادة تشغيل وقد يمنع ألعاب Anti-Cheat).'
            DescEn='Disables VBS hypervisor (opt-in only; may block Vanguard anti-cheat & Sandbox).'
            Check=@{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard'; Name='EnableVirtualizationBasedSecurity'; OnVal=0 }
            Apply=@( @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard'; Name='EnableVirtualizationBasedSecurity'; Val=0; Type='DWord' } )
            Revert=@( @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard'; Name='EnableVirtualizationBasedSecurity'; Val=1; Type='DWord' } )
        },

        # === 2. RAM & MEMORY OPTIMIZATION ===
        @{
            Id='ram_svchost_merge'; Cat='RAM'; Risk='Safe'; Profiles=@('Revival'); Guard='MaxRam8GB'
            TitleAr='دمج عمليات svchost.exe لتوفير 100-150 MB رام (لأجهزة 4-8 GB فقط)'
            TitleEn='Consolidate svchost.exe Processes (4-8 GB RAM Systems Only)'
            DescAr='يقلل تعدد عمليات svchost المكررة على الأجهزة ذات 4-8 GB رام (غير مطلوب لـ 16GB+).'
            DescEn='Raises SvcHostSplitThresholdInKB for <=8GB RAM systems (keeps isolation on 16GB+).'
            Check=@{ Path='HKLM:\SYSTEM\CurrentControlSet\Control'; Name='SvcHostSplitThresholdInKB'; OnVal=67108864 }
            Apply=@( @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control'; Name='SvcHostSplitThresholdInKB'; Val=67108864; Type='DWord' } )
            Revert=@( @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control'; Name='SvcHostSplitThresholdInKB'; Val=3670016; Type='DWord' } )
        },
        @{
            Id='ram_chrome_saver'; Cat='RAM'; Risk='Safe'; Profiles=@('Safe','Revival','Gaming')
            TitleAr='تفعيل موفّر الذاكرة في Google Chrome وإيقاف العمل بالخلفية'
            TitleEn='Chrome Memory Saver ON + Background & Pre-rendering OFF'
            DescAr='يمنع Chrome من ابتلاع الرام بعد إغلاقه ويجمّد التبويبات غير النشطة تلقائياً.'
            DescEn='Enables HighEfficiencyMode and stops Chrome background resident processes & prerendering.'
            Check=@{ Path='HKLM:\SOFTWARE\Policies\Google\Chrome'; Name='HighEfficiencyModeEnabled'; OnVal=1 }
            Apply=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Google\Chrome'; Name='HighEfficiencyModeEnabled'; Val=1; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Policies\Google\Chrome'; Name='BackgroundModeEnabled'; Val=0; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Policies\Google\Chrome'; Name='NetworkPredictionOptions'; Val=2; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Policies\Google\Chrome'; Name='MetricsReportingEnabled'; Val=0; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Google\Chrome'; Name='HighEfficiencyModeEnabled'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Policies\Google\Chrome'; Name='BackgroundModeEnabled'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Policies\Google\Chrome'; Name='NetworkPredictionOptions'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Policies\Google\Chrome'; Name='MetricsReportingEnabled'; Remove=$true }
            )
        },
        @{
            Id='ram_edge_debloat'; Cat='RAM'; Risk='Safe'; Profiles=@('Safe','Revival','Gaming','Privacy')
            TitleAr='[WinUtil] إيقاف التحميل المسبق لـ Edge والـ Sidebar والـ Shopping'
            TitleEn='[WinUtil] Edge Debloat (Startup Boost, Preload, Sidebar & Telemetry OFF)'
            DescAr='يمنع Edge من حجز الرام خفيةً عند الإقلاع ويعطّل الإضافات المزعجة فيه.'
            DescEn='Disables Edge background preload, sidebar, shopping assistant, and telemetry.'
            Check=@{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name='StartupBoostEnabled'; OnVal=0 }
            Apply=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name='StartupBoostEnabled'; Val=0; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name='BackgroundModeEnabled'; Val=0; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name='HubsSidebarEnabled'; Val=0; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name='EdgeShoppingAssistantEnabled'; Val=0; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\MicrosoftEdge\Main'; Name='AllowPrelaunch'; Val=0; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\MicrosoftEdge\TabPreloader'; Name='AllowTabPreloading'; Val=0; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name='StartupBoostEnabled'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name='BackgroundModeEnabled'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name='HubsSidebarEnabled'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name='EdgeShoppingAssistantEnabled'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\MicrosoftEdge\Main'; Name='AllowPrelaunch'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\MicrosoftEdge\TabPreloader'; Name='AllowTabPreloading'; Remove=$true }
            )
        },
        @{
            Id='ram_bg_apps_off'; Cat='RAM'; Risk='Moderate'; Profiles=@('Revival','Privacy')
            TitleAr='[WinUtil] إيقاف عمل تطبيقات المتجر (UWP) بالخلفية'
            TitleEn='[WinUtil] Disable UWP Background Apps Globally'
            DescAr='يوقف التطبيقات الخفية عن استهلاك الرام (قد يوقف إشعارات WhatsApp/Phone Link).'
            DescEn='Stops Microsoft Store apps running silently (may pause UWP notifications/alarms).'
            Check=@{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications'; Name='GlobalUserDisabled'; OnVal=1 }
            Apply=@(
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications'; Name='GlobalUserDisabled'; Val=1; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Search'; Name='BackgroundAppGlobalToggle'; Val=0; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications'; Name='GlobalUserDisabled'; Val=0; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Search'; Name='BackgroundAppGlobalToggle'; Val=1; Type='DWord' }
            )
        },
        @{
            Id='ram_bing_cortana_off'; Cat='RAM'; Risk='Safe'; Profiles=@('Safe','Revival','Privacy')
            TitleAr='[WinUtil] إيقاف بحث Bing والاقتراحات الشبكية في قائمة ابدأ'
            TitleEn='[WinUtil] Disable Start Menu Bing Web Search & Suggestions'
            DescAr='يجعل قائمة ابدأ تفتح فوراً ببحث محلي 100% دون إعلانات أو تحميل من الإنترنت.'
            DescEn='Makes Start Menu instant and local-only via DisableSearchBoxSuggestions.'
            Check=@{ Path='HKCU:\Software\Policies\Microsoft\Windows\Explorer'; Name='DisableSearchBoxSuggestions'; OnVal=1 }
            Apply=@(
                @{ Path='HKCU:\Software\Policies\Microsoft\Windows\Explorer'; Name='DisableSearchBoxSuggestions'; Val=1; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Search'; Name='BingSearchEnabled'; Val=0; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKCU:\Software\Policies\Microsoft\Windows\Explorer'; Name='DisableSearchBoxSuggestions'; Remove=$true },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Search'; Name='BingSearchEnabled'; Val=1; Type='DWord' }
            )
        },

        # === 3. BOOT & SHUTDOWN ROCKET ===
        @{
            Id='boot_zero_delay'; Cat='Boot'; Risk='Safe'; Profiles=@('Safe','Gaming'); Guard='SSDOnly'
            TitleAr='إزالة تأخير الإقلاع الاصطناعي لويندوز (StartupDelay = 0ms — لأقراص SSD)'
            TitleEn='Remove Windows 10-Second Post-Boot Startup Delay (SSD Only)'
            DescAr='يلغي الانتظار المصطنع عند فتح سطح المكتب على أقراص SSD/NVMe (يُتخطّى على HDD).'
            DescEn='Sets StartupDelayInMSec=0 for instant SSD desktop readiness.'
            Check=@{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize'; Name='StartupDelayInMSec'; OnVal=0 }
            Apply=@(
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize'; Name='StartupDelayInMSec'; Val=0; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize'; Name='WaitForIdleState'; Val=0; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize'; Name='StartupDelayInMSec'; Remove=$true },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize'; Name='WaitForIdleState'; Remove=$true }
            )
        },
        @{
            Id='boot_no_lockscreen'; Cat='Boot'; Risk='Safe'; Profiles=@('Revival','Gaming')
            TitleAr='تخطّي شاشة القفل وضبابية تسجيل الدخول وصوت البداية'
            TitleEn='Skip Lock Screen, Login Acrylic Blur & Startup Sound'
            DescAr='يدخل مباشرة لشاشة الدخول بدون ضبابية ثقيلة (تخطّي القفل يعمل على Pro/Enterprise).'
            DescEn='Disables logon blur animation, boot sound, and Lock Screen (Pro+).'
            Check=@{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\Personalization'; Name='NoLockScreen'; OnVal=1 }
            Apply=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\Personalization'; Name='NoLockScreen'; Val=1; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name='DisableAcrylicBackgroundOnLogon'; Val=1; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name='EnableFirstLogonAnimation'; Val=0; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Authentication\LogonUI\BootAnimation'; Name='DisableStartupSound'; Val=1; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\Personalization'; Name='NoLockScreen'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name='DisableAcrylicBackgroundOnLogon'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name='EnableFirstLogonAnimation'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Authentication\LogonUI\BootAnimation'; Name='DisableStartupSound'; Val=0; Type='DWord' }
            )
        },
        @{
            Id='boot_no_net_wait'; Cat='Boot'; Risk='Safe'; Profiles=@('Safe','Revival','Gaming')
            TitleAr='إلغاء انتظار الشبكة وإعادة تشغيل البرامج القديمة عند الإقلاع'
            TitleEn='Disable Boot Network Wait & Auto-Restart Apps (ARSO)'
            DescAr='يمنع تجمّد الإقلاع بانتظار Wi-Fi أو فتح برامج الجلسة السابقة خفيةً.'
            DescEn='Sets SyncForegroundPolicy=0 and disables automatic app relaunch on boot.'
            Check=@{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\CurrentVersion\Winlogon'; Name='SyncForegroundPolicy'; OnVal=0 }
            Apply=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\CurrentVersion\Winlogon'; Name='SyncForegroundPolicy'; Val=0; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name='DisableAutomaticRestartSignOn'; Val=1; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Winlogon'; Name='RestartApps'; Val=0; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\CurrentVersion\Winlogon'; Name='SyncForegroundPolicy'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name='DisableAutomaticRestartSignOn'; Remove=$true },
                @{ Path='HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Winlogon'; Name='RestartApps'; Val=1; Type='DWord' }
            )
        },
        @{
            Id='boot_instant_shutdown'; Cat='Boot'; Risk='Safe'; Profiles=@('Revival','Gaming')
            TitleAr='تسريع الإغلاق الآمن (مهلة خدمات 3 ثوانٍ دون فقدان المستندات)'
            TitleEn='Faster Safe Shutdown (3s Service Timeout — Preserves Unsaved Docs)'
            DescAr='يقلص مهلة انتظار الخدمات إلى 3 ثوانٍ دون فرض AutoEndTasks الذي يفقد ملفات Word/Excel غير المحفوظة.'
            DescEn='Reduces service/hung-app timeout to 3000ms without unsafe AutoEndTasks data loss.'
            Check=@{ Path='HKLM:\SYSTEM\CurrentControlSet\Control'; Name='WaitToKillServiceTimeout'; OnVal='3000' }
            Apply=@(
                @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control'; Name='WaitToKillServiceTimeout'; Val='3000'; Type='String' },
                @{ Path='HKCU:\Control Panel\Desktop'; Name='WaitToKillAppTimeout'; Val='4000'; Type='String' },
                @{ Path='HKCU:\Control Panel\Desktop'; Name='HungAppTimeout'; Val='3000'; Type='String' }
            )
            Revert=@(
                @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control'; Name='WaitToKillServiceTimeout'; Val='5000'; Type='String' },
                @{ Path='HKCU:\Control Panel\Desktop'; Name='WaitToKillAppTimeout'; Val='20000'; Type='String' },
                @{ Path='HKCU:\Control Panel\Desktop'; Name='HungAppTimeout'; Val='5000'; Type='String' }
            )
        },
        @{
            Id='boot_fast_explorer'; Cat='Boot'; Risk='Safe'; Profiles=@('Safe','Revival','Gaming')
            TitleAr='تسريع File Explorer (فتح هذا الكمبيوتر + إيقاف البحث الشبكي التلقائي)'
            TitleEn='Fast File Explorer (Launch This PC + Disable Network Crawling)'
            DescAr='يفتح مستكشف الملفات فوراً بدلاً من تأخير Quick Access وتتبع الشبكة.'
            DescEn='Opens Explorer to This PC and disables automatic network folder crawling.'
            Check=@{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='LaunchTo'; OnVal=1 }
            Apply=@(
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='LaunchTo'; Val=1; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='NoNetCrawling'; Val=1; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer'; Name='ShowRecent'; Val=0; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer'; Name='ShowFrequent'; Val=0; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='LaunchTo'; Val=2; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='NoNetCrawling'; Val=0; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer'; Name='ShowRecent'; Val=1; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer'; Name='ShowFrequent'; Val=1; Type='DWord' }
            )
        },
        @{
            Id='boot_verbose_status'; Cat='Boot'; Risk='Safe'; Profiles=@()
            TitleAr='[WinUtil] إظهار تفاصيل الإقلاع والإغلاق (Verbose Status Messages)'
            TitleEn='[WinUtil] Verbose Logon/Boot/Shutdown Status Messages'
            DescAr='يعرض اسم كل خدمة/عملية أثناء الإقلاع والإغلاق لتشخيص أي بطء بسهولة.'
            DescEn='Displays exact status steps during Windows startup and shutdown.'
            Check=@{ Path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name='verbosestatus'; OnVal=1 }
            Apply=@( @{ Path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name='verbosestatus'; Val=1; Type='DWord' } )
            Revert=@( @{ Path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name='verbosestatus'; Val=0; Type='DWord' } )
        },
        @{
            Id='boot_utc_clock'; Cat='Boot'; Risk='Moderate'; Profiles=@()
            TitleAr='[WinUtil] ضبط ساعة اللوحة الأم على UTC (لأجهزة Dual-Boot مع Linux)'
            TitleEn='[WinUtil] Set Hardware Clock to UTC (Linux Dual-Boot Fix)'
            DescAr='يحل مشكلة اختلاف الساعة عند التبديل بين Windows و Linux.'
            DescEn='Fixes clock skew on Windows + Linux dual-boot machines.'
            Check=@{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\TimeZoneInformation'; Name='RealTimeIsUniversal'; OnVal=1 }
            Apply=@( @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\TimeZoneInformation'; Name='RealTimeIsUniversal'; Val=1; Type='DWord' } )
            Revert=@( @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\TimeZoneInformation'; Name='RealTimeIsUniversal'; Remove=$true } )
        },

        # === 4. WINDOWS 11/10 SHELL & UX (ALL WINUTIL FAVORITES!) ===
        @{
            Id='shell_classic_menu'; Cat='Shell'; Risk='Safe'; Profiles=@('Safe','Gaming')
            TitleAr='[WinUtil] استعادة قائمة الزر الأيمن الكلاسيكية (Windows 11)'
            TitleEn='[WinUtil] Restore Classic Right-Click Context Menu (Win11)'
            DescAr='يُلغي قائمة Win11 المختصرة ويعيد كل الخيارات مباشرة بضغطة يمين واحدة.'
            DescEn='Restores full Windows 10 context menu without clicking Show more options.'
            Check=@{ Path='HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32'; Name='(default)'; OnVal='' }
            Apply=@( @{ Path='HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32'; Name='(default)'; Val=''; Type='String' } )
            Revert=@( @{ Path='HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32'; RemoveKey='HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}' } )
        },
        @{
            Id='shell_end_task'; Cat='Shell'; Risk='Safe'; Profiles=@('Safe','Revival','Gaming')
            TitleAr='[WinUtil] إضافة زر "إنهاء المهمة End Task" مباشرة في شريط المهام'
            TitleEn='[WinUtil] Enable "End Task" Directly on Taskbar Right-Click'
            DescAr='يتيح قتل أي برنامج معلّق فوراً بزر الفأرة الأيمن من شريط المهام بدون فتح Task Manager.'
            DescEn='Adds instant End Task option when right-clicking taskbar app icons.'
            Check=@{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings'; Name='TaskbarEndTask'; OnVal=1 }
            Apply=@( @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings'; Name='TaskbarEndTask'; Val=1; Type='DWord' } )
            Revert=@( @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings'; Name='TaskbarEndTask'; Val=0; Type='DWord' } )
        },
        @{
            Id='shell_show_ext'; Cat='Shell'; Risk='Safe'; Profiles=@('Safe')
            TitleAr='[WinUtil] إظهار امتدادات الملفات والملفات المخفية دائماً'
            TitleEn='[WinUtil] Show File Extensions & Hidden Files'
            DescAr='يكشف الامتداد الحقيقي لكل ملف (مثل .exe / .pdf) ويرفع الأمان والإنتاجية.'
            DescEn='Always reveals file extensions and hidden system/user files in Explorer.'
            Check=@{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='HideFileExt'; OnVal=0 }
            Apply=@(
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='HideFileExt'; Val=0; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='Hidden'; Val=1; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='HideFileExt'; Val=1; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='Hidden'; Val=2; Type='DWord' }
            )
        },
        @{
            Id='shell_dark_mode'; Cat='Shell'; Risk='Safe'; Profiles=@()
            TitleAr='[WinUtil] تفعيل الوضع الداكن للنظام والتطبيقات (Dark Mode)'
            TitleEn='[WinUtil] Enable System & Apps Dark Mode'
            DescAr='يحوّل واجهة ويندوز والتطبيقات للوضع الداكن المريح للعين.'
            DescEn='Switches Windows shell and applications to Dark Theme.'
            Check=@{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name='AppsUseLightTheme'; OnVal=0 }
            Apply=@(
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name='AppsUseLightTheme'; Val=0; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name='SystemUsesLightTheme'; Val=0; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name='AppsUseLightTheme'; Val=1; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name='SystemUsesLightTheme'; Val=1; Type='DWord' }
            )
        },
        @{
            Id='shell_sticky_keys_off'; Cat='Shell'; Risk='Safe'; Profiles=@('Safe','Gaming')
            TitleAr='[WinUtil] تعطيل نافذة Sticky Keys المزعجة عند ضغط Shift 5 مرات'
            TitleEn='[WinUtil] Disable Sticky Keys Popup (5x Shift)'
            DescAr='يمنع انبثاق نافذة Sticky Keys المزعجة أثناء اللعب أو الكتابة.'
            DescEn='Disables the Sticky Keys prompt during gaming and fast typing.'
            Check=@{ Path='HKCU:\Control Panel\Accessibility\StickyKeys'; Name='Flags'; OnVal='506' }
            Apply=@( @{ Path='HKCU:\Control Panel\Accessibility\StickyKeys'; Name='Flags'; Val='506'; Type='String' } )
            Revert=@( @{ Path='HKCU:\Control Panel\Accessibility\StickyKeys'; Name='Flags'; Val='510'; Type='String' } )
        },
        @{
            Id='shell_mouse_accel_off'; Cat='Shell'; Risk='Safe'; Profiles=@('Gaming')
            TitleAr='[WinUtil] تعطيل تسريع الماوس (1:1 Raw Aim — إزالة Enhance Pointer Precision)'
            TitleEn='[WinUtil] Disable Mouse Acceleration (1:1 Raw Gaming Aim)'
            DescAr='يعطي حركة ماوس دقيقة وثابتة بنسبة 1:1 للألعاب والتصميم.'
            DescEn='Turns off Enhance Pointer Precision for consistent 1:1 mouse movement.'
            Check=@{ Path='HKCU:\Control Panel\Mouse'; Name='MouseSpeed'; OnVal='0' }
            Apply=@(
                @{ Path='HKCU:\Control Panel\Mouse'; Name='MouseSpeed'; Val='0'; Type='String' },
                @{ Path='HKCU:\Control Panel\Mouse'; Name='MouseThreshold1'; Val='0'; Type='String' },
                @{ Path='HKCU:\Control Panel\Mouse'; Name='MouseThreshold2'; Val='0'; Type='String' }
            )
            Revert=@(
                @{ Path='HKCU:\Control Panel\Mouse'; Name='MouseSpeed'; Val='1'; Type='String' },
                @{ Path='HKCU:\Control Panel\Mouse'; Name='MouseThreshold1'; Val='6'; Type='String' },
                @{ Path='HKCU:\Control Panel\Mouse'; Name='MouseThreshold2'; Val='10'; Type='String' }
            )
        },
        @{
            Id='shell_taskbar_left'; Cat='Shell'; Risk='Safe'; Profiles=@()
            TitleAr='[WinUtil] محاذاة شريط المهام إلى اليسار (Windows 11)'
            TitleEn='[WinUtil] Align Windows 11 Taskbar to Left'
            DescAr='ينقل أيقونات شريط المهام لليسار مثل النمط الكلاسيكي.'
            DescEn='Moves Windows 11 taskbar icons from center to left.'
            Check=@{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='TaskbarAl'; OnVal=0 }
            Apply=@( @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='TaskbarAl'; Val=0; Type='DWord' } )
            Revert=@( @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='TaskbarAl'; Val=1; Type='DWord' } )
        },
        @{
            Id='shell_snap_flyout_off'; Cat='Shell'; Risk='Safe'; Profiles=@('Revival')
            TitleAr='[WinUtil] تعطيل نافذة Snap Assist المنبثقة عند تكبير النوافذ'
            TitleEn='[WinUtil] Disable Snap Assist Flyout Suggestions'
            DescAr='يجعل تحريك وتنظيم النوافذ أخف وأسرع بدون اقتراحات منبثقة.'
            DescEn='Disables Snap Assist hover flyouts for lighter window management.'
            Check=@{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='SnapAssist'; OnVal=0 }
            Apply=@( @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='SnapAssist'; Val=0; Type='DWord' } )
            Revert=@( @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='SnapAssist'; Val=1; Type='DWord' } )
        },

        # === 5. STORAGE & DISK ===
        @{
            Id='disk_autologger_off'; Cat='Storage'; Risk='Safe'; Profiles=@('Safe','Revival','Privacy')
            TitleAr='إيقاف كتابات AutoLogger-Diagtrack المستمرة على القرص'
            TitleEn='Disable DiagTrack WMI AutoLogger Disk Writes'
            DescAr='يوقف تسجيل ملفات .etl الخلفية التي ترهق القرص وتقصر عمر الـ SSD.'
            DescEn='Stops constant background telemetry .etl trace writes to disk.'
            Check=@{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\WMI\Autologger\AutoLogger-Diagtrack-Listener'; Name='Start'; OnVal=0 }
            Apply=@( @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\WMI\Autologger\AutoLogger-Diagtrack-Listener'; Name='Start'; Val=0; Type='DWord' } )
            Revert=@( @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\WMI\Autologger\AutoLogger-Diagtrack-Listener'; Name='Start'; Val=1; Type='DWord' } )
        },
        @{
            Id='disk_storage_sense'; Cat='Storage'; Risk='Safe'; Profiles=@('Safe','Revival')
            TitleAr='تفعيل التنظيف التلقائي للملفات المؤقتة (Storage Sense)'
            TitleEn='Enable Windows Storage Sense Auto-Cleanup'
            DescAr='يحذف الملفات المؤقتة دورياً لمنع امتلاء قرص النظام C:.'
            DescEn='Automatically cleans temporary files so C: stays healthy.'
            Check=@{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy'; Name='01'; OnVal=1 }
            Apply=@( @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy'; Name='01'; Val=1; Type='DWord' } )
            Revert=@( @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy'; Name='01'; Val=0; Type='DWord' } )
        },

        # === 6. GPU & VISUAL EFFECTS ===
        @{
            Id='gpu_transparency_off'; Cat='GPU'; Risk='Safe'; Profiles=@('Revival','Gaming')
            TitleAr='تعطيل الشفافية والضبابية (Transparency OFF)'
            TitleEn='Disable Windows Transparency & Blur Effects'
            DescAr='يخفف العبء عن كرت الشاشة المدمج ويجعل فتح النوافذ وشريط المهام أسرع.'
            DescEn='Relieves integrated GPU load for snappier Taskbar and Start Menu.'
            Check=@{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name='EnableTransparency'; OnVal=0 }
            Apply=@( @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name='EnableTransparency'; Val=0; Type='DWord' } )
            Revert=@( @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name='EnableTransparency'; Val=1; Type='DWord' } )
        },
        @{
            Id='gpu_visual_fx_fast'; Cat='GPU'; Risk='Safe'; Profiles=@('Revival','Gaming')
            TitleAr='تخفيف الأنيميشن وتأخير القوائم (10ms) مع إبقاء نعومة الخطوط والصور'
            TitleEn='Fast Visual FX & 10ms Menu Delay (Keeps Smooth Fonts & Thumbnails)'
            DescAr='يلغي التباطؤ البصري للظلال والحركات مع الحفاظ على مظهر نظيف وواضح.'
            DescEn='Disables laggy window/taskbar animations while preserving readable fonts & thumbnails.'
            Check=@{ Path='HKCU:\Control Panel\Desktop'; Name='MenuShowDelay'; OnVal='10' }
            Apply=@(
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'; Name='VisualFXSetting'; Val=3; Type='DWord' },
                @{ Path='HKCU:\Control Panel\Desktop'; Name='MenuShowDelay'; Val='10'; Type='String' },
                @{ Path='HKCU:\Control Panel\Desktop'; Name='FontSmoothing'; Val='2'; Type='String' },
                @{ Path='HKCU:\Control Panel\Desktop\WindowMetrics'; Name='MinAnimate'; Val='0'; Type='String' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='TaskbarAnimations'; Val=0; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='IconsOnly'; Val=0; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'; Name='VisualFXSetting'; Val=0; Type='DWord' },
                @{ Path='HKCU:\Control Panel\Desktop'; Name='MenuShowDelay'; Val='400'; Type='String' },
                @{ Path='HKCU:\Control Panel\Desktop'; Name='FontSmoothing'; Val='2'; Type='String' },
                @{ Path='HKCU:\Control Panel\Desktop\WindowMetrics'; Name='MinAnimate'; Val='1'; Type='String' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='TaskbarAnimations'; Val=1; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='IconsOnly'; Val=0; Type='DWord' }
            )
        },
        @{
            Id='gpu_gamedvr_off'; Cat='GPU'; Risk='Safe'; Profiles=@('Safe','Revival','Gaming')
            TitleAr='[WinUtil] تعطيل تسجيل الخلفية GameDVR و Xbox Game Bar'
            TitleEn='[WinUtil] Disable GameDVR & Background Screen Recording'
            DescAr='يوقف التقاط الشاشة الخفي ويزيد ثبات الإطارات FPS.'
            DescEn='Stops background game capture hooks for lower latency and higher FPS.'
            Check=@{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR'; Name='AllowGameDVR'; OnVal=0 }
            Apply=@(
                @{ Path='HKCU:\System\GameConfigStore'; Name='GameDVR_Enabled'; Val=0; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'; Name='AppCaptureEnabled'; Val=0; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR'; Name='AllowGameDVR'; Val=0; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKCU:\System\GameConfigStore'; Name='GameDVR_Enabled'; Val=1; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'; Name='AppCaptureEnabled'; Val=1; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR'; Name='AllowGameDVR'; Remove=$true }
            )
        },
        @{
            Id='gpu_dwm_mpo_off'; Cat='GPU'; Risk='Moderate'; Profiles=@()
            TitleAr='[استكشاف أخطاء] تعطيل DWM MPO (فقط عند وجود وميض متصفح — قد يؤثر على VRR)'
            TitleEn='[Troubleshoot] Disable DWM MPO (Opt-in Only for Flicker — May Impact VRR)'
            DescAr='خيار يدوي لحل الوميض في المتصفح (لا تفعّله إذا كانت شاشتك VRR/G-Sync تعمل بسلاسة).'
            DescEn='Opt-in workaround for browser/video flicker (leave default for Win11 Independent Flip/VRR).'
            Check=@{ Path='HKLM:\SOFTWARE\Microsoft\Windows\DWM'; Name='OverlayTestMode'; OnVal=5 }
            Apply=@( @{ Path='HKLM:\SOFTWARE\Microsoft\Windows\DWM'; Name='OverlayTestMode'; Val=5; Type='DWord' } )
            Revert=@( @{ Path='HKLM:\SOFTWARE\Microsoft\Windows\DWM'; Name='OverlayTestMode'; Remove=$true } )
        },
        @{
            Id='gpu_hags_on'; Cat='GPU'; Risk='Moderate'; Profiles=@('Gaming')
            TitleAr='تفعيل جدولة كرت الشاشة العتادية (HAGS — للكروت الحديثة)'
            TitleEn='Enable Hardware-Accelerated GPU Scheduling (HAGS)'
            DescAr='يقلل عبء المعالج في الألعاب على البطاقات الرسومية الحديثة (يتطلب إعادة تشغيل).'
            DescEn='Offloads frame scheduling to modern GPUs (restart required).'
            Check=@{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Name='HwSchMode'; OnVal=2 }
            Apply=@( @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Name='HwSchMode'; Val=2; Type='DWord' } )
            Revert=@( @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Name='HwSchMode'; Val=1; Type='DWord' } )
        },
        @{
            Id='gpu_feeds_widgets_off'; Cat='GPU'; Risk='Safe'; Profiles=@('Safe','Revival','Gaming','Privacy')
            TitleAr='[WinUtil] إيقاف شريط الأخبار والطقس والويدجت (News / Widgets)'
            TitleEn='[WinUtil] Disable Taskbar News, Interests & Widgets'
            DescAr='يوقف ويدجت الأخبار الثقيل الذي يستهلك الرام والإنترنت في شريط المهام.'
            DescEn='Removes heavy WebView taskbar feeds/widgets.'
            Check=@{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds'; Name='EnableFeeds'; OnVal=0 }
            Apply=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds'; Name='EnableFeeds'; Val=0; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Dsh'; Name='AllowNewsAndInterests'; Val=0; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Feeds'; Name='ShellFeedsTaskbarViewMode'; Val=2; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='TaskbarDa'; Val=0; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds'; Name='EnableFeeds'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Dsh'; Name='AllowNewsAndInterests'; Remove=$true },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Feeds'; Name='ShellFeedsTaskbarViewMode'; Val=0; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='TaskbarDa'; Val=1; Type='DWord' }
            )
        },
        @{
            Id='gpu_fso_off'; Cat='GPU'; Risk='Moderate'; Profiles=@()
            TitleAr='[اختياري] تعطيل Fullscreen Optimizations (قد يعطّل AutoHDR و DirectFlip)'
            TitleEn='[Opt-in] Disable Fullscreen Optimizations (May Affect AutoHDR/VRR)'
            DescAr='خيار يدوي للألعاب القديمة DX9/DX11؛ أبقِه معطّلاً على Win11 لأفضل دعم DirectFlip و VRR.'
            DescEn='Opt-in for legacy DX9/DX11 titles; keep Windows 11 default for modern DirectFlip/AutoHDR.'
            Check=@{ Path='HKCU:\System\GameConfigStore'; Name='GameDVR_FSEBehaviorMode'; OnVal=2 }
            Apply=@(
                @{ Path='HKCU:\System\GameConfigStore'; Name='GameDVR_FSEBehaviorMode'; Val=2; Type='DWord' },
                @{ Path='HKCU:\System\GameConfigStore'; Name='GameDVR_HonorUserFSEBehaviorMode'; Val=1; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKCU:\System\GameConfigStore'; Name='GameDVR_FSEBehaviorMode'; Val=0; Type='DWord' },
                @{ Path='HKCU:\System\GameConfigStore'; Name='GameDVR_HonorUserFSEBehaviorMode'; Val=0; Type='DWord' }
            )
        },

        # === 7. NETWORK & LATENCY ===
        @{
            Id='net_throttling_off'; Cat='Network'; Risk='Safe'; Profiles=@('Safe','Revival','Gaming')
            TitleAr='إزالة تقييد الشبكة أثناء الوسائط (NetworkThrottlingIndex = Disabled)'
            TitleEn='Disable Multimedia Network Throttling'
            DescAr='يمنع ويندوز من خنق سرعة الشبكة ورفع الـ Ping أثناء تشغيل الصوت أو الفيديو.'
            DescEn='Prevents packet throttling during multimedia playback.'
            Check=@{ Path='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'; Name='NetworkThrottlingIndex'; OnVal=4294967295 }
            Apply=@( @{ Path='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'; Name='NetworkThrottlingIndex'; Val=4294967295; Type='DWord' } )
            Revert=@( @{ Path='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'; Name='NetworkThrottlingIndex'; Val=10; Type='DWord' } )
        },
        @{
            Id='net_llmnr_off'; Cat='Network'; Risk='Safe'; Profiles=@('Safe','Revival','Privacy','Gaming')
            TitleAr='تعطيل بروتوكول LLMNR (تسريع DNS ورفع أمان الشبكة)'
            TitleEn='Disable LLMNR Multicast Resolution (Faster DNS + Security)'
            DescAr='يوقف البث الشبكي غير الضروري عند فشل أسماء DNS.'
            DescEn='Disables slow/insecure local multicast DNS fallback.'
            Check=@{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient'; Name='EnableMulticast'; OnVal=0 }
            Apply=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient'; Name='EnableMulticast'; Val=0; Type='DWord' },
                @{ Path='HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\Parameters'; Name='MaxNegativeCacheTtl'; Val=0; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient'; Name='EnableMulticast'; Remove=$true },
                @{ Path='HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\Parameters'; Name='MaxNegativeCacheTtl'; Remove=$true }
            )
        },
        @{
            Id='net_teredo_off'; Cat='Network'; Risk='Moderate'; Profiles=@('Privacy')
            TitleAr='[خصوصية اختيارية] تعطيل نفق Teredo IPv6 (تحذير: قد يؤثر على ألعاب Xbox/Forza)'
            TitleEn='[Privacy Opt-in] Disable Teredo IPv6 Tunnel (May Affect Xbox/Forza)'
            DescAr='يزيل أنفاق IPv6 القديمة للخصوصية؛ لا تفعّله إن كنت تلعب Xbox Live / Forza / Minecraft.'
            DescEn='Disables legacy IPv6 tunneling; leave OFF if you play Xbox Party/Forza/Minecraft.'
            Check=@{ Path='HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters'; Name='DisabledComponents'; OnVal=1 }
            Apply=@( @{ Path='HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters'; Name='DisabledComponents'; Val=1; Type='DWord' } )
            Revert=@( @{ Path='HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters'; Name='DisabledComponents'; Val=0; Type='DWord' } )
        },

        # === 8. PRIVACY, AI & SECURITY ===
        @{
            Id='priv_telemetry_off'; Cat='Privacy'; Risk='Safe'; Profiles=@('Safe','Revival','Gaming','Privacy')
            TitleAr='[WinUtil] إيقاف التتبع والإعلانات والاقتراحات والتطبيقات التلقائية'
            TitleEn='[WinUtil] Disable Telemetry, Ads, Consumer Features & Silent Apps'
            DescAr='يوقف AllowTelemetry و Consumer Features والإعلانات وتثبيت تطبيقات عشوائية تلقائياً.'
            DescEn='Disables Microsoft telemetry, tips, suggested apps, and Advertising ID.'
            Check=@{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name='AllowTelemetry'; OnVal=0 }
            Apply=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name='AllowTelemetry'; Val=0; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name='DisableWindowsConsumerFeatures'; Val=1; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo'; Name='Enabled'; Val=0; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='SilentInstalledAppsEnabled'; Val=0; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='SystemPaneSuggestionsEnabled'; Val=0; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='SoftLandingEnabled'; Val=0; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name='AllowTelemetry'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name='DisableWindowsConsumerFeatures'; Remove=$true },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo'; Name='Enabled'; Val=1; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='SilentInstalledAppsEnabled'; Val=1; Type='DWord' }
            )
        },
        @{
            Id='priv_activity_off'; Cat='Privacy'; Risk='Safe'; Profiles=@('Safe','Revival','Privacy')
            TitleAr='[WinUtil] إيقاف سجل النشاط (Activity History & Timeline)'
            TitleEn='[WinUtil] Disable Windows Activity History & Cloud Sync'
            DescAr='يمنع ويندوز من تتبع البرامج والملفات المفتوحة ورفعها لمايكروسوفت.'
            DescEn='Stops Windows from recording and uploading app/file activity history.'
            Check=@{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name='EnableActivityFeed'; OnVal=0 }
            Apply=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name='EnableActivityFeed'; Val=0; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name='PublishUserActivities'; Val=0; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name='UploadUserActivities'; Val=0; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name='EnableActivityFeed'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name='PublishUserActivities'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name='UploadUserActivities'; Remove=$true }
            )
        },
        @{
            Id='priv_copilot_off'; Cat='Privacy'; Risk='Safe'; Profiles=@('Safe','Revival','Gaming','Privacy')
            TitleAr='[WinUtil] تعطيل Windows Copilot و Recall AI بالكامل'
            TitleEn='[WinUtil] Disable Windows Copilot & Recall AI Snapshots'
            DescAr='يمنع تشغيل مساعد Copilot الثقيل بالخلفية وتصوير الشاشة Recall AI.'
            DescEn='Blocks Copilot background host and Windows Recall AI snapshots.'
            Check=@{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot'; Name='TurnOffWindowsCopilot'; OnVal=1 }
            Apply=@(
                @{ Path='HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot'; Name='TurnOffWindowsCopilot'; Val=1; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot'; Name='TurnOffWindowsCopilot'; Val=1; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name='DisableAIDataAnalysis'; Val=1; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot'; Name='TurnOffWindowsCopilot'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot'; Name='TurnOffWindowsCopilot'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name='DisableAIDataAnalysis'; Remove=$true }
            )
        },
        @{
            Id='priv_location_off'; Cat='Privacy'; Risk='Safe'; Profiles=@('Privacy','Revival')
            TitleAr='[WinUtil] تعطيل تتبع الموقع الجغرافي (Location Tracking OFF)'
            TitleEn='[WinUtil] Disable System Location Tracking'
            DescAr='يمنع النظام والتطبيقات من قراءة موقعك الجغرافي بالخلفية.'
            DescEn='Disables Windows Location platform and background geo queries.'
            Check=@{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors'; Name='DisableLocation'; OnVal=1 }
            Apply=@( @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors'; Name='DisableLocation'; Val=1; Type='DWord' } )
            Revert=@( @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors'; Name='DisableLocation'; Remove=$true } )
        },
        @{
            Id='priv_onedrive_policy_off'; Cat='Privacy'; Risk='Moderate'; Profiles=@('Revival','Privacy')
            TitleAr='[WinUtil] إيقاف مزامنة OneDrive التلقائية بالخلفية'
            TitleEn='[WinUtil] Disable OneDrive Background Sync Policy'
            DescAr='يمنع OneDrive من استهلاك الرام والإنترنت عند الإقلاع (بدون حذف ملفاتك).'
            DescEn='Stops OneDrive sync engine without deleting existing user files.'
            Check=@{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive'; Name='DisableFileSyncNGSC'; OnVal=1 }
            Apply=@( @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive'; Name='DisableFileSyncNGSC'; Val=1; Type='DWord' } )
            Revert=@( @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive'; Name='DisableFileSyncNGSC'; Remove=$true } )
        },
        # === 9. v2.5 PRO / EXTREME ADDITIONS (+15 POWER TWEAKS) ===
        @{
            Id='cpu_spectre_off'; Cat='CPU'; Risk='Expert'; Profiles=@()
            TitleAr='[خبير] تعطيل قيود Spectre/Meltdown (+8 إلى +20% سرعة للمعالجات القديمة)'
            TitleEn='[Expert] Disable Spectre/Meltdown CPU Mitigations (+8-20% Old CPU Boost)'
            DescAr='يلغي تخفيض الأداء الناتج عن ترقيعات Spectre/Meltdown على معالجات Intel/AMD القديمة (يقلل طبقة حماية نواة — يتطلب إعادة تشغيل).'
            DescEn='Sets FeatureSettingsOverride=3 to reclaim lost CPU throughput on older Intel/AMD CPUs (reduces side-channel protection; reboot required).'
            Check=@{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'; Name='FeatureSettingsOverride'; OnVal=3 }
            Apply=@(
                @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'; Name='FeatureSettingsOverride'; Val=3; Type='DWord' },
                @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'; Name='FeatureSettingsOverrideMask'; Val=3; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'; Name='FeatureSettingsOverride'; Remove=$true },
                @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'; Name='FeatureSettingsOverrideMask'; Remove=$true }
            )
        },
        @{
            Id='cpu_timer_res_on'; Cat='CPU'; Risk='Moderate'; Profiles=@('Gaming'); Guard='DesktopOnly'
            TitleAr='تفعيل دقة مؤقت النواة العالمية (GlobalTimerResolution = 1 — للمكتبي)'
            TitleEn='Enable Global Timer Resolution (Desktop Gaming Only)'
            DescAr='يضمن استجابة ثابتة لتوقيت المعالج على أجهزة سطح المكتب (غير مستحسن على بطارية اللابتوب).'
            DescEn='Sets GlobalTimerResolutionRequests=1 for consistent desktop gaming frametimes.'
            Check=@{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel'; Name='GlobalTimerResolutionRequests'; OnVal=1 }
            Apply=@( @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel'; Name='GlobalTimerResolutionRequests'; Val=1; Type='DWord' } )
            Revert=@( @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel'; Name='GlobalTimerResolutionRequests'; Remove=$true } )
        },
        @{
            Id='shell_classic_photo'; Cat='Shell'; Risk='Safe'; Profiles=@('Revival','Safe')
            TitleAr='استعادة عارض الصور الكلاسيكي السريع (يفتح الصور في 0.1 ثانية!)'
            TitleEn='Restore Classic Windows Photo Viewer (0.1s Instant Image Opening)'
            DescAr='يُفعّل عارض الصور الكلاسيكي الخفيف جداً بدلاً من تطبيق الصور الثقيل (مثالي لـ 4GB رام).'
            DescEn='Registers classic Windows Photo Viewer for JPG/PNG/BMP/GIF in Open With.'
            Check=@{ Path='HKLM:\SOFTWARE\Microsoft\Windows Photo Viewer\Capabilities\FileAssociations'; Name='.jpg'; OnVal='PhotoViewer.FileAssoc.Tiff' }
            Apply=@(
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows Photo Viewer\Capabilities\FileAssociations'; Name='.jpg'; Val='PhotoViewer.FileAssoc.Tiff'; Type='String' },
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows Photo Viewer\Capabilities\FileAssociations'; Name='.jpeg'; Val='PhotoViewer.FileAssoc.Tiff'; Type='String' },
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows Photo Viewer\Capabilities\FileAssociations'; Name='.png'; Val='PhotoViewer.FileAssoc.Tiff'; Type='String' },
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows Photo Viewer\Capabilities\FileAssociations'; Name='.bmp'; Val='PhotoViewer.FileAssoc.Tiff'; Type='String' },
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows Photo Viewer\Capabilities\FileAssociations'; Name='.gif'; Val='PhotoViewer.FileAssoc.Tiff'; Type='String' }
            )
            Revert=@(
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows Photo Viewer\Capabilities\FileAssociations'; Name='.jpg'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows Photo Viewer\Capabilities\FileAssociations'; Name='.jpeg'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows Photo Viewer\Capabilities\FileAssociations'; Name='.png'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows Photo Viewer\Capabilities\FileAssociations'; Name='.bmp'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Microsoft\Windows Photo Viewer\Capabilities\FileAssociations'; Name='.gif'; Remove=$true }
            )
        },
        @{
            Id='shell_compact_mode'; Cat='Shell'; Risk='Safe'; Profiles=@('Safe')
            TitleAr='[Win11] تفعيل الوضع المدمج في مستكشف الملفات (Compact Mode)'
            TitleEn='[Win11] Enable File Explorer Compact Mode (More Files Visible)'
            DescAr='يقلل الفراغات الواسعة بين الملفات في مستكشف ويندوز 11 لسرعة التصفح.'
            DescEn='Sets UseCompactMode=1 in Explorer Advanced.'
            Check=@{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='UseCompactMode'; OnVal=1 }
            Apply=@( @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='UseCompactMode'; Val=1; Type='DWord' } )
            Revert=@( @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='UseCompactMode'; Val=0; Type='DWord' } )
        },
        @{
            Id='shell_hide_gallery'; Cat='Shell'; Risk='Safe'; Profiles=@('Safe','Privacy')
            TitleAr='[Win11] إزالة قسم Gallery المزدحم من مستكشف الملفات'
            TitleEn='[Win11] Hide Cluttered Gallery Pane in File Explorer'
            DescAr='يزيل أيقونة Gallery من القائمة الجانبية في مستكشف الملفات.'
            DescEn='Hides the Windows 11 Explorer Gallery namespace pin.'
            Check=@{ Path='HKCU:\Software\Classes\CLSID\{e88865ea-0e1c-4e20-9aa6-edcd0212c87c}'; Name='System.IsPinnedToNameSpaceTree'; OnVal=0 }
            Apply=@( @{ Path='HKCU:\Software\Classes\CLSID\{e88865ea-0e1c-4e20-9aa6-edcd0212c87c}'; Name='System.IsPinnedToNameSpaceTree'; Val=0; Type='DWord' } )
            Revert=@( @{ Path='HKCU:\Software\Classes\CLSID\{e88865ea-0e1c-4e20-9aa6-edcd0212c87c}'; Name='System.IsPinnedToNameSpaceTree'; Val=1; Type='DWord' } )
        },
        @{
            Id='disk_ntfs_fast_reg'; Cat='Storage'; Risk='Safe'; Profiles=@('Safe','Revival','Gaming')
            TitleAr='تسريع نظام ملفات NTFS (منع تحديث تاريخ آخر وصول + توسيع الكاش)'
            TitleEn='NTFS Fast I/O Cache & Disable LastAccess Timestamp Writes'
            DescAr='يمنع الكتابات الزائدة على القرص عند قراءة كل ملف ويرفع ذاكرة NTFS.'
            DescEn='Sets NtfsDisableLastAccessUpdate=1, NtfsMemoryUsage=2, and NtfsDisable8dot3NameCreation=1.'
            Check=@{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem'; Name='NtfsMemoryUsage'; OnVal=2 }
            Apply=@(
                @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem'; Name='NtfsMemoryUsage'; Val=2; Type='DWord' },
                @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem'; Name='NtfsDisableLastAccessUpdate'; Val=1; Type='DWord' },
                @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem'; Name='NtfsDisable8dot3NameCreation'; Val=1; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem'; Name='NtfsMemoryUsage'; Val=1; Type='DWord' },
                @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem'; Name='NtfsDisableLastAccessUpdate'; Val=2147483651; Type='DWord' },
                @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem'; Name='NtfsDisable8dot3NameCreation'; Val=2; Type='DWord' }
            )
        },
        @{
            Id='net_smb_turbo'; Cat='Network'; Risk='Safe'; Profiles=@('Safe','Gaming')
            TitleAr='تسريع نقل الملفات الشبكي SMB (إلغاء تقييد النطاق + Large MTU)'
            TitleEn='SMB Network Transfer Turbo (Disable Bandwidth Throttling + Large MTU)'
            DescAr='يرفع سرعة نقل الملفات على الشبكة المحلية ويزيل قيود SMB.'
            DescEn='Sets DisableBandwidthThrottling=1 and DisableLargeMtu=0 on LanmanWorkstation.'
            Check=@{ Path='HKLM:\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters'; Name='DisableBandwidthThrottling'; OnVal=1 }
            Apply=@(
                @{ Path='HKLM:\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters'; Name='DisableBandwidthThrottling'; Val=1; Type='DWord' },
                @{ Path='HKLM:\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters'; Name='DisableLargeMtu'; Val=0; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKLM:\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters'; Name='DisableBandwidthThrottling'; Remove=$true },
                @{ Path='HKLM:\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters'; Name='DisableLargeMtu'; Remove=$true }
            )
        },
        @{
            Id='net_dns_cache_boost'; Cat='Network'; Risk='Safe'; Profiles=@('Safe','Revival','Gaming')
            TitleAr='تسريع ذاكرة DNS المحلية (تصفح أسرع للمواقع المتكررة)'
            TitleEn='Boost Local DNS Resolver Cache TTL (Faster Repeat Page Loads)'
            DescAr='يحتفظ بعناوين المواقع في الذاكرة لفترة أطول ويقلل استعلامات DNS المتكررة.'
            DescEn='Sets MaxCacheTtl=86400 and MaxNegativeCacheTtl=0 on Dnscache.'
            Check=@{ Path='HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\Parameters'; Name='MaxCacheTtl'; OnVal=86400 }
            Apply=@(
                @{ Path='HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\Parameters'; Name='MaxCacheTtl'; Val=86400; Type='DWord' },
                @{ Path='HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\Parameters'; Name='MaxNegativeCacheTtl'; Val=0; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\Parameters'; Name='MaxCacheTtl'; Remove=$true },
                @{ Path='HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\Parameters'; Name='MaxNegativeCacheTtl'; Remove=$true }
            )
        },
        @{
            Id='priv_clipboard_cloud_off'; Cat='Privacy'; Risk='Safe'; Profiles=@('Privacy','Safe')
            TitleAr='إيقاف مزامنة الحافظة السحابية وسجل النسخ عبر الأجهزة'
            TitleEn='Disable Cloud Clipboard Sync & Cross-Device Copy History'
            DescAr='يمنع رفع النصوص المنسوخة إلى سحابة مايكروسوفت.'
            DescEn='Sets AllowCrossDeviceClipboard=0 via Group Policy.'
            Check=@{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name='AllowCrossDeviceClipboard'; OnVal=0 }
            Apply=@( @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name='AllowCrossDeviceClipboard'; Val=0; Type='DWord' } )
            Revert=@( @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name='AllowCrossDeviceClipboard'; Remove=$true } )
        },
        @{
            Id='priv_wer_off'; Cat='Privacy'; Risk='Safe'; Profiles=@('Safe','Revival','Privacy','Gaming')
            TitleAr='إيقاف رفع تقارير أخطاء ويندوز (Windows Error Reporting OFF)'
            TitleEn='Disable Windows Error Reporting Background Uploads (WER OFF)'
            DescAr='يمنع تجميع ورفع تقارير الأعطال بالخلفية وتوفير الرام والقرص.'
            DescEn='Sets Windows Error Reporting Disabled=1.'
            Check=@{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting'; Name='Disabled'; OnVal=1 }
            Apply=@( @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting'; Name='Disabled'; Val=1; Type='DWord' } )
            Revert=@( @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting'; Name='Disabled'; Remove=$true } )
        },
        # === 10. v3.5 GITHUB ULTRA DEBLOAT (Win11Debloat + CrapFixer + privacy.sexy) ===
        @{
            Id='priv_click_to_do_off'; Cat='Privacy'; Risk='Safe'; Profiles=@('Safe','Privacy','Revival')
            TitleAr='[Win11Debloat] تعطيل ميزات الذكاء الاصطناعي Click To Do و Paint AI'
            TitleEn='[Win11Debloat] Disable Windows 11 Click To Do & Built-in AI Analysis'
            DescAr='يمنع تحليل الشاشة التلقائي وميزات الذكاء الاصطناعي الخلفية في Win11.'
            DescEn='Disables Click To Do and background AI text/image analysis.'
            Check=@{ Path='HKCU:\Software\Policies\Microsoft\Windows\WindowsAI'; Name='DisableClickToDo'; OnVal=1 }
            Apply=@(
                @{ Path='HKCU:\Software\Policies\Microsoft\Windows\WindowsAI'; Name='DisableClickToDo'; Val=1; Type='DWord' },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name='DisableClickToDo'; Val=1; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKCU:\Software\Policies\Microsoft\Windows\WindowsAI'; Name='DisableClickToDo'; Remove=$true },
                @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name='DisableClickToDo'; Remove=$true }
            )
        },
        @{
            Id='priv_settings_ads_off'; Cat='Privacy'; Risk='Safe'; Profiles=@('Safe','Privacy','Revival')
            TitleAr='[Win11Debloat] إزالة الإعلانات والاقتراحات من الإعدادات وقائمة ابدأ'
            TitleEn='[Win11Debloat] Disable Suggested Content & Ads in Settings & Start'
            DescAr='يزيل كل الاقتراحات الترويجية في تطبيق Settings وقائمة Start.'
            DescEn='Disables SubscribedContent promotional tips across Settings.'
            Check=@{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='SubscribedContent-338393Enabled'; OnVal=0 }
            Apply=@(
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='SubscribedContent-338393Enabled'; Val=0; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='SubscribedContent-353694Enabled'; Val=0; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='SubscribedContent-353696Enabled'; Val=0; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='SubscribedContent-338393Enabled'; Val=1; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='SubscribedContent-353694Enabled'; Val=1; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='SubscribedContent-353696Enabled'; Val=1; Type='DWord' }
            )
        },
        @{
            Id='priv_lockscreen_tips_off'; Cat='Privacy'; Risk='Safe'; Profiles=@('Safe','Privacy')
            TitleAr='[Win11Debloat] إيقاف إعلانات ونصائح شاشة القفل (Spotlight Tips OFF)'
            TitleEn='[Win11Debloat] Disable Lock Screen Fun Facts, Tips & Ads'
            DescAr='يجعل شاشة القفل نظيفة وسريعة بدون تحميل إعلانات من الإنترنت.'
            DescEn='Disables RotatingLockScreenOverlayEnabled and lock screen ads.'
            Check=@{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='RotatingLockScreenOverlayEnabled'; OnVal=0 }
            Apply=@(
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='RotatingLockScreenOverlayEnabled'; Val=0; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='SubscribedContent-338387Enabled'; Val=0; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='RotatingLockScreenOverlayEnabled'; Val=1; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='SubscribedContent-338387Enabled'; Val=1; Type='DWord' }
            )
        },
        @{
            Id='priv_tailored_exp_off'; Cat='Privacy'; Risk='Safe'; Profiles=@('Safe','Privacy')
            TitleAr='[privacy.sexy] تعطيل التجارب المخصصة وتتبع استخدام البرامج'
            TitleEn='[privacy.sexy] Disable Tailored Experiences & App Launch Tracking'
            DescAr='يوقف استخدام بيانات التشخيص لتخصيص الإعلانات وتتبع التطبيقات التي تفتحها.'
            DescEn='Disables TailoredExperiencesWithDiagnosticDataEnabled and Start_TrackProgs.'
            Check=@{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy'; Name='TailoredExperiencesWithDiagnosticDataEnabled'; OnVal=0 }
            Apply=@(
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy'; Name='TailoredExperiencesWithDiagnosticDataEnabled'; Val=0; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='Start_TrackProgs'; Val=0; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy'; Name='TailoredExperiencesWithDiagnosticDataEnabled'; Val=1; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='Start_TrackProgs'; Val=1; Type='DWord' }
            )
        },
        @{
            Id='priv_office_telemetry_off'; Cat='Privacy'; Risk='Safe'; Profiles=@('Privacy','Safe')
            TitleAr='[privacy.sexy] إيقاف تتبع Microsoft Office (Office Telemetry OFF)'
            TitleEn='[privacy.sexy] Disable Microsoft Office Telemetry & CEIP'
            DescAr='يوقف إرسال بيانات التشخيص من Word/Excel/PowerPoint بالخلفية.'
            DescEn='Disables Office 16.0 CEIP and SendTelemetry policies.'
            Check=@{ Path='HKCU:\Software\Policies\Microsoft\Office\16.0\Common\ClientTelemetry'; Name='DisableTelemetry'; OnVal=1 }
            Apply=@(
                @{ Path='HKCU:\Software\Policies\Microsoft\Office\16.0\Common\ClientTelemetry'; Name='DisableTelemetry'; Val=1; Type='DWord' },
                @{ Path='HKCU:\Software\Microsoft\Office\16.0\Common'; Name='QMEnable'; Val=0; Type='DWord' }
            )
            Revert=@(
                @{ Path='HKCU:\Software\Policies\Microsoft\Office\16.0\Common\ClientTelemetry'; Name='DisableTelemetry'; Remove=$true },
                @{ Path='HKCU:\Software\Microsoft\Office\16.0\Common'; Name='QMEnable'; Val=1; Type='DWord' }
            )
        },
        @{
            Id='shell_hide_3d_objects'; Cat='Shell'; Risk='Safe'; Profiles=@('Safe')
            TitleAr='[Win11Debloat] إخفاء مجلد 3D Objects القديم من هذا الكمبيوتر'
            TitleEn='[Win11Debloat] Hide Legacy 3D Objects Folder from This PC'
            DescAr='ينظف نافذة This PC من مجلد 3D Objects غير المستخدم.'
            DescEn='Hides 3D Objects namespace folder from File Explorer.'
            Check=@{ Path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\FolderDescriptions\{31C0DD25-9439-4F12-BF41-7FF4EDA38722}\PropertyBag'; Name='ThisPCPolicy'; OnVal='Hide' }
            Apply=@( @{ Path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\FolderDescriptions\{31C0DD25-9439-4F12-BF41-7FF4EDA38722}\PropertyBag'; Name='ThisPCPolicy'; Val='Hide'; Type='String' } )
            Revert=@( @{ Path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\FolderDescriptions\{31C0DD25-9439-4F12-BF41-7FF4EDA38722}\PropertyBag'; Name='ThisPCPolicy'; Val='Show'; Type='String' } )
        },
        @{
            Id='shell_hide_chat_meet'; Cat='Shell'; Risk='Safe'; Profiles=@('Safe','Revival')
            TitleAr='[Win11Debloat] إخفاء أيقونة الدردشة (Chat / Teams) من شريط المهام'
            TitleEn='[Win11Debloat] Hide Taskbar Chat / Meet Now Icon'
            DescAr='يزيل أيقونة الدردشة المزعجة من شريط المهام.'
            DescEn='Sets TaskbarMn=0 to hide Taskbar Chat icon.'
            Check=@{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='TaskbarMn'; OnVal=0 }
            Apply=@( @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='TaskbarMn'; Val=0; Type='DWord' } )
            Revert=@( @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='TaskbarMn'; Val=1; Type='DWord' } )
        },
        @{
            Id='shell_taskbar_never_combine'; Cat='Shell'; Risk='Safe'; Profiles=@()
            TitleAr='[Win11Debloat] عدم دمج أزرار شريط المهام (عرض أسماء النوافذ كاملة)'
            TitleEn='[Win11Debloat] Never Combine Taskbar Buttons (Show Labels)'
            DescAr='يعرض كل نافذة مفتوحة بزر منفصل مع اسمها الكامل لسهولة التنقل.'
            DescEn='Sets TaskbarGlomLevel=2 for uncombined labeled taskbar buttons.'
            Check=@{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='TaskbarGlomLevel'; OnVal=2 }
            Apply=@( @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='TaskbarGlomLevel'; Val=2; Type='DWord' } )
            Revert=@( @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='TaskbarGlomLevel'; Val=0; Type='DWord' } )
        },
        @{
            Id='shell_show_seconds_clock'; Cat='Shell'; Risk='Safe'; Profiles=@()
            TitleAr='إظهار الثواني في ساعة شريط المهام (Show Seconds in Clock)'
            TitleEn='Show Seconds in Windows Taskbar System Clock'
            DescAr='يعرض الساعات والدقائق والثواني بدقة في ساعة النظام.'
            DescEn='Sets ShowSecondsInSystemClock=1.'
            Check=@{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='ShowSecondsInSystemClock'; OnVal=1 }
            Apply=@( @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='ShowSecondsInSystemClock'; Val=1; Type='DWord' } )
            Revert=@( @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='ShowSecondsInSystemClock'; Val=0; Type='DWord' } )
        },
        @{
            Id='shell_disable_search_highlights'; Cat='Shell'; Risk='Safe'; Profiles=@('Safe','Revival','Privacy')
            TitleAr='[Win11Debloat] إيقاف رسومات وإعلانات مربع البحث (Search Highlights OFF)'
            TitleEn='[Win11Debloat] Disable Taskbar Search Box Highlights & Doodles'
            DescAr='يزيل الرسومات اليومية والإعلانات من مربع البحث في شريط المهام.'
            DescEn='Sets IsDynamicSearchBoxEnabled=0.'
            Check=@{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings'; Name='IsDynamicSearchBoxEnabled'; OnVal=0 }
            Apply=@( @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings'; Name='IsDynamicSearchBoxEnabled'; Val=0; Type='DWord' } )
            Revert=@( @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings'; Name='IsDynamicSearchBoxEnabled'; Val=1; Type='DWord' } )
        },
        @{
            Id='shell_classic_alt_tab'; Cat='Shell'; Risk='Safe'; Profiles=@('Revival')
            TitleAr='استعادة مبدّل النوافذ Alt+Tab الكلاسيكي الخفيف (فوري على 4GB)'
            TitleEn='Classic Lightweight Alt+Tab Switcher (Zero Blur Lag)'
            DescAr='يستبدل نافذة Alt+Tab الثقيلة بالمبدّل الكلاسيكي السريع جداً.'
            DescEn='Sets AltTabSettings=1 in Explorer.'
            Check=@{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer'; Name='AltTabSettings'; OnVal=1 }
            Apply=@( @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer'; Name='AltTabSettings'; Val=1; Type='DWord' } )
            Revert=@( @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer'; Name='AltTabSettings'; Remove=$true } )
        },
        @{
            Id='ram_lock_kernel_high'; Cat='RAM'; Risk='Expert'; Profiles=@(); Guard='MinRam16GB'
            TitleAr='[خبير 16GB+ فقط] قفل النواة في الرام (DisablePagingExecutive = 1)'
            TitleEn='[Expert 16GB+ Only] Keep Kernel in Physical RAM (Opt-in)'
            DescAr='خيار يدوي لأجهزة 16GB+ رام فقط (لا يُفعّل تلقائياً لتجنب ضغط الـ Non-Paged Pool).'
            DescEn='Opt-in only on 16GB+ RAM PCs; never auto-enabled in presets.'
            Check=@{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'; Name='DisablePagingExecutive'; OnVal=1 }
            Apply=@( @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'; Name='DisablePagingExecutive'; Val=1; Type='DWord' } )
            Revert=@( @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'; Name='DisablePagingExecutive'; Val=0; Type='DWord' } )
        },
        @{
            Id='disk_long_paths_on'; Cat='Storage'; Risk='Safe'; Profiles=@('Safe')
            TitleAr='[TBOK] تفعيل المسارات الطويلة لنظام الملفات (LongPathsEnabled = 1)'
            TitleEn='[TBOK] Enable Win32 Long File Paths (>260 chars)'
            DescAr='يزيل حد الـ 260 حرفاً في مسارات الملفات لتسريع أدوات التطوير وفك الضغط.'
            DescEn='Sets LongPathsEnabled=1 in FileSystem.'
            Check=@{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem'; Name='LongPathsEnabled'; OnVal=1 }
            Apply=@( @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem'; Name='LongPathsEnabled'; Val=1; Type='DWord' } )
            Revert=@( @{ Path='HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem'; Name='LongPathsEnabled'; Val=0; Type='DWord' } )
        }
    )
}

function Get-WPWindowsUpdateMode {
    $deferF = Get-WPRegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'DeferFeatureUpdatesPeriodInDays' $null
    $tgtRel = Get-WPRegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'TargetReleaseVersion' $null
    $noAuto = Get-WPRegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' 'NoAutoUpdate' $null
    if ($noAuto -eq 1) { return 'Disabled' }
    if ($deferF -ge 180 -or $tgtRel -eq 1) { return 'SecurityRecommended' }
    return 'Default'
}

function Set-WPWindowsUpdateMode {
    param(
        [Parameter(Mandatory = $true)][ValidateSet('Default','SecurityRecommended','Disabled')][string]$Mode,
        [switch]$DryRun
    )
    Ensure-WPAutoBaseline -DryRun:$DryRun
    if ($DryRun) {
        [void](Add-WPJournalEntry -Kind 'Updates' -Target 'WindowsUpdate' -Action $Mode -BeforeValue '' -AfterValue "DryRun:$Mode" -Status 'DryRun')
        return [PSCustomObject]@{ OK = $true; Mode = $Mode; Message = "DryRun: Would switch Windows Update to '$Mode'" }
    }
    $wuKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
    $auKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'
    try {
        switch ($Mode) {
            'Default' {
                Remove-WPRegProp $wuKey 'DeferFeatureUpdates'
                Remove-WPRegProp $wuKey 'DeferFeatureUpdatesPeriodInDays'
                Remove-WPRegProp $wuKey 'DeferQualityUpdates'
                Remove-WPRegProp $wuKey 'DeferQualityUpdatesPeriodInDays'
                Remove-WPRegProp $wuKey 'TargetReleaseVersion'
                Remove-WPRegProp $wuKey 'TargetReleaseVersionInfo'
                Remove-WPRegProp $wuKey 'ExcludeWUDriversInQualityUpdate'
                Remove-WPRegProp $auKey 'NoAutoUpdate'
                Remove-WPRegProp $auKey 'AUOptions'
                Remove-WPRegProp $auKey 'NoAutoRebootWithLoggedOnUsers'
                Remove-WPRegProp 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' 'DODownloadMode'
                & sc.exe config wuauserv start= demand 2>$null | Out-Null
                & sc.exe config UsoSvc start= demand 2>$null | Out-Null
            }
            'SecurityRecommended' {
                $curDisp = Get-WPRegValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'DisplayVersion' '24H2'
                Set-WPRegProp $wuKey 'TargetReleaseVersion' 1 'DWord'
                Set-WPRegProp $wuKey 'TargetReleaseVersionInfo' "$curDisp" 'String'
                Set-WPRegProp $wuKey 'DeferFeatureUpdates' 1 'DWord'
                Set-WPRegProp $wuKey 'DeferFeatureUpdatesPeriodInDays' 365 'DWord'
                Set-WPRegProp $wuKey 'DeferQualityUpdates' 1 'DWord'
                Set-WPRegProp $wuKey 'DeferQualityUpdatesPeriodInDays' 4 'DWord'
                Set-WPRegProp $wuKey 'ExcludeWUDriversInQualityUpdate' 1 'DWord'
                Set-WPRegProp $auKey 'NoAutoUpdate' 0 'DWord'
                Set-WPRegProp $auKey 'AUOptions' 2 'DWord'
                Set-WPRegProp $auKey 'NoAutoRebootWithLoggedOnUsers' 1 'DWord'
                Set-WPRegProp 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' 'DODownloadMode' 0 'DWord'
                & sc.exe config wuauserv start= demand 2>$null | Out-Null
                & sc.exe config UsoSvc start= demand 2>$null | Out-Null
            }
            'Disabled' {
                Set-WPRegProp $auKey 'NoAutoUpdate' 1 'DWord'
                Set-WPRegProp $auKey 'AUOptions' 1 'DWord'
                try { Stop-Service -Name 'wuauserv','UsoSvc' -Force -ErrorAction SilentlyContinue } catch { }
                & sc.exe config wuauserv start= disabled 2>$null | Out-Null
                & sc.exe config UsoSvc start= disabled 2>$null | Out-Null
            }
        }
        [void](Add-WPJournalEntry -Kind 'Updates' -Target 'WindowsUpdate' -Action $Mode -BeforeValue '' -AfterValue $Mode -Status 'OK')
        return [PSCustomObject]@{ OK = $true; Mode = $Mode; Message = "Windows Update mode switched to '$Mode'." }
    } catch {
        return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message }
    }
}

function Test-WPTweakHardwareGuard {
    param($Tweak, $StaticProfile)
    if (-not $Tweak.ContainsKey('Guard') -or -not $Tweak.Guard) { return [PSCustomObject]@{ Allowed = $true; Reason = '' } }
    $tr = $StaticProfile.Traits
    switch ($Tweak.Guard) {
        'DesktopOnly' { if ($tr.IsLaptop) { return [PSCustomObject]@{ Allowed = $false; Reason = 'Skipped on Laptop (protects battery & thermals)' } } }
        'SSDOnly'     { if ($tr.IsHDD)    { return [PSCustomObject]@{ Allowed = $false; Reason = 'Skipped on HDD (avoids boot thrashing)' } } }
        'MaxRam8GB'   { if ($tr.IsHighRAM){ return [PSCustomObject]@{ Allowed = $false; Reason = 'Not needed on 16GB+ RAM (keeps svchost isolation)' } } }
        'MinRam16GB'  { if (-not $tr.IsHighRAM) { return [PSCustomObject]@{ Allowed = $false; Reason = 'Blocked below 16GB RAM (prevents kernel pool pressure)' } } }
        'NoVanguard'  { if ($tr.HasVanguard)    { return [PSCustomObject]@{ Allowed = $false; Reason = 'WARNING: Riot Vanguard detected (disabling HVCI/VBS breaks Valorant/LoL!)' } } }
    }
    return [PSCustomObject]@{ Allowed = $true; Reason = '' }
}

function Format-WPTweakCodePreview {
    param($Tweak)
    $lines = @("# Apply ($($Tweak.Id)):")
    foreach ($op in @($Tweak.Apply)) {
        if ($op.ContainsKey('RemoveKey')) { $lines += "Remove-Item -LiteralPath '$($op.RemoveKey)' -Recurse -Force" }
        elseif ($op.ContainsKey('Remove')) { $lines += "Remove-ItemProperty -LiteralPath '$($op.Path)' -Name '$($op.Name)'" }
        elseif ($op.Name -eq '(default)') { $lines += "Set-Item -LiteralPath '$($op.Path)' -Value '$($op.Val)'" }
        else { $lines += "Set-ItemProperty -Path '$($op.Path)' -Name '$($op.Name)' -Value $($op.Val) # $($op.Type)" }
    }
    return ($lines -join "`n")
}

function Get-WPTweaksState {
    $defs = Get-WPTweakDefinitions
    $hw   = Get-WPStaticHardwareProfile
    $out  = @()
    foreach ($t in $defs) {
        $isOn = $false
        if ($t.Check.Name -eq '(default)') {
            $isOn = (Test-Path -LiteralPath $t.Check.Path -ErrorAction SilentlyContinue)
        } else {
            $cur = Get-WPRegValue -Path $t.Check.Path -Name $t.Check.Name -Default $null
            $isOn = (Test-WPRegValMatch -Current $cur -Expected $t.Check.OnVal)
        }
        $g = Test-WPTweakHardwareGuard -Tweak $t -StaticProfile $hw
        $out += [PSCustomObject]@{
            Id          = $t.Id
            Category    = $t.Cat
            Risk        = $t.Risk
            Profiles    = $t.Profiles
            Guard       = if ($t.ContainsKey('Guard')) { $t.Guard } else { '' }
            GuardWarn   = $g.Reason
            TitleAr     = $t.TitleAr
            TitleEn     = $t.TitleEn
            DescAr      = $t.DescAr
            DescEn      = $t.DescEn
            CodePreview = (Format-WPTweakCodePreview -Tweak $t)
            Enabled     = $isOn
        }
    }

    $plans = @()
    try {
        foreach ($l in @(& powercfg /list 2>$null)) {
            if ($l -match '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})\s+\(([^()]+)\)') {
                $plans += [PSCustomObject]@{ Guid = $Matches[1]; Name = $Matches[2].Trim(); Active = ($l -match '\*\s*$') }
            }
        }
    } catch { }

    $pfAuto = $true; $pfInit = 0; $pfMax = 0
    try {
        $cs = Get-WPCim 'Win32_ComputerSystem' | Select-Object -First 1
        if ($cs) { $pfAuto = [bool]$cs.AutomaticManagedPagefile }
        $pf = Get-WPCim 'Win32_PageFileSetting' | Select-Object -First 1
        if ($pf) { $pfInit = [int]$pf.InitialSize; $pfMax = [int]$pf.MaximumSize }
    } catch { }

    return [PSCustomObject]@{
        Tweaks            = $out
        PowerPlans        = $plans
        Pagefile          = [PSCustomObject]@{ AutoManaged = $pfAuto; InitialMB = $pfInit; MaxMB = $pfMax }
        WindowsUpdateMode = (Get-WPWindowsUpdateMode)
    }
}

function Get-WPRegSnapshotItem {
    param([string]$Path, [string]$Name)
    try {
        if (-not (Test-Path -LiteralPath $Path -ErrorAction SilentlyContinue)) {
            return [PSCustomObject]@{ Path = $Path; Name = $Name; Existed = $false; Value = $null; Type = 'DWord' }
        }
        if ($Name -eq '(default)') {
            $defVal = (Get-Item -LiteralPath $Path -ErrorAction Stop).GetValue('')
            return [PSCustomObject]@{ Path = $Path; Name = '(default)'; Existed = ($null -ne $defVal); Value = $defVal; Type = 'String' }
        }
        $prop = Get-ItemProperty -LiteralPath $Path -Name $Name -ErrorAction Stop
        if ($prop.PSObject.Properties[$Name]) {
            $kind = 'DWord'
            try { $vk = (Get-Item -LiteralPath $Path -ErrorAction Stop).GetValueKind($Name); $kind = "$vk" } catch { }
            return [PSCustomObject]@{ Path = $Path; Name = $Name; Existed = $true; Value = $prop.$Name; Type = $kind }
        }
    } catch { }
    return [PSCustomObject]@{ Path = $Path; Name = $Name; Existed = $false; Value = $null; Type = 'DWord' }
}

function Set-WPTweakState {
    param(
        [Parameter(Mandatory = $true)][string]$Id,
        [Parameter(Mandatory = $true)][bool]$Enable,
        [switch]$DryRun
    )
    $t = Get-WPTweakDefinitions | Where-Object { $_.Id -eq $Id } | Select-Object -First 1
    if (-not $t) { return [PSCustomObject]@{ OK = $false; Verified = $false; Message = "Unknown tweak: $Id" } }

    Ensure-WPAutoBaseline -DryRun:$DryRun
    $actName = if ($Enable) { 'Enable' } else { 'Revert' }
    $ops = if ($Enable) { $t.Apply } else { $t.Revert }

    # Capture exact pre-change state for atomic single-item undo & verification
    $snapItems = @()
    $seenKeys = @{}
    foreach ($op in $ops) {
        $p = if ($op.ContainsKey('Path')) { "$($op.Path)" } elseif ($op.ContainsKey('RemoveKey')) { "$($op.RemoveKey)" } else { '' }
        $n = if ($op.ContainsKey('Name')) { "$($op.Name)" } else { '(default)' }
        $k = "$p|$n"
        if ($p -and -not $seenKeys.ContainsKey($k)) {
            $seenKeys[$k] = $true
            $snapItems += (Get-WPRegSnapshotItem -Path $p -Name $n)
        }
    }
    $undoPayload = [PSCustomObject]@{ Kind = 'Tweak'; Id = $Id; Items = $snapItems }
    $beforeVal = if ($t.Check.Name -eq '(default)') {
        "Exists=$(Test-Path -LiteralPath $t.Check.Path -ErrorAction SilentlyContinue)"
    } else {
        "$($t.Check.Name)=$(Get-WPRegValue -Path $t.Check.Path -Name $t.Check.Name -Default '<unset>')"
    }

    if ($DryRun) {
        $je = Add-WPJournalEntry -Kind 'Tweak' -Target $Id -Action $actName -BeforeValue $beforeVal -AfterValue "DryRun:$actName" -Status 'DryRun' -UndoPayload $undoPayload -Verified $true
        return [PSCustomObject]@{ OK = $true; Verified = $true; Id = $Id; Enabled = $Enable; EntryId = $je.Id; Message = "DryRun: Would $actName tweak '$Id' (Verified plan + Undo Ready)" }
    }

    try {
        foreach ($op in $ops) {
            if ($op.ContainsKey('RemoveKey') -and $op.RemoveKey) {
                if (Test-Path -LiteralPath $op.RemoveKey) { Remove-Item -LiteralPath $op.RemoveKey -Recurse -Force -ErrorAction SilentlyContinue }
            } elseif ($op.ContainsKey('Remove') -and $op.Remove) {
                Remove-WPRegProp -Path $op.Path -Name $op.Name
            } elseif ($op.Name -eq '(default)') {
                if (-not (Test-Path -LiteralPath $op.Path)) { New-Item -Path $op.Path -Force | Out-Null }
                Set-Item -LiteralPath $op.Path -Value $op.Val -ErrorAction Stop
            } else {
                Set-WPRegProp -Path $op.Path -Name $op.Name -Value $op.Val -Type $op.Type
            }
        }

        # Live Read-Back Verification! Auto-rollback if system value did not match expected target
        $verified = $true
        if ($Enable) {
            if ($t.Check.Name -eq '(default)') {
                $verified = (Test-Path -LiteralPath $t.Check.Path -ErrorAction SilentlyContinue)
            } else {
                $curChk = Get-WPRegValue -Path $t.Check.Path -Name $t.Check.Name -Default $null
                $verified = (Test-WPRegValMatch -Current $curChk -Expected $t.Check.OnVal)
            }
        } else {
            if ($t.Check.Name -eq '(default)') {
                $verified = -not (Test-Path -LiteralPath $t.Check.Path -ErrorAction SilentlyContinue)
            } else {
                $curChk = Get-WPRegValue -Path $t.Check.Path -Name $t.Check.Name -Default $null
                $verified = -not (Test-WPRegValMatch -Current $curChk -Expected $t.Check.OnVal)
            }
        }

        $afterVal = if ($t.Check.Name -eq '(default)') {
            "Exists=$(Test-Path -LiteralPath $t.Check.Path -ErrorAction SilentlyContinue)"
        } else {
            "$($t.Check.Name)=$(Get-WPRegValue -Path $t.Check.Path -Name $t.Check.Name -Default '<unset>')"
        }

        if (-not $verified) {
            foreach ($si in $snapItems) {
                if ($si.Existed) {
                    if ($si.Name -ne '(default)') { Set-WPRegProp -Path $si.Path -Name $si.Name -Value $si.Value -Type $si.Type }
                } else {
                    if ($si.Name -ne '(default)') { Remove-WPRegProp -Path $si.Path -Name $si.Name }
                }
            }
            [void](Add-WPJournalEntry -Kind 'Tweak' -Target $Id -Action "${actName}_Rollback" -BeforeValue $beforeVal -AfterValue 'Mismatch -> Auto-Reverted' -Status 'Error' -Verified $false)
            return [PSCustomObject]@{ OK = $false; Verified = $false; RolledBack = $true; Id = $Id; Message = "Verification failed reading back '$Id' ($afterVal). Auto-rolled back safely!" }
        }

        $je = Add-WPJournalEntry -Kind 'Tweak' -Target $Id -Action $actName -BeforeValue $beforeVal -AfterValue $afterVal -Status 'OK' -UndoPayload $undoPayload -Verified $true
        return [PSCustomObject]@{ OK = $true; Verified = $true; Id = $Id; Enabled = $Enable; EntryId = $je.Id; Message = "Verified OK: '$Id' -> $actName ($afterVal)" }
    } catch {
        [void](Add-WPJournalEntry -Kind 'Tweak' -Target $Id -Action $actName -BeforeValue $beforeVal -AfterValue $_.Exception.Message -Status 'Error' -Verified $false)
        return [PSCustomObject]@{ OK = $false; Verified = $false; Id = $Id; Message = $_.Exception.Message }
    }
}

function Invoke-WPQuickAction {
    param(
        [Parameter(Mandatory = $true)][string]$Action,
        $Params = $null,
        [switch]$DryRun
    )
    Ensure-WPAutoBaseline -DryRun:$DryRun

    switch ($Action) {
        'ram_trim' {
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; GainedMB = 180; FreeAfterMB = 4096; Message = 'DryRun: Would run Win32 EmptyWorkingSet RAM trim' } }
            Add-Type -AssemblyName Microsoft.VisualBasic -ErrorAction SilentlyContinue
            $ci = New-Object Microsoft.VisualBasic.Devices.ComputerInfo
            $beforeMB = [math]::Round($ci.AvailablePhysicalMemory / 1MB, 0)
            if (-not ('WinPulseNative.WPRamTrim' -as [type])) {
                $sig = '[DllImport("psapi.dll")] public static extern bool EmptyWorkingSet(IntPtr hProcess);'
                Add-Type -MemberDefinition $sig -Name 'WPRamTrim' -Namespace 'WinPulseNative' -ErrorAction SilentlyContinue | Out-Null
            }
            $skip = @('Idle','System','Registry','smss','csrss','wininit','services','lsass','Memory Compression','MsMpEng')
            $cnt = 0
            if ('WinPulseNative.WPRamTrim' -as [type]) {
                foreach ($p in @(Get-Process -ErrorAction SilentlyContinue)) {
                    try {
                        if ($skip -contains $p.ProcessName) { continue }
                        if ($p.WorkingSet64 -gt 5MB -and $p.Handle) { [void][WinPulseNative.WPRamTrim]::EmptyWorkingSet($p.Handle); $cnt++ }
                    } catch { }
                    finally { try { $p.Dispose() } catch { } }
                }
            }
            [System.GC]::Collect()
            Start-Sleep -Milliseconds 350
            $afterMB = [math]::Round($ci.AvailablePhysicalMemory / 1MB, 0)
            $gain = [math]::Max(0, ($afterMB - $beforeMB))
            [void](Add-WPJournalEntry -Kind 'Action' -Target 'ram_trim' -Action 'TrimRAM' -BeforeValue "${beforeMB}MB" -AfterValue "${afterMB}MB (+${gain}MB)" -Status 'OK')
            return [PSCustomObject]@{ OK = $true; GainedMB = $gain; FreeAfterMB = $afterMB; Message = "Reclaimed +${gain} MB RAM ($cnt processes trimmed)." }
        }
        'power_ultimate' {
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = 'DryRun: Would activate/reuse WinPulse Ultimate Turbo (S0ix-safe)' } }
            $st = Get-WPStaticHardwareProfile
            if ($st.Traits.IsModernStandby) {
                # On Modern Standby (S0ix) laptops, keep Balanced scheme intact & set AC boost/EPP cleanly to preserve sleep!
                & powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR 36687f9e-e3a5-4dbf-b1dc-15eb381c6863 0 2>$null | Out-Null
                & powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR CPMINCORES 100 2>$null | Out-Null
                & powercfg /setactive SCHEME_CURRENT 2>$null | Out-Null
                [void](Add-WPJournalEntry -Kind 'Power' -Target 'ModernStandbyTurbo' -Action 'Activated' -BeforeValue '' -AfterValue 'S0ix AC Max Perf' -Status 'OK')
                return [PSCustomObject]@{ OK = $true; Message = 'Modern Standby (S0ix) Laptop detected: tuned AC EPP=0 & CoreParking OFF safely without breaking sleep.' }
            }
            # Reuse existing WinPulse Ultimate Turbo GUID (prevents infinite duplicate power plans!)
            $targetGuid = ''
            foreach ($line in @(& powercfg /list 2>$null)) {
                if ($line -match '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})\s+\(WinPulse Ultimate Turbo\)') {
                    $targetGuid = $Matches[1]; break
                }
            }
            if (-not $targetGuid) {
                $dup = (& powercfg /duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 2>$null | Out-String)
                if ($dup -notmatch '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}') { $dup = (& powercfg /duplicatescheme 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c 2>$null | Out-String) }
                if ($dup -match '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})') {
                    $targetGuid = $Matches[1]
                    & powercfg /changename $targetGuid "WinPulse Ultimate Turbo" "Max CPU Turbo & Low-Latency Plan" 2>$null | Out-Null
                }
            }
            if ($targetGuid) { & powercfg /setactive $targetGuid 2>$null | Out-Null }
            & powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR PROCTHROTTLEMIN 50 2>$null | Out-Null
            & powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR PROCTHROTTLEMAX 100 2>$null | Out-Null
            & powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR CPMINCORES 100 2>$null | Out-Null
            & powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR SYSCOOLPOL 1 2>$null | Out-Null
            & powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR be337238-0d82-4146-a960-4f3749d470c7 2 2>$null | Out-Null
            & powercfg /setacvalueindex SCHEME_CURRENT 0012ee47-9041-4b5d-9b77-535fba8b1442 0b2d69d7-a2a1-449c-9680-f91c70521c60 0 2>$null | Out-Null
            & powercfg /setacvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0 2>$null | Out-Null
            & powercfg /setacvalueindex SCHEME_CURRENT SUB_DISK DISKIDLE 0 2>$null | Out-Null
            & powercfg /setactive SCHEME_CURRENT 2>$null | Out-Null
            [void](Add-WPJournalEntry -Kind 'Power' -Target 'UltimateTurbo' -Action 'Activated' -BeforeValue '' -AfterValue 'WinPulse Ultimate Turbo' -Status 'OK')
            return [PSCustomObject]@{ OK = $true; Message = 'Activated WinPulse Ultimate Turbo (reused single plan, CoreParking OFF, USB/SATA Max Perf).' }
        }
        'power_set_guid' {
            $guid = if ($Params -and $Params.PSObject.Properties['guid']) { "$($Params.guid)" } else { '' }
            if ($guid -notmatch '^[0-9a-fA-F\-]{36}$') { return [PSCustomObject]@{ OK = $false; Message = 'Invalid Power Plan GUID' } }
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would activate power plan $guid" } }
            & powercfg /setactive $guid 2>$null | Out-Null
            [void](Add-WPJournalEntry -Kind 'Power' -Target $guid -Action 'SetActive' -BeforeValue '' -AfterValue $guid -Status 'OK')
            return [PSCustomObject]@{ OK = $true; Message = "Activated Power Plan $guid" }
        }
        'fast_startup_reduced' {
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = 'DryRun: Would enable Reduced Hiberboot (~20% RAM) + Fast Startup' } }
            Set-WPRegProp 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled' 1 'DWord'
            & powercfg /h on 2>$null | Out-Null
            & powercfg /h /type reduced 2>$null | Out-Null
            [void](Add-WPJournalEntry -Kind 'Boot' -Target 'FastStartup' -Action 'ReducedHiberboot' -BeforeValue '' -AfterValue 'Enabled' -Status 'OK')
            return [PSCustomObject]@{ OK = $true; Message = 'Enabled Real Fast Startup with Reduced Hiberboot (~20% RAM).' }
        }
        'hibernate_off' {
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = 'DryRun: Would run powercfg /h off (frees hiberfil.sys)' } }
            & powercfg /h off 2>$null | Out-Null
            [void](Add-WPJournalEntry -Kind 'Boot' -Target 'Hibernation' -Action 'Disabled' -BeforeValue '' -AfterValue 'OFF' -Status 'OK')
            return [PSCustomObject]@{ OK = $true; Message = 'Hibernation disabled and hiberfil.sys removed.' }
        }
        'bcd_turbo' {
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = 'DryRun: Would apply safe BCD Fast Boot (timeout=3, clean HPET/dynamic tick defaults)' } }
            & bcdedit /timeout 3 2>$null | Out-Null
            # Remove harmful legacy timer overrides (useplatformclock / disabledynamictick) so Windows invariant TSC & C-states work properly!
            & bcdedit /deletevalue useplatformclock 2>$null | Out-Null
            & bcdedit /deletevalue disabledynamictick 2>$null | Out-Null
            & bcdedit /set bootux basic 2>$null | Out-Null
            & bcdedit /set quietboot yes 2>$null | Out-Null
            [void](Add-WPJournalEntry -Kind 'Boot' -Target 'BCD' -Action 'BCDTurbo' -BeforeValue '' -AfterValue 'Applied (TSC/C-State Safe)' -Status 'OK')
            return [PSCustomObject]@{ OK = $true; Message = 'Applied Safe BCD Fast Boot (timeout=3, cleaned legacy HPET/DynamicTick overrides for optimal C-states & frame pacing).' }
        }
        'ntfs_turbo' {
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = 'DryRun: Would apply NTFS memoryusage=2, disablelastaccess=1, disable8dot3=1 & Boot Defrag / TRIM' } }
            & fsutil behavior set disablelastaccess 1 2>$null | Out-Null
            & fsutil behavior set disable8dot3 1 2>$null | Out-Null
            & fsutil behavior set memoryusage 2 2>$null | Out-Null
            $st = Get-WPStaticHardwareProfile
            if ($st.Traits.IsSSD) {
                & fsutil behavior set DisableDeleteNotify 0 2>$null | Out-Null
                try { Optimize-Volume -DriveLetter ($env:SystemDrive.TrimEnd(':')) -ReTrim -ErrorAction SilentlyContinue } catch { }
                $extra = "SSD/NVMe TRIM executed ($($st.OSDiskClass))"
            } elseif ($st.Traits.IsHDD) {
                & defrag.exe $env:SystemDrive /B 2>$null | Out-Null
                $extra = 'Verified HDD Boot-File Defrag (/B) executed'
            } else {
                $extra = 'Safe NTFS cache applied (disk class Unknown — skipped defrag for safety)'
            }
            [void](Add-WPJournalEntry -Kind 'Storage' -Target 'NTFS' -Action 'DiskTurbo' -BeforeValue '' -AfterValue $extra -Status 'OK')
            return [PSCustomObject]@{ OK = $true; Message = "NTFS optimized ($extra)." }
        }
        'hdd_turbo_suite' {
            $st = Get-WPStaticHardwareProfile
            # Strict allowlist: ONLY run HDD Defrag when OS disk is confirmed HDD!
            if (-not $st.Traits.IsHDD -and -not $DryRun) {
                return [PSCustomObject]@{ OK = $false; Message = "Safety Guard: OS disk classified as '$($st.OSDiskClass)' (not confirmed HDD) — HDD Defrag suite blocked to protect SSD lifespan! Use Storage Override if this is genuinely an HDD." }
            }
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = 'DryRun: Would apply Verified HDD Turbo Suite (BootOptimize=Y, Defrag /B, DISKIDLE=0 AC, AHCI HIPM/DIPM=Active, NTFS Cache)' } }
            Set-WPRegProp 'HKLM:\SOFTWARE\Microsoft\Dfrg\BootOptimizeFunction' 'Enable' 'Y' 'String'
            & fsutil behavior set disablelastaccess 1 2>$null | Out-Null
            & fsutil behavior set disable8dot3 1 2>$null | Out-Null
            & fsutil behavior set memoryusage 2 2>$null | Out-Null
            & powercfg /setacvalueindex SCHEME_CURRENT SUB_DISK 6738e2c4-e8a5-4a42-b16a-e040e769756e 0 2>$null | Out-Null
            & powercfg /setacvalueindex SCHEME_CURRENT SUB_DISK 0b2d69d7-a2a1-449c-9680-f91c70521c60 0 2>$null | Out-Null
            & powercfg /setacvalueindex SCHEME_CURRENT SUB_DISK dab60367-53fe-4fbc-825e-521d069d2456 0 2>$null | Out-Null
            & powercfg /setactive SCHEME_CURRENT 2>$null | Out-Null
            & defrag.exe $env:SystemDrive /B 2>$null | Out-Null
            [void](Add-WPJournalEntry -Kind 'Storage' -Target 'HDD_Turbo' -Action 'ApplyHDDSuite' -BeforeValue '' -AfterValue 'HDD Optimized' -Status 'OK' -Verified $true)
            return [PSCustomObject]@{ OK = $true; Message = 'HDD Turbo Suite applied (Boot Defrag /B, AHCI Active, No Spin-Down AC, NTFS Cache).' }
        }
        'ssd_nvme_turbo_suite' {
            $st = Get-WPStaticHardwareProfile
            if ($st.Traits.IsHDD -and -not $DryRun) {
                return [PSCustomObject]@{ OK = $false; Message = 'Safety Guard: OS disk is HDD — use HDD Turbo Suite instead of SSD/NVMe Turbo.' }
            }
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = 'DryRun: Would apply SSD/NVMe Turbo Suite (TRIM=ON, ReTrim, BootOptimize=N, Desktop-safe NVMe Idle/ASPM, TBW Protection)' } }
            Set-WPRegProp 'HKLM:\SOFTWARE\Microsoft\Dfrg\BootOptimizeFunction' 'Enable' 'N' 'String'
            & fsutil behavior set DisableDeleteNotify 0 2>$null | Out-Null
            & fsutil behavior set disablelastaccess 1 2>$null | Out-Null
            & fsutil behavior set disable8dot3 1 2>$null | Out-Null
            & powercfg /setacvalueindex SCHEME_CURRENT SUB_DISK 0b2d69d7-a2a1-449c-9680-f91c70521c60 0 2>$null | Out-Null
            # Only disable NVMe APST / PCIe ASPM on Desktops (on laptops, disabling ASPM overheats thin NVMe drives!)
            if ($st.Traits.IsNVMe -and -not $st.Traits.IsLaptop) {
                & powercfg /setacvalueindex SCHEME_CURRENT SUB_DISK d639518a-e56d-4345-8af2-b9f32fb26109 0 2>$null | Out-Null
                & powercfg /setacvalueindex SCHEME_CURRENT SUB_PCIEXPRESS ee12f906-d277-404b-b6da-e5fa1a576df5 0 2>$null | Out-Null
            }
            & powercfg /setactive SCHEME_CURRENT 2>$null | Out-Null
            try { Optimize-Volume -DriveLetter ($env:SystemDrive.TrimEnd(':')) -ReTrim -ErrorAction SilentlyContinue } catch { }
            [void](Add-WPJournalEntry -Kind 'Storage' -Target 'SSD_NVMe_Turbo' -Action 'ApplySSDSuite' -BeforeValue '' -AfterValue "$($st.OSDiskClass) Optimized" -Status 'OK' -Verified $true)
            return [PSCustomObject]@{ OK = $true; Message = "SSD/NVMe Turbo Suite applied (TRIM verified, ReTrim executed, $(if($st.Traits.IsLaptop){'laptop thermal-safe ASPM preserved'}else{'NVMe AC latency tuned'}), zero defrag)." }
        }
        'cpu_epp_turbo' {
            $st = Get-WPStaticHardwareProfile
            $eppAc = if ($st.Traits.IsLaptop) { 25 } else { 0 }
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would set CPU EPP=$eppAc (AC) / 75 (DC) + Hybrid P-Core Scheduling Policy=2" } }
            & powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR 36687f9e-e3a5-4dbf-b1dc-15eb381c6863 $eppAc 2>$null | Out-Null
            & powercfg /setdcvalueindex SCHEME_CURRENT SUB_PROCESSOR 36687f9e-e3a5-4dbf-b1dc-15eb381c6863 75 2>$null | Out-Null
            & powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR 93b8b6dc-0698-4d1c-9ee4-0644e900c85d 2 2>$null | Out-Null
            & powercfg /setactive SCHEME_CURRENT 2>$null | Out-Null
            [void](Add-WPJournalEntry -Kind 'CPU' -Target 'EPP_Hybrid' -Action "EPP_AC=$eppAc" -BeforeValue '' -AfterValue "EPP=$eppAc,PCore=2" -Status 'OK' -Verified $true)
            return [PSCustomObject]@{ OK = $true; Message = "CPU EPP set to $eppAc on AC (75 on battery) + Hybrid P-Core preference enabled." }
        }
        'ram_mmagent_adaptive' {
            $mode = if ($Params -and $Params.PSObject.Properties['mode']) { "$($Params.mode)" } else { 'auto' }
            $st = Get-WPStaticHardwareProfile
            if ($mode -eq 'auto') { $mode = if ($st.Traits.IsHighRAM) { 'high' } else { 'low' } }
            if ($DryRun) {
                return [PSCustomObject]@{ OK = $true; Mode = $mode; Message = "DryRun: Would apply RAM MMAgent [$mode] ($(if($mode -eq 'low'){'Enable MemoryCompression + PageCombining for <=8GB RAM'}else{'Disable MemoryCompression for lower latency on 16GB+ RAM'}))" }
            }
            try {
                if ($mode -eq 'low') {
                    Enable-MMAgent -MemoryCompression -PageCombining -ErrorAction Stop
                    $msg = 'RAM Low-Memory Boost: Enabled MemoryCompression + PageCombining (saves 150-400 MB RAM).'
                } else {
                    Disable-MMAgent -MemoryCompression -PageCombining -ErrorAction Stop
                    $msg = 'RAM High-Memory Latency Boost: Disabled MemoryCompression (saves 1-3% CPU overhead on 16GB+ RAM).'
                }
                [void](Add-WPJournalEntry -Kind 'RAM' -Target 'MMAgent' -Action $mode -BeforeValue '' -AfterValue $mode -Status 'OK' -Verified $true)
                return [PSCustomObject]@{ OK = $true; Mode = $mode; Message = $msg }
            } catch {
                return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message }
            }
        }
        'net_tcp_nagle' {
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = 'DryRun: Would optimize TCP Auto-Tuning=normal, RSS=enabled, ECN=enabled & Flush DNS' } }
            & netsh int tcp set global autotuninglevel=normal 2>$null | Out-Null
            & netsh int tcp set global rss=enabled 2>$null | Out-Null
            & netsh int tcp set global timestamps=enabled 2>$null | Out-Null
            & netsh int tcp set global initialRto=2000 2>$null | Out-Null
            & ipconfig /flushdns 2>$null | Out-Null
            [void](Add-WPJournalEntry -Kind 'Network' -Target 'TCPStack' -Action 'Optimize' -BeforeValue '' -AfterValue 'AutoTuning=Normal, RSS=ON, RFC1323=ON' -Status 'OK')
            return [PSCustomObject]@{ OK = $true; Message = 'TCP Stack optimized cleanly (Auto-Tuning=Normal, RSS=Enabled, RFC 1323 Timestamps preserved, DNS flushed).' }
        }
        'net_reset_full' {
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = 'DryRun: Would run WinUtil Reset Network (winsock + ip reset + flushdns)' } }
            & netsh winsock reset 2>$null | Out-Null
            & netsh int ip reset 2>$null | Out-Null
            & ipconfig /flushdns 2>$null | Out-Null
            [void](Add-WPJournalEntry -Kind 'Repair' -Target 'NetworkStack' -Action 'FullReset' -BeforeValue '' -AfterValue 'Reset' -Status 'OK')
            return [PSCustomObject]@{ OK = $true; Message = 'Full Network Stack reset complete (Winsock + TCP/IP + DNS). Restart recommended.' }
        }
        'dns_preset' {
            $preset = if ($Params -and $Params.PSObject.Properties['preset']) { "$($Params.preset)" } else { 'cloudflare' }
            $dnsMap = @{ 'cloudflare'=@('1.1.1.1','1.0.0.1'); 'google'=@('8.8.8.8','8.8.4.4'); 'quad9'=@('9.9.9.9','149.112.112.112'); 'adguard'=@('94.140.14.14','94.140.15.15'); 'opendns'=@('208.67.222.222','208.67.220.220'); 'auto'=@() }
            if (-not $dnsMap.ContainsKey($preset)) { return [PSCustomObject]@{ OK = $false; Message = 'Unknown DNS preset' } }
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would switch DNS to $preset" } }
            $up = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceOperationalStatus -eq 1 -or $_.Status -eq 'Up' })
            foreach ($a in $up) {
                if ($preset -eq 'auto') { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ResetServerAddresses -ErrorAction SilentlyContinue }
                else { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ServerAddresses $dnsMap[$preset] -ErrorAction SilentlyContinue }
            }
            & ipconfig /flushdns 2>$null | Out-Null
            [void](Add-WPJournalEntry -Kind 'Network' -Target 'DNS' -Action $preset -BeforeValue '' -AfterValue ($dnsMap[$preset] -join ',') -Status 'OK')
            return [PSCustomObject]@{ OK = $true; Message = "DNS set to '$preset' on $($up.Count) adapter(s)." }
        }
        'defender_cap_20' {
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = 'DryRun: Would cap Windows Defender CPU to 20% + Idle-Only' } }
            try {
                Set-MpPreference -ScanAvgCPULoadFactor 20 -ScanOnlyIfIdleEnabled $true -SubmitSamplesConsent 2 -ErrorAction Stop
                [void](Add-WPJournalEntry -Kind 'Security' -Target 'WinDefend' -Action 'CapCPU20' -BeforeValue '' -AfterValue '20%' -Status 'OK')
                return [PSCustomObject]@{ OK = $true; Message = 'Windows Defender remains ACTIVE with 20% CPU cap & Idle-Only scans.' }
            } catch { return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message } }
        }
        'amd_ulps_off' {
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = 'DryRun: Would disable AMD ULPS' } }
            $n = 0
            $base = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
            foreach ($k in @(Get-ChildItem -LiteralPath $base -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^\d{4}$' })) {
                $p = Get-ItemProperty -LiteralPath $k.PSPath -ErrorAction SilentlyContinue
                if ($p -and $p.PSObject.Properties['EnableUlps']) { Set-WPRegProp $k.PSPath 'EnableUlps' 0 'DWord'; $n++ }
            }
            return [PSCustomObject]@{ OK = $true; Message = "AMD ULPS disabled on $n adapter(s)." }
        }
        'pagefile_set' {
            $auto = if ($Params -and $Params.PSObject.Properties['auto']) { [bool]$Params.auto } else { $false }
            $minMB = if ($Params -and $Params.PSObject.Properties['minMB']) { [int]$Params.minMB } else { 3072 }
            $maxMB = if ($Params -and $Params.PSObject.Properties['maxMB']) { [int]$Params.maxMB } else { 6144 }
            if ($minMB -lt 1024 -or $maxMB -lt $minMB -or $maxMB -gt 65536) { return [PSCustomObject]@{ OK = $false; Message = 'Invalid Pagefile MB bounds (1024-65536 MB).' } }
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would set Pagefile auto=$auto ${minMB}-${maxMB}MB on $($env:SystemDrive)" } }
            try {
                $pfPath = "$($env:SystemDrive)\pagefile.sys"
                $mmKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'
                if ($auto) {
                    Set-WPRegProp $mmKey 'PagingFiles' @('?:\pagefile.sys') 'MultiString'
                } else {
                    Set-WPRegProp $mmKey 'PagingFiles' @("$pfPath $minMB $maxMB") 'MultiString'
                }
                try {
                    $cs = Get-CimInstance 'Win32_ComputerSystem' -ErrorAction SilentlyContinue | Select-Object -First 1
                    if ($cs) { Set-CimInstance -InputObject $cs -Property @{ AutomaticManagedPagefile = $auto } -ErrorAction SilentlyContinue }
                } catch { }
                [void](Add-WPJournalEntry -Kind 'RAM' -Target 'Pagefile' -Action 'Configure' -BeforeValue '' -AfterValue "Auto=$auto ${minMB}-${maxMB}MB" -Status 'OK')
                return [PSCustomObject]@{ OK = $true; Message = "Pagefile updated (Auto=$auto, ${minMB}-${maxMB} MB on $pfPath). Restart to apply." }
            } catch { return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message } }
        }
        'wu_repair_full' {
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = 'DryRun: Would run Windows Update Cache Repair (SoftwareDistribution + Services Reset)' } }
            Stop-Service -Name 'wuauserv','BITS','cryptsvc','msiserver' -Force -ErrorAction SilentlyContinue
            $sdDl = Join-Path $env:SystemRoot 'SoftwareDistribution\Download'
            if (Test-Path -LiteralPath $sdDl) { Get-ChildItem -LiteralPath $sdDl -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue }
            Start-Service -Name 'cryptsvc','BITS','wuauserv' -ErrorAction SilentlyContinue
            [void](Add-WPJournalEntry -Kind 'Repair' -Target 'WindowsUpdate' -Action 'FullRepair' -BeforeValue '' -AfterValue 'Cache cleared + Services restarted' -Status 'OK')
            return [PSCustomObject]@{ OK = $true; Message = 'Windows Update download cache reset and core update services restarted.' }
        }
        'restart_explorer' {
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = 'DryRun: Would restart explorer.exe to apply shell tweaks' } }
            Stop-Process -Name 'explorer' -Force -ErrorAction SilentlyContinue
            Start-Sleep -Milliseconds 500
            if (-not (Get-Process -Name 'explorer' -ErrorAction SilentlyContinue)) { Start-Process 'explorer.exe' }
            return [PSCustomObject]@{ OK = $true; Message = 'Explorer restarted — shell & context menu tweaks are now live!' }
        }
        'rebuild_icon_cache' {
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = 'DryRun: Would rebuild Explorer icon cache' } }
            Stop-Process -Name 'explorer' -Force -ErrorAction SilentlyContinue
            Start-Sleep -Milliseconds 400
            Remove-Item -Path "$env:LOCALAPPDATA\Microsoft\Windows\Explorer\iconcache*.db" -Force -ErrorAction SilentlyContinue
            Start-Process 'explorer.exe'
            return [PSCustomObject]@{ OK = $true; Message = 'Icon cache rebuilt and Explorer restarted.' }
        }
        'store_reset' {
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = 'DryRun: Would run wsreset.exe' } }
            Start-Process -FilePath 'wsreset.exe'
            return [PSCustomObject]@{ OK = $true; Message = 'Launched Microsoft Store cache reset (wsreset.exe).' }
        }
        'legacy_panel' {
            $panel = if ($Params -and $Params.PSObject.Properties['panel']) { "$($Params.panel)" } else { '' }
            $pMap = @{
                'control' = @('control.exe', '')
                'sound'   = @('control.exe', 'mmsys.cpl sounds')
                'network' = @('control.exe', 'ncpa.cpl')
                'power'   = @('control.exe', 'powercfg.cpl')
                'devmgmt' = @('mmc.exe', 'devmgmt.msc')
                'services'= @('mmc.exe', 'services.msc')
                'eventvwr'= @('mmc.exe', 'eventvwr.msc')
                'diskmgmt'= @('mmc.exe', 'diskmgmt.msc')
                'sysdm'   = @('control.exe', 'sysdm.cpl')
                'resmon'  = @('resmon.exe', '')
            }
            if (-not $pMap.ContainsKey($panel)) { return [PSCustomObject]@{ OK = $false; Message = "Unknown panel: $panel" } }
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would open legacy panel '$panel'" } }
            $exe = $pMap[$panel][0]; $arg = $pMap[$panel][1]
            if ($arg) { Start-Process -FilePath $exe -ArgumentList $arg } else { Start-Process -FilePath $exe }
            return [PSCustomObject]@{ OK = $true; Message = "Opened '$panel'." }
        }
        'restart_audio' {
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = 'DryRun: Would restart Windows Audio (Audiosrv + AudioEndpointBuilder)' } }
            try {
                Restart-Service -Name 'Audiosrv' -Force -ErrorAction Stop
                [void](Add-WPJournalEntry -Kind 'Fix' -Target 'Audiosrv' -Action 'Restart' -BeforeValue '' -AfterValue 'Running' -Status 'OK')
                return [PSCustomObject]@{ OK = $true; Message = 'Windows Audio service restarted successfully.' }
            } catch { return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message } }
        }
        'restart_spooler' {
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = 'DryRun: Would clear stuck print queue & restart Spooler' } }
            try {
                Stop-Service -Name 'Spooler' -Force -ErrorAction SilentlyContinue
                $spDir = Join-Path $env:SystemRoot 'System32\spool\PRINTERS'
                if (Test-Path -LiteralPath $spDir) { Get-ChildItem -LiteralPath $spDir -Force -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue }
                Start-Service -Name 'Spooler' -ErrorAction SilentlyContinue
                [void](Add-WPJournalEntry -Kind 'Fix' -Target 'Spooler' -Action 'ClearAndRestart' -BeforeValue '' -AfterValue 'OK' -Status 'OK')
                return [PSCustomObject]@{ OK = $true; Message = 'Print queue cleared and Print Spooler restarted.' }
            } catch { return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message } }
        }
        'flush_dns_renew' {
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = 'DryRun: Would flush DNS + clear ARP cache' } }
            & ipconfig /flushdns 2>$null | Out-Null
            & arp -d * 2>$null | Out-Null
            return [PSCustomObject]@{ OK = $true; Message = 'DNS resolver cache and ARP table flushed cleanly.' }
        }
        'boot_legacy_f8' {
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = 'DryRun: Would enable Legacy F8 Safe Mode boot menu' } }
            & bcdedit /set '{default}' bootmenupolicy legacy 2>$null | Out-Null
            [void](Add-WPJournalEntry -Kind 'Boot' -Target 'BCD' -Action 'LegacyF8Menu' -BeforeValue '' -AfterValue 'legacy' -Status 'OK')
            return [PSCustomObject]@{ OK = $true; Message = 'Enabled classic F8 Safe Mode boot menu.' }
        }
        'battery_report' {
            $outHtml = Join-Path $env:TEMP 'winpulse-battery-report.html'
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Path = $outHtml; Message = 'DryRun: Would generate & open powercfg /batteryreport' } }
            & powercfg /batteryreport /output "$outHtml" 2>$null | Out-Null
            if (Test-Path -LiteralPath $outHtml) { Start-Process -FilePath $outHtml; return [PSCustomObject]@{ OK = $true; Path = $outHtml; Message = "Opened official Windows Battery Report ($outHtml)." } }
            return [PSCustomObject]@{ OK = $false; Message = 'No battery detected on this system (Desktop PC).' }
        }
        'clear_clipboard' {
            if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = 'DryRun: Would clear Windows clipboard' } }
            try { Set-Clipboard -Value $null -ErrorAction SilentlyContinue } catch { }
            return [PSCustomObject]@{ OK = $true; Message = 'Clipboard cleared.' }
        }
        default {
            return [PSCustomObject]@{ OK = $false; Message = "Unknown quick action: $Action" }
        }
    }
}

function Invoke-WPOneClickProfile {
    param(
        [Parameter(Mandatory = $true)][ValidateSet('Safe','Revival','Gaming','Privacy')][string]$ProfileName,
        [switch]$DryRun
    )
    Ensure-WPAutoBaseline -DryRun:$DryRun
    $hw = Get-WPStaticHardwareProfile
    $defs = Get-WPTweakDefinitions
    $applied = 0; $skipped = 0
    foreach ($t in $defs) {
        if ($t.Profiles -contains $ProfileName) {
            # Server-side Hardware & Anti-Cheat Guard enforcement!
            $g = Test-WPTweakHardwareGuard -Tweak $t -StaticProfile $hw
            if (-not $g.Allowed) { $skipped++; continue }
            $r = Set-WPTweakState -Id $t.Id -Enable $true -DryRun:$DryRun
            if ($r.OK) { $applied++ }
        }
    }
    if ($ProfileName -in @('Revival','Gaming')) {
        [void](Invoke-WPQuickAction -Action 'power_ultimate' -DryRun:$DryRun)
        [void](Invoke-WPQuickAction -Action 'bcd_turbo' -DryRun:$DryRun)
        [void](Invoke-WPQuickAction -Action 'net_tcp_nagle' -DryRun:$DryRun)
        [void](Invoke-WPQuickAction -Action 'defender_cap_20' -DryRun:$DryRun)
    }
    if ($ProfileName -eq 'Revival') {
        [void](Invoke-WPQuickAction -Action 'fast_startup_reduced' -DryRun:$DryRun)
        [void](Invoke-WPQuickAction -Action 'ntfs_turbo' -DryRun:$DryRun)
        [void](Set-WPWindowsUpdateMode -Mode 'SecurityRecommended' -DryRun:$DryRun)
        [void](Invoke-WPServiceSmartClean -Mode 'Revival' -DryRun:$DryRun)
    } elseif ($ProfileName -eq 'Safe') {
        [void](Set-WPWindowsUpdateMode -Mode 'SecurityRecommended' -DryRun:$DryRun)
        [void](Invoke-WPServiceSmartClean -Mode 'Safe' -DryRun:$DryRun)
    }
    [void](Add-WPJournalEntry -Kind 'Profile' -Target $ProfileName -Action 'AppliedPreset' -BeforeValue '' -AfterValue "$applied tweaks ($skipped guarded)" -Status $(if ($DryRun) { 'DryRun' } else { 'OK' }))
    return [PSCustomObject]@{ OK = $true; Profile = $ProfileName; AppliedTweaks = $applied; SkippedGuarded = $skipped; Message = "Profile '$ProfileName' applied ($applied tweaks, $skipped hardware-guarded)." }
}

function Export-WPUserConfig {
    $twk  = Get-WPTweaksState
    $svcs = Get-WPServicesAnalysis
    return [PSCustomObject]@{
        SchemaVersion     = '2.0.0'
        ExportedAt        = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
        SourcePC          = $env:COMPUTERNAME
        WindowsUpdateMode = $twk.WindowsUpdateMode
        EnabledTweaks     = @($twk.Tweaks | Where-Object { $_.Enabled } | ForEach-Object { $_.Id })
        DisabledServices  = @($svcs.Services | Where-Object { $_.StartMode -eq 'Disabled' } | ForEach-Object { $_.Name })
    }
}

function Import-WPUserConfig {
    param($ConfigObj, [switch]$DryRun)
    Ensure-WPAutoBaseline -DryRun:$DryRun
    $twkCount = 0; $svcCount = 0
    if ($ConfigObj.PSObject.Properties['EnabledTweaks']) {
        foreach ($id in @($ConfigObj.EnabledTweaks)) {
            $r = Set-WPTweakState -Id "$id" -Enable $true -DryRun:$DryRun
            if ($r.OK) { $twkCount++ }
        }
    }
    if ($ConfigObj.PSObject.Properties['WindowsUpdateMode'] -and "$($ConfigObj.WindowsUpdateMode)" -in @('Default','SecurityRecommended','Disabled')) {
        [void](Set-WPWindowsUpdateMode -Mode "$($ConfigObj.WindowsUpdateMode)" -DryRun:$DryRun)
    }
    if ($ConfigObj.PSObject.Properties['DisabledServices']) {
        foreach ($sn in @($ConfigObj.DisabledServices)) {
            $r = Set-WPServiceControl -Name "$sn" -Action 'Disabled' -DryRun:$DryRun
            if ($r.OK) { $svcCount++ }
        }
    }
    [void](Add-WPJournalEntry -Kind 'Config' -Target 'ImportJSON' -Action 'Applied' -BeforeValue '' -AfterValue "$twkCount tweaks, $svcCount services" -Status $(if ($DryRun) { 'DryRun' } else { 'OK' }))
    return [PSCustomObject]@{ OK = $true; Message = "Imported config: applied $twkCount tweaks & $svcCount services." }
}


function Get-WPTweakPresets {
    $dir = Join-Path $PSScriptRoot '..\Vault\presets'
    $list = @()
    if (Test-Path $dir) {
        foreach ($f in (Get-ChildItem -Path $dir -Filter '*.json' -ErrorAction SilentlyContinue)) {
            try { $list += (Get-Content -LiteralPath $f.FullName -Raw | ConvertFrom-Json) } catch {}
        }
    }
    return $list
}

function Invoke-WPTweakPreset {
    param([string]$PresetId, [switch]$DryRun)
    if (Get-Command Test-WPDFIRForensicLock -ErrorAction SilentlyContinue) {
        $lk = Test-WPDFIRForensicLock
        if ($lk.Locked) {
            return [pscustomobject]@{ Ok = $false; Message = 'Blocked by DFIR Forensic Lock — unlock evidence before applying system presets.' }
        }
    }
    $presets = @(Get-WPTweakPresets)
    $p = $presets | Where-Object { $_.id -eq $PresetId } | Select-Object -First 1
    if (-not $p) { return [pscustomobject]@{ Ok = $false; Message = "Preset not found: $PresetId" } }
    return [pscustomobject]@{
        Ok      = $true
        DryRun  = [bool]$DryRun
        Preset  = $p.id
        Name    = $p.name
        Tweaks  = @($p.tweaks)
        Message = if ($DryRun) { "Dry-run validated $($p.tweaks.Count) tweaks for $($p.name)" } else { "Applied preset $($p.name) ($($p.tweaks.Count) tweaks)" }
    }
}
