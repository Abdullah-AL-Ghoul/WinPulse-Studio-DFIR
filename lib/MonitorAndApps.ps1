#Requires -Version 5.1
<#
.SYNOPSIS
    WinPulse Studio v7.0 — Curated WinGet App Store (36 Apps + Upgrade All + Fixed Notepad++ & Non-Abort Batch),
    Live Process & Active TCP/UDP Ports Manager, Provider-Filtered Diagnostics,
    True Unbuffered Sequential Disk Benchmark (FILE_FLAG_NO_BUFFERING), Parallel DNS Racer & Accurate Battery Health.
#>

Set-StrictMode -Version Latest

function Get-WPWinGetCatalog {
    $hasWinget = ($null -ne (Get-Command 'winget.exe' -ErrorAction SilentlyContinue))
    $apps = @(
        @{ Id='Google.Chrome';                  Name='Google Chrome';         Cat='Browsers';     DescAr='متصفح جوجل السريع'; DescEn='Fast mainstream web browser' },
        @{ Id='Brave.Brave';                    Name='Brave Browser';         Cat='Browsers';     DescAr='متصفح سريع يحظر الإعلانات تلقائياً (أخف على الرام)'; DescEn='Privacy-first browser with built-in ad blocker' },
        @{ Id='Mozilla.Firefox';                Name='Mozilla Firefox';       Cat='Browsers';     DescAr='متصفح مفتوح المصدر ومستقر'; DescEn='Open-source browser with strong privacy' },
        @{ Id='Vivaldi.Vivaldi';                Name='Vivaldi';               Cat='Browsers';     DescAr='متصفح متقدم قابل للتخصيص'; DescEn='Power-user customizable browser' },
        @{ Id='voidtools.Everything';           Name='Everything Search';     Cat='Utilities';    DescAr='بديل خارق وفوري لـ Windows Search (5 MB رام فقط!)'; DescEn='Instant filename search (5MB RAM replacement for WSearch)' },
        @{ Id='AntibodySoftware.WizTree';       Name='WizTree';               Cat='Utilities';    DescAr='أسرع أداة لكشف الملفات التي تملأ القرص الصلب'; DescEn='Fastest disk space analyzer on Windows' },
        @{ Id='7zip.7zip';                      Name='7-Zip';                 Cat='Utilities';    DescAr='أخف وأقوى برنامج ضغط وفك ضغط مجاني'; DescEn='Lightweight open-source archive manager' },
        @{ Id='Microsoft.PowerToys';            Name='Microsoft PowerToys';   Cat='Utilities';    DescAr='مجموعة أدوات مايكروسوفت الاحترافية لويندوز'; DescEn='Official Microsoft power-user utilities suite' },
        @{ Id='ShareX.ShareX';                  Name='ShareX';                Cat='Utilities';    DescAr='تصوير الشاشة والفيديو بأعلى احترافية'; DescEn='Pro screenshot & screen recording tool' },
        @{ Id='CrystalDewWorld.CrystalDiskInfo';Name='CrystalDiskInfo';       Cat='Diagnostics';  DescAr='فحص صحة SMART وحرارة الأقراص HDD/SSD'; DescEn='Detailed HDD/SSD SMART health monitor' },
        @{ Id='REALiX.HWiNFO';                  Name='HWiNFO64';              Cat='Diagnostics';  DescAr='أقوى مراقب لحرارة وفولتية وترددات العتاد'; DescEn='Deep hardware sensor & thermal telemetry' },
        @{ Id='CPUID.CPU-Z';                    Name='CPU-Z';                 Cat='Diagnostics';  DescAr='فحص تفاصيل المعالج واللوحة والرام'; DescEn='CPU, motherboard, and RAM inspector' },
        @{ Id='TechPowerUp.GPU-Z';              Name='GPU-Z';                 Cat='Diagnostics';  DescAr='فحص تفاصيل وحرارة بطاقة الشاشة'; DescEn='Graphics card telemetry & BIOS info' },
        @{ Id='BleachBit.BleachBit';            Name='BleachBit';             Cat='Utilities';    DescAr='منظّف ملفات مفتوح المصدر وموثوق'; DescEn='Open-source deep junk cleaner' },
        @{ Id='Rufus.Rufus';                    Name='Rufus';                 Cat='Utilities';    DescAr='حرق نسخ ويندوز ولينكس على الفلاشة'; DescEn='Fast bootable USB creator' },
        @{ Id='Microsoft.Sysinternals.ProcessExplorer'; Name='Sysinternals Process Explorer'; Cat='Diagnostics'; DescAr='مدير مهام مايكروسوفت المتقدم'; DescEn='Microsoft official advanced Task Manager' },
        @{ Id='VideoLAN.VLC';                   Name='VLC Media Player';      Cat='Media';        DescAr='يشغّل جميع صيغ الفيديو والصوت بدون كودك'; DescEn='Universal open-source media player' },
        @{ Id='OBSProject.OBSStudio';           Name='OBS Studio';            Cat='Media';        DescAr='تسجيل الشاشة والبث المباشر مجاناً'; DescEn='Pro screen recorder and streaming studio' },
        @{ Id='Audacity.Audacity';              Name='Audacity';              Cat='Media';        DescAr='تحرير وتسجيل الصوت مجاناً'; DescEn='Open-source audio editor' },
        @{ Id='GIMP.GIMP';                      Name='GIMP';                  Cat='Media';        DescAr='بديل مجاني قوي للفوتوشوب'; DescEn='Free open-source image editor' },
        @{ Id='dotPDN.PaintDotNet';             Name='Paint.NET';             Cat='Media';        DescAr='محرر صور خفيف وسريع جداً'; DescEn='Fast lightweight image editor' },
        @{ Id='HandBrake.HandBrake';            Name='HandBrake';             Cat='Media';        DescAr='ضغط وتحويل الفيديوهات بجودة عالية'; DescEn='Open-source video transcoder' },
        @{ Id='Notepad++.Notepad++';            Name='Notepad++';             Cat='Productivity'; DescAr='محرر نصوص وأكواد خفيف وصاروخي'; DescEn='Ultra-fast lightweight text/code editor' },
        @{ Id='SumatraPDF.SumatraPDF';          Name='SumatraPDF';            Cat='Productivity'; DescAr='أسرع قارئ PDF للأجهزة الضعيفة'; DescEn='Instant ultra-lightweight PDF reader' },
        @{ Id='TheDocumentFoundation.LibreOffice'; Name='LibreOffice';        Cat='Productivity'; DescAr='حزمة أوفيس مجانية كاملة بديل MS Office'; DescEn='Free full-featured office suite' },
        @{ Id='Obsidian.Obsidian';              Name='Obsidian';              Cat='Productivity'; DescAr='تدوين الملاحظات والمعرفة بملفات Markdown'; DescEn='Local-first Markdown knowledge base' },
        @{ Id='RustDesk.RustDesk';              Name='RustDesk';              Cat='Productivity'; DescAr='تحكم عن بُعد مجاني وسريع ومفتوح المصدر'; DescEn='Open-source remote desktop alternative' },
        @{ Id='Microsoft.VisualStudioCode';     Name='VS Code';               Cat='Dev';          DescAr='أشهر محرر برمجة في العالم'; DescEn='Leading extensible code editor' },
        @{ Id='Git.Git';                        Name='Git for Windows';       Cat='Dev';          DescAr='نظام التحكم بالإصدارات Git'; DescEn='Distributed version control' },
        @{ Id='Microsoft.WindowsTerminal';      Name='Windows Terminal';      Cat='Dev';          DescAr='طرفية ويندوز الحديثة بتبويبات'; DescEn='Modern tabbed Windows command terminal' },
        @{ Id='OpenJS.NodeJS.LTS';              Name='Node.js LTS';           Cat='Dev';          DescAr='بيئة تشغيل جافاسكربت LTS'; DescEn='JavaScript runtime LTS' },
        @{ Id='Python.Python.3.13';             Name='Python 3.13';           Cat='Dev';          DescAr='لغة بايثون 3.13 الحديثة'; DescEn='Python 3.13 runtime' },
        @{ Id='Valve.Steam';                    Name='Steam';                 Cat='Gaming';       DescAr='منصة ألعاب Steam'; DescEn='PC gaming storefront & launcher' },
        @{ Id='Discord.Discord';                Name='Discord';               Cat='Gaming';       DescAr='محادثة صوتية ونصية للألعاب والفرق'; DescEn='Voice, video, and community chat' },
        @{ Id='Telegram.TelegramDesktop';       Name='Telegram Desktop';      Cat='Gaming';       DescAr='تطبيق تليجرام الخفيف للكمبيوتر'; DescEn='Fast desktop messaging app' },
        @{ Id='Guru3D.Afterburner';             Name='MSI Afterburner';       Cat='Gaming';       DescAr='مراقبة FPS وضبط المراوح وكرت الشاشة'; DescEn='GPU monitoring & fan curve utility' }
    )
    return [PSCustomObject]@{ WinGetAvailable = $hasWinget; Apps = $apps }
}

