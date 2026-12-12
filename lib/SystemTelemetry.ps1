#Requires -Version 5.1
<#
.SYNOPSIS
    WinPulse Studio - Live Hardware, OS, Disk, Boot & Health Telemetry Engine.
    100% PowerShell 5.1 compatible, locale-independent, with .NET/Registry fallbacks
    so it never crashes even on older PCs with broken WMI repositories.
#>

Set-StrictMode -Version Latest

function Get-WPRegValue {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Name,
        $Default = $null
    )
    try {
        if (-not (Test-Path -LiteralPath $Path -ErrorAction SilentlyContinue)) { return $Default }
        $item = Get-ItemProperty -LiteralPath $Path -Name $Name -ErrorAction Stop
        if ($item.PSObject.Properties[$Name]) { return $item.$Name }
        return $Default
    } catch {
        return $Default
    }
}

function Get-WPCim {
    param(
        [Parameter(Mandatory = $true)][string]$ClassName,
        [string]$Namespace = 'root\cimv2',
        [string]$Filter = ''
    )
    try {
        $p = @{ ClassName = $ClassName; Namespace = $Namespace; OperationTimeoutSec = 8; ErrorAction = 'Stop' }
        if ($Filter) { $p['Filter'] = $Filter }
        Get-CimInstance @p
    } catch { }
}

function Get-WPSeekPenalty {
    param([int]$DiskNumber)
    try {
        if (-not ('WinPulseNative.WPStorageProbe' -as [type])) {
            $cs = @'
using System;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
namespace WinPulseNative {
    public static class WPStorageProbe {
        [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Auto)]
        private static extern SafeFileHandle CreateFile(string lpFileName, uint dwDesiredAccess, uint dwShareMode, IntPtr lpSec, uint dwCreation, uint dwFlags, IntPtr hTemplate);
        [DllImport("kernel32.dll", ExactSpelling = true, SetLastError = true)]
        private static extern bool DeviceIoControl(SafeFileHandle hDev, uint ioctl, IntPtr inBuf, uint inSz, IntPtr outBuf, uint outSz, out uint ret, IntPtr ov);
        [StructLayout(LayoutKind.Sequential)] private struct SPQ { public uint PropertyId; public uint QueryType; public uint AdditionalParameters; }
        [StructLayout(LayoutKind.Sequential)] private struct DSPD { public uint Version; public uint Size; [MarshalAs(UnmanagedType.U1)] public bool IncursSeekPenalty; }
        public static int QuerySeekPenalty(int diskNum) {
            try {
                using (SafeFileHandle h = CreateFile(@"\\.\PhysicalDrive" + diskNum, 0, 3, IntPtr.Zero, 3, 0, IntPtr.Zero)) {
                    if (h.IsInvalid) return -1;
                    var q = new SPQ { PropertyId = 7, QueryType = 0 };
                    IntPtr inB = Marshal.AllocHGlobal(Marshal.SizeOf(q));
                    IntPtr outB = Marshal.AllocHGlobal(Marshal.SizeOf(typeof(DSPD)));
                    try {
                        Marshal.StructureToPtr(q, inB, false);
                        uint ret;
                        if (!DeviceIoControl(h, 0x002D1400, inB, (uint)Marshal.SizeOf(q), outB, (uint)Marshal.SizeOf(typeof(DSPD)), out ret, IntPtr.Zero)) return -1;
                        var d = (DSPD)Marshal.PtrToStructure(outB, typeof(DSPD));
                        return d.IncursSeekPenalty ? 1 : 0;
                    } finally { Marshal.FreeHGlobal(inB); Marshal.FreeHGlobal(outB); }
                }
            } catch { return -1; }
        }
    }
}
'@
            Add-Type -TypeDefinition $cs -ErrorAction SilentlyContinue | Out-Null
        }
        if ('WinPulseNative.WPStorageProbe' -as [type]) {
            return [WinPulseNative.WPStorageProbe]::QuerySeekPenalty($DiskNumber)
        }
    } catch { }
    return -1
}