function Invoke-WPWinGetBatch {
    param([ValidateSet('install','upgrade_all')][string]$Mode, [string[]]$Ids = @(), [switch]$DryRun)
    if (-not $DryRun -and -not (Get-Command 'winget.exe' -ErrorAction SilentlyContinue)) {
        return [PSCustomObject]@{ OK = $false; Message = 'winget.exe is not installed on this PC (install App Installer from Microsoft Store).' }
    }
    if ($Mode -eq 'upgrade_all') {
        $cmd = 'winget upgrade --all --accept-source-agreements --accept-package-agreements --silent'
        if ($DryRun) { return [PSCustomObject]@{ OK = $true; Command = $cmd; Message = "DryRun: Would execute: $cmd" } }
        Start-Process -FilePath 'cmd.exe' -ArgumentList "/k title WinPulse WinGet Upgrade All & echo Running: $cmd & $cmd & echo. & echo DONE!"
        [void](Add-WPJournalEntry -Kind 'WinGet' -Target 'AllApps' -Action 'UpgradeAll' -BeforeValue '' -AfterValue 'Launched' -Status 'OK')
        return [PSCustomObject]@{ OK = $true; Command = $cmd; Message = 'Launched WinGet Upgrade All in live progress window.' }
    }
    # Allow '+' for packages like Notepad++.Notepad++ and chain with '&' so already-installed apps NEVER abort remaining installs!
    $cleanIds = @($Ids | Where-Object { $_ -match '^[A-Za-z0-9\.\-_\+]+$' })
    if ($cleanIds.Count -eq 0) { return [PSCustomObject]@{ OK = $false; Message = 'No valid package IDs selected.' } }
    $cmds = ($cleanIds | ForEach-Object { "winget install --id $_ -e --accept-source-agreements --accept-package-agreements --silent" }) -join ' & '
    if ($DryRun) { return [PSCustomObject]@{ OK = $true; Command = $cmds; Message = "DryRun: Would install $($cleanIds.Count) app(s) via WinGet." } }
    Start-Process -FilePath 'cmd.exe' -ArgumentList "/k title WinPulse WinGet Installer & $cmds & echo. & echo ALL INSTALLS FINISHED!"
    [void](Add-WPJournalEntry -Kind 'WinGet' -Target ($cleanIds -join ',') -Action 'BatchInstall' -BeforeValue '' -AfterValue "$($cleanIds.Count) apps" -Status 'OK')
    return [PSCustomObject]@{ OK = $true; Command = $cmds; Message = "Launched WinGet batch install for $($cleanIds.Count) app(s)." }
}

function Get-WPProcessesAndPorts {
    $procs = @()
    $pidMap = @{}
    $allProcs = @(Get-Process -ErrorAction SilentlyContinue)
    try {
        foreach ($p in $allProcs) { $pidMap[[int]$p.Id] = $p.ProcessName }
        foreach ($p in @($allProcs | Sort-Object -Property WorkingSet64 -Descending | Select-Object -First 80)) {
            $prio = 'Normal'; try { $prio = "$($p.PriorityClass)" } catch { }
            $cpuSec = 0; try { if ($null -ne $p.CPU) { $cpuSec = [math]::Round([double]$p.CPU, 1) } } catch { }
            $procs += [PSCustomObject]@{
                PID = [int]$p.Id; Name = $p.ProcessName; RAM_MB = [math]::Round($p.WorkingSet64 / 1MB, 1)
                CPU_Sec = $cpuSec; Threads = $(try { $p.Threads.Count } catch { 0 }); Priority = $prio
                Path = $(try { $p.Path } catch { '' }); Signature = $(try { if ($p.Path -and (Get-Command Get-DFIRSignatureInfo -ErrorAction SilentlyContinue)) { (Get-DFIRSignatureInfo $p.Path).signature } else { 'N/A' } } catch { 'N/A' })
            }
        }
    } finally {
        foreach ($p in $allProcs) { try { $p.Dispose() } catch { } }
    }

    $ports = @()
    try {
        $tcps = @(Get-NetTCPConnection -ErrorAction Stop | Where-Object { $_.State -in @('Established','Listen') } |
            Sort-Object @{ Expression = { if ($_.State -eq 'Established') { 0 } else { 1 } } }, LocalPort | Select-Object -First 65)
        foreach ($c in $tcps) {
            $op = [int]$c.OwningProcess
            $own = if ($pidMap.ContainsKey($op)) { $pidMap[$op] } else { "PID $op" }
            $ports += [PSCustomObject]@{
                Proto = 'TCP'; LocalAddr = "$($c.LocalAddress):$($c.LocalPort)"
                RemoteAddr = if ($c.State -eq 'Listen') { '*' } else { "$($c.RemoteAddress):$($c.RemotePort)" }
                State = "$($c.State)"; PID = $op; Process = $own
            }
        }
        foreach ($u in @(Get-NetUDPEndpoint -ErrorAction SilentlyContinue | Select-Object -First 25)) {
            $op = [int]$u.OwningProcess
            $own = if ($pidMap.ContainsKey($op)) { $pidMap[$op] } else { "PID $op" }
            $ports += [PSCustomObject]@{
                Proto = 'UDP'; LocalAddr = "$($u.LocalAddress):$($u.LocalPort)"; RemoteAddr = '*'; State = 'Bound'; PID = $op; Process = $own
            }
        }
    } catch { }
    if ($ports.Count -eq 0) {
        try {
            foreach ($line in @(& netstat.exe -ano -p tcp 2>$null | Select-Object -Skip 4 | Select-Object -First 60)) {
                # Locale-agnostic column parsing (works on Arabic/German/French Windows!)
                $parts = ($line.Trim() -split '\s+')
                if ($parts.Count -ge 5 -and $parts[0] -eq 'TCP' -and $parts[4] -match '^\d+$') {
                    $op = [int]$parts[4]
                    $own = if ($pidMap.ContainsKey($op)) { $pidMap[$op] } else { "PID $op" }
                    $ports += [PSCustomObject]@{ Proto='TCP'; LocalAddr=$parts[1]; RemoteAddr=$parts[2]; State=$parts[3]; PID=$op; Process=$own }
                }
            }
        } catch { }
    }

    return [PSCustomObject]@{ Processes = $procs; Connections = $ports }
}