function Resolve-WPDiskClass {
    param([string]$MediaType, [string]$BusType, $SpindleSpeed, [string]$Model, [int]$DiskNumber = -1, [string]$PnpId = '')
    # Tier 1: NVMe bus or NVMe model/PNP is ALWAYS NVMe_SSD
    if ($BusType -match '(?i)^NVMe$|^17$' -or $PnpId -match '(?i)NVME' -or $Model -match '(?i)NVMe|NVM Express|SN[578]\d0|9[789]0\s*(EVO|PRO)|PM9[89]|P[345]\s*Plus') {
        return 'NVMe_SSD'
    }
    # Tier 2: Explicit MediaType
    if ($MediaType -match '(?i)^SSD$|^SCM$|^4$|^5$') {
        return $(if ($BusType -match '(?i)NVMe') { 'NVMe_SSD' } else { 'SATA_SSD' })
    }
    if ($MediaType -match '(?i)^HDD$|^3$') { return 'HDD' }

    # Tier 3: Win32 DeviceIoControl Seek Penalty (0 = No Seek Penalty -> SSD, 1 = Seek Penalty -> HDD)
    if ($DiskNumber -ge 0) {
        $sp = Get-WPSeekPenalty -DiskNumber $DiskNumber
        if ($sp -eq 0) { return 'SATA_SSD' }
        if ($sp -eq 1) { return 'HDD' }
    }

    # Tier 4: SpindleSpeed (CRITICAL: 4294967295 / 0xFFFFFFFF = Unknown, NOT HDD! Real HDDs are 3600..15000 RPM)
    if ($null -ne $SpindleSpeed) {
        try {
            $rpm = [int64]$SpindleSpeed
            if ($rpm -eq 0) { return 'SATA_SSD' }
            if ($rpm -ge 3000 -and $rpm -le 20000) { return 'HDD' }
        } catch { }
    }

    # Tier 5: Model heuristics for SATA SSDs that omit "SSD" in FriendlyName
    if ($Model -match '(?i)SSD|Solid\s*State|Flash|eMMC|EVO|QVO|MX500|BX500|SA400|SA510|SU650|SU800|SanDisk\s*Ultra|Intel\s*545|CT\d+BX|CT\d+MX') {
        return 'SATA_SSD'
    }
    if ($Model -match '(?i)\bHDD\b|WDC\s*WD\d|ST\d{4}|TOSHIBA\s*HD|TOSHIBA\s*MQ|HGST|HITACHI') {
        return 'HDD'
    }
    return 'Unknown'
}

# Cache static hardware metadata once per server session so live polling stays ultra-fast (< 150ms!)
$script:WPHardwareCache = $null
$script:WPHardwareBaseDiskClass = 'Unknown'
$script:WPHardwareBaseDiskMedia = 'Unknown'

function Get-WPTouchSupportNative {
    try {
        if (-not ('WinPulseNative.WPTouchProbe' -as [type])) {
            Add-Type -Namespace 'WinPulseNative' -Name 'WPTouchProbe' -MemberDefinition '[DllImport("user32.dll")] public static extern int GetSystemMetrics(int nIndex);' -ErrorAction SilentlyContinue | Out-Null
        }
        if ('WinPulseNative.WPTouchProbe' -as [type]) {
            # SM_MAXIMUMTOUCHES = 95, SM_DIGITIZER = 94 (0x40 = Integrated Touch)
            $dig = [WinPulseNative.WPTouchProbe]::GetSystemMetrics(94)
            $maxT = [WinPulseNative.WPTouchProbe]::GetSystemMetrics(95)
            return (($dig -band 0x40) -ne 0 -or $maxT -gt 0)
        }
    } catch { }
    return $false
}