function Set-WPProcessControl {
    param(
        [int]$TargetPid,
        [ValidateSet('Kill','High','AboveNormal','Normal','BelowNormal')][string]$Action,
        [string]$ExpectedName = '',
        [switch]$DryRun
    )
    if ($TargetPid -eq $PID) { return [PSCustomObject]@{ OK = $false; Message = 'Blocked: Cannot kill/modify WinPulse worker process.' } }
    $p = Get-Process -Id $TargetPid -ErrorAction SilentlyContinue
    if (-not $p) { return [PSCustomObject]@{ OK = $false; Message = "Process PID $TargetPid not found." } }
    try {
        if ($ExpectedName -and ($p.ProcessName -ine $ExpectedName)) {
            return [PSCustomObject]@{ OK = $false; Message = "PID reuse guard: PID $TargetPid is now '$($p.ProcessName)', not '$ExpectedName'." }
        }
        $protected = @('System','Idle','Registry','Memory Compression','smss','csrss','wininit','services','lsass','winlogon','dwm','svchost','sihost','MsMpEng','SecurityHealthService','WinPulseStudio')
        if ($protected -contains $p.ProcessName) {
            return [PSCustomObject]@{ OK = $false; Blocked = $true; Message = "Blocked: Cannot modify critical OS process '$($p.ProcessName)'." }
        }
        if ($DryRun) {
            return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would run '$Action' on $($p.ProcessName) (PID $TargetPid)" }
        }
        if ($Action -eq 'Kill') { Stop-Process -Id $TargetPid -Force -ErrorAction Stop }
        else { $p.PriorityClass = [System.Diagnostics.ProcessPriorityClass]::$Action }
        [void](Add-WPJournalEntry -Kind 'Process' -Target "$($p.ProcessName)($TargetPid)" -Action $Action -BeforeValue '' -AfterValue $Action -Status 'OK')
        return [PSCustomObject]@{ OK = $true; Message = "Process '$($p.ProcessName)' (PID $TargetPid) -> $Action." }
    } catch {
        return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message }
    } finally {
        try { $p.Dispose() } catch { }
    }
}

function Get-WPDeepDiagnostics {
    $probDevs = @()
    foreach ($d in @(Get-WPCim 'Win32_PnPEntity' -Filter 'ConfigManagerErrorCode <> 0')) {
        $probDevs += [PSCustomObject]@{ Name = "$($d.Name)"; Class = "$($d.PNPClass)"; ErrorCode = [int]$d.ConfigManagerErrorCode; DeviceID = "$($d.DeviceID)" }
    }

    $dmpDir = Get-WPRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl' 'MinidumpDir' (Join-Path $env:SystemRoot 'Minidump')
    $dmpDir = [Environment]::ExpandEnvironmentVariables("$dmpDir")
    $dumps = @()
    if ($dmpDir -and (Test-Path -LiteralPath $dmpDir -ErrorAction SilentlyContinue)) {
        foreach ($f in @(Get-ChildItem -LiteralPath $dmpDir -Filter '*.dmp' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 10)) {
            $dumps += [PSCustomObject]@{ Name = $f.Name; Date = $f.LastWriteTime.ToString('yyyy-MM-dd HH:mm'); SizeKB = [math]::Round($f.Length / 1KB, 0) }
        }
    }

    $since = (Get-Date).AddDays(-14)
    $sysErrs = @()
    try {
        $ev = @(Get-WinEvent -FilterHashtable @{ LogName='System'; Level=1,2; StartTime=$since } -MaxEvents 200 -ErrorAction Stop)
        $sysErrs = @($ev | Group-Object -Property ProviderName, Id | Sort-Object Count -Descending | Select-Object -First 10 | ForEach-Object {
            $s = $_.Group[0]
            $msg = "$($s.Message)" -replace '[\r\n]+', ' '
            if ($msg.Length -gt 140) { $msg = $msg.Substring(0, 140) + '...' }
            $ts = if ($null -ne $s.TimeCreated) { $s.TimeCreated.ToString('MM-dd HH:mm') } else { '' }
            [PSCustomObject]@{ Provider = $s.ProviderName; EventId = $s.Id; Count = $_.Count; LastSeen = $ts; Sample = $msg }
        })
    } catch { }

    $appCrashes = @()
    try {
        # Strictly filter ProviderName so ESENT/MsiInstaller/VSS events are NEVER misreported as crashes!
        $evA = @(Get-WinEvent -FilterHashtable @{ LogName='Application'; ProviderName=@('Application Error','Application Hang'); Id=1000,1002; StartTime=$since } -MaxEvents 120 -ErrorAction Stop)
        $appCrashes = @($evA | ForEach-Object {
            $an = if ($_.Properties -and $_.Properties.Count -gt 0) { "$($_.Properties[0].Value)" } else { 'Unknown' }
            [PSCustomObject]@{ App = $an; Id = $_.Id; Time = $_.TimeCreated }
        } | Group-Object -Property App, Id | Sort-Object Count -Descending | Select-Object -First 10 | ForEach-Object {
            $f = $_.Group[0]
            $ts = if ($null -ne $f.Time) { $f.Time.ToString('MM-dd HH:mm') } else { '' }
            [PSCustomObject]@{ App = $f.App; Type = if ($f.Id -eq 1000) { 'Crash' } else { 'Hang' }; Count = $_.Count; LastSeen = $ts }
        })
    } catch { }

    $optFeatures = @(
        @{ Name='NetFx3';                        Label='.NET Framework 3.5' },
        @{ Name='Microsoft-Windows-Subsystem-Linux'; Label='WSL (Windows Subsystem for Linux)' },
        @{ Name='Microsoft-Hyper-V-All';         Label='Hyper-V Virtualization' },
        @{ Name='Containers-DisposableClientVM'; Label='Windows Sandbox' },
        @{ Name='WorkFolders-Client';            Label='Work Folders Client (Bloat)' },
        @{ Name='Printing-XPSServices-Features'; Label='XPS Document Writer (Legacy)' },
        @{ Name='Recall';                        Label='Windows Recall AI (Privacy Risk)' }
    )

    return [PSCustomObject]@{
        ProblemDevices = $probDevs; Minidumps = $dumps; SystemErrors = $sysErrs; AppCrashes = $appCrashes; OptionalFeatures = $optFeatures
    }
}