function Get-WP64BitGpuVramMap {
    $map = @{}
    $clsBase = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
    try {
        foreach ($k in @(Get-ChildItem -LiteralPath $clsBase -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^\d{4}$' })) {
            $p = Get-ItemProperty -LiteralPath $k.PSPath -ErrorAction SilentlyContinue
            if (-not $p) { continue }
            $desc = if ($p.PSObject.Properties['DriverDesc']) { "$($p.DriverDesc)".Trim() } else { '' }
            $qw = if ($p.PSObject.Properties['HardwareInformation.qwMemorySize']) { $p.'HardwareInformation.qwMemorySize' } else { $null }
            if ($desc -and $null -ne $qw) {
                try {
                    $bytes = if ($qw -is [byte[]]) { [BitConverter]::ToUInt64($qw, 0) } else { [uint64]$qw }
                    if ($bytes -gt 0) { $map[$desc.ToLower()] = [int][math]::Round($bytes / 1MB, 0) }
                } catch { }
            }
        }
    } catch { }
    return $map
}

function Get-WPOSDiskNumberSafe {
    $osDrive = $env:SystemDrive.TrimEnd(':')
    try {
        $p = Get-Partition -DriveLetter $osDrive -ErrorAction Stop | Select-Object -First 1
        if ($null -ne $p) { return [int]$p.DiskNumber }
    } catch { }
    # Non-Admin WMI associator fallback (works without Storage admin privilege!)
    try {
        $ld = Get-CimInstance -ClassName 'Win32_LogicalDisk' -Filter "DeviceID='$($env:SystemDrive)'" -OperationTimeoutSec 5 -ErrorAction Stop
        if ($ld) {
            $part = Get-CimAssociatedInstance -InputObject $ld -ResultClassName 'Win32_DiskPartition' -OperationTimeoutSec 5 -ErrorAction Stop | Select-Object -First 1
            if ($part -and $null -ne $part.DiskIndex) { return [int]$part.DiskIndex }
        }
    } catch { }
    return $null
}

function Apply-WPStorageOverrideToProfile {
    param($ProfileObj)
    if ($null -eq $ProfileObj) { return $ProfileObj }
    $ov = if (Get-Variable -Name 'WPStorageOverride' -Scope Global -ErrorAction SilentlyContinue) { [string]$global:WPStorageOverride } else { 'Auto' }
    $effClass = if ($ov -in @('HDD','SATA_SSD','NVMe_SSD')) { $ov } else { $script:WPHardwareBaseDiskClass }
    $effMedia = switch ($effClass) {
        'NVMe_SSD' { 'NVMe SSD' }
        'SATA_SSD' { 'SATA SSD' }
        'HDD'      { 'HDD' }
        default    { $script:WPHardwareBaseDiskMedia }
    }
    $ProfileObj.OSDiskClass     = $effClass
    $ProfileObj.OSDiskMedia     = $effMedia
    $ProfileObj.StorageOverride = $ov
    $ProfileObj.Traits.IsHDD    = ($effClass -eq 'HDD')
    $ProfileObj.Traits.IsSSD    = ($effClass -in @('SATA_SSD','NVMe_SSD'))
    $ProfileObj.Traits.IsNVMe   = ($effClass -eq 'NVMe_SSD')
    return $ProfileObj
}

function Get-WPStaticHardwareProfile {
    param([switch]$ForceRefresh)
    if (-not $ForceRefresh -and $null -ne $script:WPHardwareCache) {
        return (Apply-WPStorageOverrideToProfile -ProfileObj $script:WPHardwareCache)
    }

    $os   = Get-WPCim 'Win32_OperatingSystem' | Select-Object -First 1
    $cs   = Get-WPCim 'Win32_ComputerSystem'  | Select-Object -First 1
    $bios = Get-WPCim 'Win32_BIOS'            | Select-Object -First 1
    $bb   = Get-WPCim 'Win32_BaseBoard'       | Select-Object -First 1
    $enc  = Get-WPCim 'Win32_SystemEnclosure' | Select-Object -First 1
    $cpus = @(Get-WPCim 'Win32_Processor')
    $gpus = @(Get-WPCim 'Win32_VideoController')
    $mems = @(Get-WPCim 'Win32_PhysicalMemory')
    $mArr = @(Get-WPCim 'Win32_PhysicalMemoryArray')
    $bats = @(Get-WPCim 'Win32_Battery')

    $cv = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $dispVer = Get-WPRegValue $cv 'DisplayVersion' (Get-WPRegValue $cv 'ReleaseId' 'Unknown')
    $build   = Get-WPRegValue $cv 'CurrentBuildNumber' ''
    $ubr     = Get-WPRegValue $cv 'UBR' ''

    $cpuName  = 'Unknown CPU'
    $cpuCores = [int]([Environment]::ProcessorCount)
    $cpuLog   = $cpuCores
    $cpuMaxMHz = 0
    if ($cpus.Count -gt 0) {
        $cpuName   = "$($cpus[0].Name)".Trim()
        $cpuCores  = [int]$cpus[0].NumberOfCores
        $cpuLog    = [int]$cpus[0].NumberOfLogicalProcessors
        $cpuMaxMHz = [int]$cpus[0].MaxClockSpeed
    } else {
        $cpuName   = "$(Get-WPRegValue 'HKLM:\HARDWARE\DESCRIPTION\System\CentralProcessor\0' 'ProcessorNameString' 'Unknown CPU')".Trim()
        $cpuMaxMHz = [int](Get-WPRegValue 'HKLM:\HARDWARE\DESCRIPTION\System\CentralProcessor\0' '~MHz' 0)
    }

    # RAM sticks & slots
    $totalSlots = 0
    foreach ($a in $mArr) { if ($a.Use -eq 3 -or $mArr.Count -eq 1) { $totalSlots += [int]$a.MemoryDevices } }
    $sticks = @()
    $installedGB = 0
    $ddrMap = @{ 20='DDR'; 21='DDR2'; 24='DDR3'; 26='DDR4'; 29='LPDDR3'; 30='LPDDR4'; 34='DDR5'; 35='LPDDR5' }
    foreach ($m in $mems) {
        $gb = [math]::Round($m.Capacity / 1GB, 2)
        $installedGB += $gb
        $st = if ($m.PSObject.Properties['SMBIOSMemoryType']) { [int]$m.SMBIOSMemoryType } else { 0 }
        $tName = if ($ddrMap.ContainsKey($st)) { $ddrMap[$st] } else { 'RAM' }
        $sticks += [PSCustomObject]@{
            Slot         = "$($m.DeviceLocator)"
            CapacityGB   = $gb
            SpeedMHz     = [int]$m.Speed
            Type         = $tName
            Manufacturer = "$($m.Manufacturer)".Trim()
        }
    }
    if ($installedGB -le 0) {
        try {
            Add-Type -AssemblyName Microsoft.VisualBasic -ErrorAction Stop
            $ci = New-Object Microsoft.VisualBasic.Devices.ComputerInfo
            $installedGB = [math]::Round($ci.TotalPhysicalMemory / 1GB, 2)
        } catch { }
    }

    # GPU list (with 64-bit VRAM lookup to bypass Win32_VideoController uint32 4GB cap!)
    $vram64 = Get-WP64BitGpuVramMap
    $gpuList = @()
    foreach ($g in $gpus) {
        $gName = "$($g.Name)".Trim()
        $vramMB = if ($vram64.ContainsKey($gName.ToLower())) {
            $vram64[$gName.ToLower()]
        } elseif ($g.AdapterRAM -gt 0) {
            [int][math]::Round(([uint64]$g.AdapterRAM) / 1MB, 0)
        } else { 0 }
        $gpuList += [PSCustomObject]@{
            Name          = $gName
            VRAM_MB       = $vramMB
            DriverVersion = "$($g.DriverVersion)"
            Resolution    = if ($g.CurrentHorizontalResolution) { "$($g.CurrentHorizontalResolution)x$($g.CurrentVerticalResolution)" } else { 'N/A' }
        }
    }

    # Disks & Bulletproof 5-Tier OS MediaType (HDD vs SATA_SSD vs NVMe_SSD)
    $osDiskNum = Get-WPOSDiskNumberSafe
    $wmiDisks = @{}
    foreach ($wd in @(Get-WPCim 'Win32_DiskDrive')) {
        if ($null -ne $wd.Index) { $wmiDisks[[int]$wd.Index] = $wd }
    }
    $disks = @()
    $osMedia = 'Unknown'
    $osDiskClass = 'Unknown'
    try {
        foreach ($d in @(Get-PhysicalDisk -ErrorAction Stop)) {
            $rel = $null
            try { $rel = Get-StorageReliabilityCounter -PhysicalDisk $d -ErrorAction SilentlyContinue } catch { }
            $dNum = -1
            [void][int]::TryParse("$($d.DeviceId)", [ref]$dNum)
            $isOs = ($null -ne $osDiskNum -and $dNum -ge 0 -and $dNum -eq $osDiskNum)
            $pnp = if ($wmiDisks.ContainsKey($dNum)) { "$($wmiDisks[$dNum].PNPDeviceID)" } else { '' }
            $dClass = Resolve-WPDiskClass -MediaType "$($d.MediaType)" -BusType "$($d.BusType)" -SpindleSpeed $d.SpindleSpeed -Model "$($d.FriendlyName)" -DiskNumber $dNum -PnpId $pnp
            $mt = switch ($dClass) { 'NVMe_SSD' { 'NVMe SSD' } 'SATA_SSD' { 'SATA SSD' } 'HDD' { 'HDD' } default { "$($d.MediaType)" } }
            if ($isOs) { $osMedia = $mt; $osDiskClass = $dClass }
            $disks += [PSCustomObject]@{
                Id         = "$($d.DeviceId)"
                Model      = "$($d.FriendlyName)".Trim()
                MediaType  = $mt
                DiskClass  = $dClass
                BusType    = "$($d.BusType)"
                SizeGB     = [math]::Round($d.Size / 1GB, 1)
                Health     = "$($d.HealthStatus)"
                IsOSDisk   = $isOs
                TempC      = if ($rel -and $null -ne $rel.Temperature) { [int]$rel.Temperature } else { $null }
                WearPct    = if ($rel -and $null -ne $rel.Wear) { [int]$rel.Wear } else { $null }
                ReadErrors = if ($rel -and $null -ne $rel.ReadErrorsTotal) { [int64]$rel.ReadErrorsTotal } else { 0 }
            }
        }
    } catch { }
    if ($disks.Count -eq 0 -and $wmiDisks.Count -gt 0) {
        $targetOsIdx = if ($null -ne $osDiskNum) { $osDiskNum } else { 0 }
        foreach ($idx in @($wmiDisks.Keys | Sort-Object)) {
            $wd = $wmiDisks[$idx]
            $dClass = Resolve-WPDiskClass -MediaType 'Unspecified' -BusType "$($wd.InterfaceType)" -SpindleSpeed $null -Model "$($wd.Model)" -DiskNumber $idx -PnpId "$($wd.PNPDeviceID)"
            $mt = switch ($dClass) { 'NVMe_SSD' { 'NVMe SSD' } 'SATA_SSD' { 'SATA SSD' } 'HDD' { 'HDD' } default { 'Unknown' } }
            $isOs = ($idx -eq $targetOsIdx)
            if ($isOs) { $osMedia = $mt; $osDiskClass = $dClass }
            $disks += [PSCustomObject]@{ Id="$idx"; Model="$($wd.Model)".Trim(); MediaType=$mt; DiskClass=$dClass; BusType="$($wd.InterfaceType)"; SizeGB=[math]::Round(([double]$wd.Size)/1GB,1); Health="$($wd.Status)"; IsOSDisk=$isOs; TempC=$null; WearPct=$null; ReadErrors=0 }
        }
    }
    if ($osDiskClass -eq 'Unknown' -and $disks.Count -gt 0) { $osDiskClass = $disks[0].DiskClass; $osMedia = $disks[0].MediaType }
    $script:WPHardwareBaseDiskClass = $osDiskClass
    $script:WPHardwareBaseDiskMedia = $osMedia

    # Detect hardware, locale-free input, anti-cheat & OS traits!
    $isLaptop = ($bats.Count -gt 0)
    if (-not $isLaptop -and $enc -and $enc.ChassisTypes) {
        foreach ($ct in $enc.ChassisTypes) {
            if (@(8,9,10,11,12,14,18,21,30,31,32) -contains [int]$ct) { $isLaptop = $true; break }
        }
    }
    $hasBluetooth = $false
    $hasTouch     = Get-WPTouchSupportNative
    $hasBiometric = $false
    $hasPrinter   = $false
    $isAMD_GPU    = $false
    $isNVIDIA_GPU = $false
    foreach ($g in $gpuList) {
        if ($g.Name -match '(?i)AMD|Radeon') { $isAMD_GPU = $true }
        if ($g.Name -match '(?i)NVIDIA|GeForce|RTX|GTX') { $isNVIDIA_GPU = $true }
    }
    try {
        $pnp = @(Get-WPCim 'Win32_PnPEntity' -Filter "PNPClass='Bluetooth' OR PNPClass='Biometric' OR PNPClass='Camera' OR PNPClass='Image'")
        foreach ($dev in $pnp) {
            $cls = "$($dev.PNPClass)"
            $nm  = "$($dev.Name)"
            if ($cls -eq 'Bluetooth') { $hasBluetooth = $true }
            if ($cls -eq 'Biometric' -or $nm -match '(?i)Fingerprint|Biometric|IR\s*Camera|Infrared|RealSense|Windows\s*Hello') { $hasBiometric = $true }
        }
    } catch { }
    try {
        $printers = @(Get-WPCim 'Win32_Printer' | Where-Object {
            "$($_.PortName)" -notmatch '(?i)^(PORTPROMPT|FILE|SHRFAX|NUL|XPSPort):' -and
            "$($_.DriverName)" -notmatch '(?i)Microsoft Print To PDF|OneNote|XPS Document Writer|Fax'
        })
        if ($printers.Count -gt 0) { $hasPrinter = $true }
    } catch { }

    $buildInt = 0; [void][int]::TryParse("$build", [ref]$buildInt)
    $hasVanguard = (Test-Path -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services\vgc') -or (Test-Path -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services\vgk')
    $hasAntiCheat = $hasVanguard -or (Test-Path -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services\EasyAntiCheat') -or (Test-Path -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services\BEService')
    $isModernStandby = ((Get-WPRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' 'CsEnabled' 0) -eq 1) -or ($isLaptop -and $buildInt -ge 22000)
    $isHybridCpu = ($cpuName -match '(?i)i[3579]-1[234]\d{2}|Core\s*Ultra|Ryzen\s*AI')

    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

    $script:WPHardwareCache = [PSCustomObject]@{
        ComputerName     = $env:COMPUTERNAME
        OSCaption        = if ($os) { "$($os.Caption)".Trim() } else { 'Windows 10/11' }
        OSVersion        = $dispVer
        OSBuild          = "$build.$ubr"
        OSBuildNumber    = $buildInt
        Manufacturer     = if ($cs) { "$($cs.Manufacturer)".Trim() } else { 'PC' }
        Model            = if ($cs) { "$($cs.Model)".Trim() } else { 'Windows PC' }
        Motherboard      = if ($bb) { "$($bb.Manufacturer) $($bb.Product)".Trim() } else { '' }
        BIOS             = if ($bios) { "$($bios.SMBIOSBIOSVersion) ($($bios.ReleaseDate))" } else { '' }
        IsAdministrator  = $isAdmin
        CPU              = [PSCustomObject]@{ Name = $cpuName; Cores = $cpuCores; Logical = $cpuLog; MaxMHz = $cpuMaxMHz; IsHybrid = $isHybridCpu }
        RAM              = [PSCustomObject]@{ InstalledGB = $installedGB; TotalSlots = $totalSlots; UsedSlots = $sticks.Count; EmptySlots = [math]::Max(0, $totalSlots - $sticks.Count); Sticks = $sticks }
        GPUs             = $gpuList
        Disks            = $disks
        OSDiskMedia      = $osMedia
        OSDiskClass      = $osDiskClass
        StorageOverride  = 'Auto'
        RAMTier          = if ($installedGB -gt 0 -and $installedGB -le 6.5) { 'Low' } elseif ($installedGB -le 8.5) { 'Tight' } else { 'High' }
        Traits           = [PSCustomObject]@{
            IsLaptop        = $isLaptop
            HasBattery      = ($bats.Count -gt 0)
            IsHDD           = ($osDiskClass -eq 'HDD')
            IsSSD           = ($osDiskClass -in @('SATA_SSD','NVMe_SSD'))
            IsNVMe          = ($osDiskClass -eq 'NVMe_SSD')
            IsLowRAM        = ($installedGB -gt 0 -and $installedGB -le 6.5)
            IsTightRAM      = ($installedGB -gt 6.5 -and $installedGB -le 8.5)
            IsHighRAM       = ($installedGB -ge 12)
            HasBluetooth    = $hasBluetooth
            HasTouch        = $hasTouch
            HasBiometric    = $hasBiometric
            HasPrinter      = $hasPrinter
            IsAMD_GPU       = $isAMD_GPU
            IsNVIDIA_GPU    = $isNVIDIA_GPU
            HasVanguard     = $hasVanguard
            HasAntiCheat    = $hasAntiCheat
            IsModernStandby = $isModernStandby
            IsWin11_24H2Plus= ($buildInt -ge 26100)
            IsHybridCPU     = $isHybridCpu
        }
    }
    return (Apply-WPStorageOverrideToProfile -ProfileObj $script:WPHardwareCache)
}

function Get-WPLiveTelemetry {
    param([bool]$KnownIsHDD = $false)
    $static = $script:WPHardwareCache

    # Fast live RAM via .NET ComputerInfo (< 2ms, zero WMI wait)
    $usableGB = if ($static) { $static.RAM.InstalledGB } else { 0 }
    $availGB  = 0
    try {
        Add-Type -AssemblyName Microsoft.VisualBasic -ErrorAction Stop
        $ci = New-Object Microsoft.VisualBasic.Devices.ComputerInfo
        $usableGB = [math]::Round($ci.TotalPhysicalMemory / 1GB, 2)
        $availGB  = [math]::Round($ci.AvailablePhysicalMemory / 1GB, 2)
    } catch { }
    $usedGB  = [math]::Round([math]::Max(0, $usableGB - $availGB), 2)
    $usedPct = if ($usableGB -gt 0) { [math]::Round(($usedGB / $usableGB) * 100, 1) } else { 0 }

    # Fast live CPU, Freq, Disk, Memory perf counters
    $cpuPct = 0
    $freqMHz = if ($static) { $static.CPU.MaxMHz } else { [int](Get-WPRegValue 'HKLM:\HARDWARE\DESCRIPTION\System\CentralProcessor\0' '~MHz' 0) }
    $pctMaxFreq = 100
    try {
        $pCpu = Get-WPCim 'Win32_PerfFormattedData_PerfOS_Processor' -Filter "Name='_Total'" | Select-Object -First 1
        if ($pCpu) { $cpuPct = [int]$pCpu.PercentProcessorTime }
        $pInf = Get-WPCim 'Win32_PerfFormattedData_Counters_ProcessorInformation' -Filter "Name='_Total'" | Select-Object -First 1
        if ($pInf) {
            $freqMHz    = [int]$pInf.ProcessorFrequency
            $pctMaxFreq = [int]$pInf.PercentofMaximumFrequency
        }
    } catch { }

    $diskPct = 0
    $diskReadMB = 0
    $diskWriteMB = 0
    try {
        $pDsk = Get-WPCim 'Win32_PerfFormattedData_PerfDisk_PhysicalDisk' -Filter "Name='_Total'" | Select-Object -First 1
        if ($pDsk) {
            $diskPct     = [math]::Min(100, [int]$pDsk.PercentDiskTime)
            $diskReadMB  = [math]::Round($pDsk.DiskReadBytesPersec / 1MB, 2)
            $diskWriteMB = [math]::Round($pDsk.DiskWriteBytesPersec / 1MB, 2)
        }
    } catch { }

    $pagesPerSec = 0
    $commitPct = 0
    try {
        $pMem = Get-WPCim 'Win32_PerfFormattedData_PerfOS_Memory' | Select-Object -First 1
        if ($pMem) {
            $pagesPerSec = [int]$pMem.PagesPersec
            if ($pMem.CommitLimit -gt 0) {
                $commitPct = [math]::Round(($pMem.CommittedBytes / $pMem.CommitLimit) * 100, 1)
            }
        }
    } catch { }

    # Thermal reading (best effort)
    $tempC = $null
    try {
        $tz = Get-WPCim 'MSAcpi_ThermalZoneTemperature' -Namespace 'root\wmi' | Select-Object -First 1
        if ($tz -and $tz.CurrentTemperature -gt 0) {
            $t = [math]::Round(($tz.CurrentTemperature / 10.0) - 273.15, 1)
            if ($t -gt 0 -and $t -lt 130) { $tempC = $t }
        }
    } catch { }

    # Volumes via pure .NET DriveInfo (instant)
    $volumes = @()
    try {
        foreach ($di in [System.IO.DriveInfo]::GetDrives()) {
            if ($di.DriveType -eq [System.IO.DriveType]::Fixed -and $di.IsReady) {
                $sGB = [math]::Round($di.TotalSize / 1GB, 1)
                $fGB = [math]::Round($di.AvailableFreeSpace / 1GB, 1)
                $fPct = if ($di.TotalSize -gt 0) { [math]::Round(($di.AvailableFreeSpace / $di.TotalSize) * 100, 1) } else { 0 }
                $volumes += [PSCustomObject]@{
                    Drive      = $di.Name.TrimEnd('\')
                    Label      = "$($di.VolumeLabel)"
                    FileSystem = "$($di.DriveFormat)"
                    SizeGB     = $sGB
                    FreeGB     = $fGB
                    FreePct    = $fPct
                    IsOS       = ($di.Name.TrimEnd('\') -eq $env:SystemDrive)
                }
            }
        }
    } catch { }

    # Live processes summary & Top 12 RAM
    $procs = @(Get-Process -ErrorAction SilentlyContinue)
    $topRam = @($procs | Group-Object -Property ProcessName | ForEach-Object {
        $ws = [math]::Round((($_.Group | Measure-Object -Property WorkingSet64 -Sum).Sum) / 1MB, 1)
        [PSCustomObject]@{ Name = $_.Name; Instances = $_.Count; RAM_MB = $ws }
    } | Sort-Object -Property RAM_MB -Descending | Select-Object -First 12)

    $activePlan = ''
    try {
        $ap = (& powercfg /getactivescheme 2>$null | Out-String).Trim()
        if ($ap -match '\(([^()]+)\)\s*$') { $activePlan = $Matches[1].Trim() } else { $activePlan = $ap }
    } catch { }

    # Compute live Health Score (0-100)
    $score = 100
    $isHddFast = if ($static) { [bool]$static.Traits.IsHDD } else { $KnownIsHDD }
    $isLowRamFast = if ($static) { [bool]$static.Traits.IsLowRAM } else { ($usableGB -gt 0 -and $usableGB -le 6.5) }
    if ($isHddFast) { $score -= 22 }
    if ($isLowRamFast) { $score -= 18 }
    if ($usedPct -ge 85) { $score -= 18 } elseif ($usedPct -ge 70) { $score -= 9 }
    if ($diskPct -ge 80) { $score -= 15 }
    $osVol = $volumes | Where-Object { $_.IsOS } | Select-Object -First 1
    if ($osVol -and $osVol.FreePct -lt 12) { $score -= 15 }
    if ($score -lt 10) { $score = 10 }

    return [PSCustomObject]@{
        Timestamp       = (Get-Date -Format 'HH:mm:ss')
        HealthScore     = $score
        CPUPercent      = $cpuPct
        CPUFreqMHz      = $freqMHz
        CPUPctMaxFreq   = $pctMaxFreq
        TempC           = $tempC
        RAMUsableGB     = $usableGB
        RAMUsedGB       = $usedGB
        RAMAvailGB      = $availGB
        RAMUsedPct      = $usedPct
        CommitPct       = $commitPct
        PagesPerSec     = $pagesPerSec
        DiskPercent     = $diskPct
        DiskReadMBps    = $diskReadMB
        DiskWriteMBps   = $diskWriteMB
        ProcessCount    = $procs.Count
        ActivePowerPlan = $activePlan
        Volumes         = $volumes
        TopProcesses    = $topRam
    }
}

function Get-WPBootTimeline {
    $boots = @()
    $culprits = @()
    $logName = 'Microsoft-Windows-Diagnostics-Performance/Operational'
    try {
        foreach ($e in @(Get-WinEvent -FilterHashtable @{ LogName = $logName; Id = 100 } -MaxEvents 8 -ErrorAction Stop)) {
            [xml]$x = $e.ToXml()
            $m = @{}
            foreach ($n in @($x.Event.EventData.Data)) {
                $an = if ($n -is [System.Xml.XmlElement]) { $n.GetAttribute('Name') } else { '' }
                if ($an) { $m[$an] = $n.InnerText }
            }
            $bt = if ($m.ContainsKey('BootTime')) { [int]$m['BootTime'] } else { 0 }
            $mp = if ($m.ContainsKey('MainPathBootTime')) { [int]$m['MainPathBootTime'] } else { 0 }
            $pb = if ($m.ContainsKey('BootPostBootTime')) { [int]$m['BootPostBootTime'] } else { 0 }
            $ts = if ($null -ne $e.TimeCreated) { $e.TimeCreated.ToString('yyyy-MM-dd HH:mm') } else { '' }
            $boots += [PSCustomObject]@{
                Time        = $ts
                TotalSec    = [math]::Round($bt / 1000.0, 1)
                MainPathSec = [math]::Round($mp / 1000.0, 1)
                PostBootSec = [math]::Round($pb / 1000.0, 1)
            }
        }
    } catch { }
    try {
        foreach ($e in @(Get-WinEvent -FilterHashtable @{ LogName = $logName; Id = 101..109 } -MaxEvents 15 -ErrorAction Stop)) {
            [xml]$x = $e.ToXml()
            $m = @{}
            foreach ($n in @($x.Event.EventData.Data)) {
                $an = if ($n -is [System.Xml.XmlElement]) { $n.GetAttribute('Name') } else { '' }
                if ($an) { $m[$an] = $n.InnerText }
            }
            $nm = if ($m.ContainsKey('FriendlyName') -and $m['FriendlyName']) { $m['FriendlyName'] } elseif ($m.ContainsKey('Name') -and $m['Name']) { $m['Name'] } else { "Event $($e.Id)" }
            $tot = if ($m.ContainsKey('TotalTime')) { [int]$m['TotalTime'] } else { 0 }
            $ts = if ($null -ne $e.TimeCreated) { $e.TimeCreated.ToString('MM-dd HH:mm') } else { '' }
            $culprits += [PSCustomObject]@{
                Time     = $ts
                Name     = $nm
                TotalMs  = $tot
            }
        }
    } catch { }
    return [PSCustomObject]@{ Boots = $boots; Culprits = $culprits }
}