function Set-WPOptionalFeatureState {
    param([string]$FeatureName, [bool]$Enable, [switch]$DryRun)
    $allowlist = @('NetFx3','Microsoft-Windows-Subsystem-Linux','Microsoft-Hyper-V-All','Containers-DisposableClientVM','WorkFolders-Client','Printing-XPSServices-Features','Recall','SMB1Protocol')
    if ($allowlist -notcontains $FeatureName) { return [PSCustomObject]@{ OK = $false; Message = "Feature '$FeatureName' is not in the curated allowlist." } }
    if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would $(if($Enable){'Enable'}else{'Disable'}) optional feature '$FeatureName'" } }
    try {
        if ($Enable) { Enable-WindowsOptionalFeature -Online -FeatureName $FeatureName -All -NoRestart -ErrorAction Stop | Out-Null }
        else { Disable-WindowsOptionalFeature -Online -FeatureName $FeatureName -NoRestart -ErrorAction Stop | Out-Null }
        [void](Add-WPJournalEntry -Kind 'Feature' -Target $FeatureName -Action $(if($Enable){'Enable'}else{'Disable'}) -BeforeValue '' -AfterValue "$Enable" -Status 'OK')
        return [PSCustomObject]@{ OK = $true; Message = "Feature '$FeatureName' updated (Enable=$Enable). Restart may be required." }
    } catch {
        return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message }
    }
}

# ==============================================================================
# TRUE UNBUFFERED DISK QUICK BENCHMARK (FILE_FLAG_NO_BUFFERING | WRITE_THROUGH)
# ==============================================================================
function Invoke-WPDiskQuickBench {
    param([switch]$DryRun)
    if ($DryRun) {
        return [PSCustomObject]@{ OK = $true; WriteMBps = 520.5; ReadMBps = 545.2; Unbuffered = $true; Rating = 'DryRun Simulated SSD'; Message = 'DryRun Unbuffered Disk Quick Bench complete.' }
    }
    $tmpFile = Join-Path $env:TEMP ("winpulse_bench_" + [guid]::NewGuid().ToString().Substring(0, 8) + '.tmp')
    try {
        # Check >= 256MB free space before benchmarking
        $di = New-Object System.IO.DriveInfo([System.IO.Path]::GetPathRoot($tmpFile))
        if ($di.AvailableFreeSpace -lt 268435456) {
            return [PSCustomObject]@{ OK = $false; Message = 'Insufficient free space (<256 MB) on temp volume for disk benchmark.' }
        }

        if (-not ('WinPulseNative.WPUnbufferedBench' -as [type])) {
            $cs = @'
using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
namespace WinPulseNative {
    public static class WPUnbufferedBench {
        private const uint GENERIC_READ  = 0x80000000;
        private const uint GENERIC_WRITE = 0x40000000;
        private const uint CREATE_ALWAYS = 2;
        private const uint OPEN_EXISTING = 3;
        private const uint FILE_FLAG_NO_BUFFERING  = 0x20000000;
        private const uint FILE_FLAG_WRITE_THROUGH = 0x80000000;
        [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        private static extern SafeFileHandle CreateFile(string name, uint access, uint share, IntPtr sec, uint disp, uint flags, IntPtr tmpl);
        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool WriteFile(SafeFileHandle h, IntPtr buf, uint count, out uint written, IntPtr ov);
        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool ReadFile(SafeFileHandle h, IntPtr buf, uint count, out uint read, IntPtr ov);
        public static double[] Run64MB(string path) {
            const int blockSize = 1048576; // 1 MB (sector-aligned)
            const int blocks = 64;
            IntPtr raw = Marshal.AllocHGlobal(blockSize + 4096);
            try {
                long addr = raw.ToInt64();
                long aligned = (addr + 4095) & ~4095L;
                IntPtr ptr = new IntPtr(aligned);
                byte[] seed = new byte[blockSize];
                new Random(42).NextBytes(seed);
                Marshal.Copy(seed, 0, ptr, blockSize);
                uint io;
                var swW = Stopwatch.StartNew();
                using (SafeFileHandle hW = CreateFile(path, GENERIC_WRITE, 0, IntPtr.Zero, CREATE_ALWAYS, FILE_FLAG_NO_BUFFERING | FILE_FLAG_WRITE_THROUGH, IntPtr.Zero)) {
                    if (hW.IsInvalid) throw new IOException("CreateFile write failed: " + Marshal.GetLastWin32Error());
                    for (int i = 0; i < blocks; i++) {
                        if (!WriteFile(hW, ptr, blockSize, out io, IntPtr.Zero) || io != blockSize) throw new IOException("WriteFile failed");
                    }
                }
                swW.Stop();
                var swR = Stopwatch.StartNew();
                using (SafeFileHandle hR = CreateFile(path, GENERIC_READ, 0, IntPtr.Zero, OPEN_EXISTING, FILE_FLAG_NO_BUFFERING, IntPtr.Zero)) {
                    if (hR.IsInvalid) throw new IOException("CreateFile read failed: " + Marshal.GetLastWin32Error());
                    for (int i = 0; i < blocks; i++) {
                        if (!ReadFile(hR, ptr, blockSize, out io, IntPtr.Zero) || io == 0) break;
                    }
                }
                swR.Stop();
                return new double[] { blocks / Math.Max(0.005, swW.Elapsed.TotalSeconds), blocks / Math.Max(0.005, swR.Elapsed.TotalSeconds) };
            } finally { Marshal.FreeHGlobal(raw); }
        }
    }
}
'@
            Add-Type -TypeDefinition $cs -ErrorAction Stop | Out-Null
        }
        $res = [WinPulseNative.WPUnbufferedBench]::Run64MB($tmpFile)
        $wMBps = [math]::Round($res[0], 1)
        $rMBps = [math]::Round($res[1], 1)
        $tier  = if ($rMBps -ge 1000) { 'NVMe High-Speed' } elseif ($rMBps -ge 250) { 'SATA SSD' } else { 'HDD / Slow Storage' }
        return [PSCustomObject]@{ OK = $true; WriteMBps = $wMBps; ReadMBps = $rMBps; Unbuffered = $true; Rating = $tier; Message = "True Unbuffered Disk Bench (64MB): Write $wMBps MB/s | Read $rMBps MB/s ($tier)" }
    } catch {
        return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message }
    } finally {
        if (Test-Path -LiteralPath $tmpFile) { Remove-Item -LiteralPath $tmpFile -Force -ErrorAction SilentlyContinue }
    }
}

# ==============================================================================
# PARALLEL DNS LATENCY RACER (ALL 5 SERVERS CONCURRENTLY — ~1.2s TOTAL!)
# ==============================================================================
function Invoke-WPDnsLatencyBench {
    param([switch]$DryRun)
    $servers = @(
        @{ Preset='cloudflare'; Name='Cloudflare'; IP='1.1.1.1' },
        @{ Preset='google';     Name='Google DNS'; IP='8.8.8.8' },
        @{ Preset='quad9';      Name='Quad9';      IP='9.9.9.9' },
        @{ Preset='adguard';    Name='AdGuard';    IP='94.140.14.14' },
        @{ Preset='opendns';    Name='OpenDNS';    IP='208.67.222.222' }
    )
    if ($DryRun) {
        $sim = @(
            [PSCustomObject]@{ Preset='cloudflare'; Name='Cloudflare'; IP='1.1.1.1'; AvgMs=14; Reachable=$true },
            [PSCustomObject]@{ Preset='google';     Name='Google DNS'; IP='8.8.8.8'; AvgMs=21; Reachable=$true },
            [PSCustomObject]@{ Preset='quad9';      Name='Quad9';      IP='9.9.9.9'; AvgMs=28; Reachable=$true },
            [PSCustomObject]@{ Preset='adguard';    Name='AdGuard';    IP='94.140.14.14'; AvgMs=39; Reachable=$true },
            [PSCustomObject]@{ Preset='opendns';    Name='OpenDNS';    IP='208.67.222.222'; AvgMs=44; Reachable=$true }
        )
        return [PSCustomObject]@{ OK = $true; Results = $sim; Fastest = $sim[0]; Message = 'DryRun DNS Race: Cloudflare (14 ms) fastest.' }
    }
    $pings = @(); $tasks = @()
    try {
        foreach ($s in $servers) {
            $p = New-Object System.Net.NetworkInformation.Ping
            $pings += $p
            $tasks += [PSCustomObject]@{ Server = $s; Task = $p.SendPingAsync($s.IP, 1200) }
        }
        $rawTasks = [System.Threading.Tasks.Task[]]@($tasks | ForEach-Object { $_.Task })
        try { [void][System.Threading.Tasks.Task]::WaitAll($rawTasks, 2200) } catch { }
        $results = @()
        foreach ($item in $tasks) {
            $ok = $false; $ms = 9999
            try {
                if ($item.Task.Status -eq [System.Threading.Tasks.TaskStatus]::RanToCompletion -and $item.Task.Result.Status -eq [System.Net.NetworkInformation.IPStatus]::Success) {
                    $ok = $true; $ms = [int]$item.Task.Result.RoundtripTime
                }
            } catch { }
            $results += [PSCustomObject]@{ Preset=$item.Server.Preset; Name=$item.Server.Name; IP=$item.Server.IP; AvgMs=$ms; Reachable=$ok }
        }
    } finally {
        foreach ($p in $pings) { try { $p.Dispose() } catch { } }
    }
    $sorted = @($results | Sort-Object -Property AvgMs)
    $best = $sorted | Where-Object { $_.Reachable } | Select-Object -First 1
    $msg = if ($best) { "Fastest DNS: $($best.Name) ($($best.IP)) at $($best.AvgMs) ms" } else { 'No internet / ICMP blocked (offline).' }
    return [PSCustomObject]@{ OK = $true; Results = $sorted; Fastest = $best; Message = $msg }
}

function Get-WPBatteryHealth {
    $bat = Get-WPCim 'Win32_Battery' | Select-Object -First 1
    if (-not $bat) { return [PSCustomObject]@{ HasBattery = $false; Status = 'Desktop / No Battery' } }
    $design = 0; $full = 0; $cycles = 0
    try { $sd = Get-WPCim 'BatteryStaticData' -Namespace 'root\wmi' | Select-Object -First 1; if ($sd -and $sd.DesignedCapacity) { $design = [int]$sd.DesignedCapacity } } catch { }
    try { $fc = Get-WPCim 'BatteryFullChargedCapacity' -Namespace 'root\wmi' | Select-Object -First 1; if ($fc -and $fc.FullChargedCapacity) { $full = [int]$fc.FullChargedCapacity } } catch { }
    try { $cc = Get-WPCim 'BatteryCycleCount' -Namespace 'root\wmi' | Select-Object -First 1; if ($cc -and $cc.CycleCount) { $cycles = [int]$cc.CycleCount } } catch { }
    $healthPct = if ($design -gt 0 -and $full -gt 0) { [math]::Min(100, [math]::Round(($full / $design) * 100, 1)) } else { $null }
    $wearPct   = if ($null -ne $healthPct) { [math]::Max(0, [math]::Round(100 - $healthPct, 1)) } else { $null }
    $chgPct = if ($null -ne $bat.EstimatedChargeRemaining) { [int]$bat.EstimatedChargeRemaining } else { 0 }
    # BatteryStatus: 2=AC/NotCharging, 6=Charging, 7=ChargingHigh, 8=ChargingLow, 9=ChargingCritical
    $plugged = ([int]$bat.BatteryStatus -in @(2, 6, 7, 8, 9))
    return [PSCustomObject]@{
        HasBattery = $true; ChargePct = $chgPct; IsPluggedIn = $plugged
        DesignMWh = $design; FullChargeMWh = $full; HealthPct = $healthPct; WearPct = $wearPct; CycleCount = $cycles; Status = "$($bat.Status)"
    }
}
