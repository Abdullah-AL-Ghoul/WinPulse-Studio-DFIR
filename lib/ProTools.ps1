#Requires -Version 5.1
<#
.SYNOPSIS
    WinPulse Studio v7.0 — Hardened Pro Tools Suite:
      - HOSTS Telemetry Shield + Editor (Backup, ReadOnly clear, Lock retry, IPAddress.TryParse, Remove entry)
      - PCIe MSI Mode Manager (Strict VEN/DEV regex, boot-storage HighRisk flag, BeforeValue + Undo)
      - Live Ping (strict validation + Dispose)
      - HKCU + HKLM + IFEO Registry Rescue (verified removal)
      - Drivers Backup (5GB free-space guard + error capture)
      - Standalone .ps1 Exporter (#Requires Admin, escaped quotes, uint32 DWord, WU Mode)
      - ISLC Standby Purger (real Standby Cache MB measurement, Win32 error check, privilege revert, hex NTSTATUS)
      - Disk Space Hunter + Silent SHFileOperation Recycle Bin (trailing-\ + reparse guard + safe folder allowlist)
      - GPU Shader Cache Cleaner (incl. modern NVIDIA PerDriverVersion, AMD VkCache/DxcCache, DirectX)
      - Tunero Hardware Checks (SMBIOS DDR3/DDR4/DDR5 XMP + >=15Hz refresh delta)
      - Defender Exclusions (blocks drive roots, OS dirs, wildcards)
      - Native wlanapi.dll Wi-Fi Diagnostics & Profiles (100% locale-independent for Arabic/any Windows + Masked GET / POST reveal)
      - Context Menu Manager (HKLM+HKCU Blocked, InprocServer32 DLL & Microsoft tag, verified toggle)
      - Multi-Browser Safe Cache Cleaner (running browser protection, all Chromium profiles, exact deleted bytes)
      - Windows License & OEM Key Viewer (Masked GET / POST reveal, all LicenseStatus codes 0-6)
#>

Set-StrictMode -Version Latest

# ==============================================================================
# SHARED SILENT RECYCLE BIN HELPER (ZERO BLOCKING GUI DIALOGS!)
# ==============================================================================
function Invoke-WPSilentRecycleFile {
    param([Parameter(Mandatory = $true)][string]$FullPath)
    if (-not ('WinPulseNative.WPSilentRecycle' -as [type])) {
        $cs = @'
using System;
using System.Runtime.InteropServices;
namespace WinPulseNative {
    public static class WPSilentRecycle {
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        private struct SHFILEOPSTRUCT {
            public IntPtr hwnd;
            public uint wFunc;
            [MarshalAs(UnmanagedType.LPWStr)] public string pFrom;
            [MarshalAs(UnmanagedType.LPWStr)] public string pTo;
            public ushort fFlags;
            [MarshalAs(UnmanagedType.Bool)] public bool fAnyOperationsAborted;
            public IntPtr hNameMappings;
            [MarshalAs(UnmanagedType.LPWStr)] public string lpszProgressTitle;
        }
        [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
        private static extern int SHFileOperation(ref SHFILEOPSTRUCT lpFileOp);
        public static int Recycle(string path) {
            var op = new SHFILEOPSTRUCT();
            op.wFunc = 3; // FO_DELETE
            op.pFrom = path + "\0\0";
            // FOF_SILENT(0x04) | FOF_NOCONFIRMATION(0x10) | FOF_ALLOWUNDO(0x40) | FOF_NOERRORUI(0x0400)
            op.fFlags = 0x0454;
            return SHFileOperation(ref op);
        }
    }
}
'@
        Add-Type -TypeDefinition $cs -ErrorAction Stop | Out-Null
    }
    return ([WinPulseNative.WPSilentRecycle]::Recycle($FullPath) -eq 0)
}

function Test-WPHasReparseAncestor {
    param([string]$FullPath)
    try {
        $cur = $FullPath
        while ($cur) {
            if (Test-Path -LiteralPath $cur -ErrorAction SilentlyContinue) {
                $attr = [System.IO.File]::GetAttributes($cur)
                if (($attr -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { return $true }
            }
            $parent = [System.IO.Path]::GetDirectoryName($cur)
            if (-not $parent -or $parent -eq $cur) { break }
            $cur = $parent
        }
    } catch { return $true }
    return $false
}

# ==============================================================================
# 1. HOSTS TELEMETRY SHIELD & EDITOR
# ==============================================================================
function Get-WPHostsShieldDomains {
    return @(
        'vortex.data.microsoft.com','vortex-win.data.microsoft.com','telecommand.telemetry.microsoft.com',
        'oca.telemetry.microsoft.com','sqm.telemetry.microsoft.com','watson.telemetry.microsoft.com',
        'watson.ppe.telemetry.microsoft.com','redir.metaservices.microsoft.com','choice.microsoft.com',
        'df.telemetry.microsoft.com','reports.wes.df.telemetry.microsoft.com','wes.df.telemetry.microsoft.com',
        'services.wes.df.telemetry.microsoft.com','sqm.df.telemetry.microsoft.com','telemetry.microsoft.com',
        'telemetry.appex.bing.net','telemetry.urs.microsoft.com','settings-sandbox.data.microsoft.com',
        'vortex-sandbox.data.microsoft.com','survey.watson.microsoft.com','watson.live.com',
        'statsfe2.ws.microsoft.com','corpext.msitadfs.glbdns2.microsoft.com','compatexchange.cloudapp.net',
        'diagnostics.support.microsoft.com','corp.sts.microsoft.com','statsfe1.ws.microsoft.com','feedback.windows.com'
    )
}

function Write-WPHostsSafe {
    param([string]$HostsPath, [string[]]$Lines)
    $bak = Join-Path $script:WPVaultRoot 'hosts.bak'
    if (-not (Test-Path -LiteralPath $bak) -and (Test-Path -LiteralPath $HostsPath)) {
        try { Copy-Item -LiteralPath $HostsPath -Destination $bak -Force -ErrorAction SilentlyContinue } catch { }
    }
    if (Test-Path -LiteralPath $HostsPath) {
        try {
            $fi = New-Object System.IO.FileInfo($HostsPath)
            if ($fi.IsReadOnly) { $fi.IsReadOnly = $false }
        } catch { }
    }
    $enc = New-Object System.Text.UTF8Encoding($false)
    for ($try = 1; $try -le 3; $try++) {
        try {
            [System.IO.File]::WriteAllLines($HostsPath, $Lines, $enc)
            return
        } catch {
            if ($try -eq 3) { throw }
            Start-Sleep -Milliseconds 250
        }
    }
}

function Get-WPHostsStatus {
    $hostsPath = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
    $shieldActive = $false; $shieldCount = 0; $custom = @()
    if (Test-Path -LiteralPath $hostsPath -ErrorAction SilentlyContinue) {
        try {
            $lines = [System.IO.File]::ReadAllLines($hostsPath, [System.Text.Encoding]::UTF8)
            $inBlock = $false
            foreach ($l in $lines) {
                $t = $l.Trim()
                if ($t -eq '# === BEGIN WINPULSE SHIELD ===') { $inBlock = $true; $shieldActive = $true; continue }
                if ($t -eq '# === END WINPULSE SHIELD ===')   { $inBlock = $false; continue }
                if ($inBlock) { if ($t -and -not $t.StartsWith('#')) { $shieldCount++ }; continue }
                if ($t -and -not $t.StartsWith('#')) {
                    $noComment = ($t -split '#')[0].Trim()
                    $toks = $noComment -split '\s+'
                    if ($toks.Count -ge 2) {
                        for ($i = 1; $i -lt $toks.Count; $i++) {
                            if ($toks[$i]) { $custom += [PSCustomObject]@{ IP = $toks[0]; Host = $toks[$i] } }
                        }
                    }
                }
            }
        } catch { }
    }
    return [PSCustomObject]@{
        HostsPath = $hostsPath; ShieldActive = $shieldActive
        ShieldDomains = if ($shieldActive) { $shieldCount } else { (Get-WPHostsShieldDomains).Count }
        CustomEntries = @($custom | Select-Object -First 80)
    }
}

function Set-WPHostsShield {
    param([bool]$Enable, [switch]$DryRun)
    $hostsPath = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
    $domains = Get-WPHostsShieldDomains
    if ($DryRun) {
        [void](Add-WPJournalEntry -Kind 'Network' -Target 'HostsShield' -Action $(if($Enable){'Enable'}else{'Disable'}) -BeforeValue '' -AfterValue "DryRun:$($domains.Count) domains" -Status 'DryRun' -Verified $true)
        return [PSCustomObject]@{ OK = $true; ShieldActive = $Enable; Message = "DryRun: Would $(if($Enable){"block $($domains.Count) telemetry domains in HOSTS"}else{'remove WinPulse HOSTS shield block'})." }
    }
    Ensure-WPAutoBaseline -DryRun:$DryRun
    try {
        $lines = if (Test-Path -LiteralPath $hostsPath) { [System.IO.File]::ReadAllLines($hostsPath, [System.Text.Encoding]::UTF8) } else { @() }
        $hasBegin = ($lines | Where-Object { $_.Trim() -eq '# === BEGIN WINPULSE SHIELD ===' }).Count -gt 0
        $hasEnd   = ($lines | Where-Object { $_.Trim() -eq '# === END WINPULSE SHIELD ===' }).Count -gt 0
        $out = New-Object System.Collections.ArrayList
        $skip = $false
        foreach ($l in $lines) {
            if ($hasBegin -and $hasEnd) {
                if ($l.Trim() -eq '# === BEGIN WINPULSE SHIELD ===') { $skip = $true; continue }
                if ($l.Trim() -eq '# === END WINPULSE SHIELD ===')   { $skip = $false; continue }
            }
            if (-not $skip) { [void]$out.Add($l) }
        }
        # Trim trailing blank lines to prevent blank-line bloat across toggle cycles
        while ($out.Count -gt 0 -and [string]::IsNullOrWhiteSpace($out[$out.Count - 1])) { $out.RemoveAt($out.Count - 1) }
        if ($Enable) {
            if ($out.Count -gt 0) { [void]$out.Add('') }
            [void]$out.Add('# === BEGIN WINPULSE SHIELD ===')
            foreach ($d in $domains) { [void]$out.Add("0.0.0.0 $d") }
            [void]$out.Add('# === END WINPULSE SHIELD ===')
        }
        Write-WPHostsSafe -HostsPath $hostsPath -Lines ([string[]]$out.ToArray([string]))
        & ipconfig.exe /flushdns 2>$null | Out-Null
        [void](Add-WPJournalEntry -Kind 'Network' -Target 'HostsShield' -Action $(if($Enable){'Enable'}else{'Disable'}) -BeforeValue '' -AfterValue "$($domains.Count) domains" -Status 'OK' -Verified $true)
        return [PSCustomObject]@{ OK = $true; ShieldActive = $Enable; Message = "WinPulse HOSTS Shield $(if($Enable){"ENABLED ($($domains.Count) telemetry domains blocked)"}else{'REMOVED'})." }
    } catch { return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message } }
}

function Add-WPHostsEntry {
    param([string]$IP, [string]$HostName, [switch]$DryRun)
    $ipClean = "$IP".Trim()
    $hnClean = "$HostName".Trim().ToLowerInvariant()
    $parsedIp = $null
    if (-not [System.Net.IPAddress]::TryParse($ipClean, [ref]$parsedIp) -or $hnClean -notmatch '^[a-z0-9]([a-z0-9\-]{0,61}[a-z0-9])?(\.[a-z0-9]([a-z0-9\-]{0,61}[a-z0-9])?)*$') {
        return [PSCustomObject]@{ OK = $false; Message = 'Invalid IP address or RFC-1123 hostname.' }
    }
    if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would add HOSTS entry '$ipClean $hnClean'" } }
    Ensure-WPAutoBaseline -DryRun:$DryRun
    try {
        $hostsPath = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
        $lines = if (Test-Path -LiteralPath $hostsPath) { [System.IO.File]::ReadAllLines($hostsPath, [System.Text.Encoding]::UTF8) } else { @() }
        foreach ($l in $lines) {
            if ($l.Trim() -match "^$([regex]::Escape($ipClean))\s+$([regex]::Escape($hnClean))(\s|$|#)") {
                return [PSCustomObject]@{ OK = $true; Message = "Entry '$ipClean $hnClean' already exists in HOSTS." }
            }
        }
        $list = New-Object System.Collections.ArrayList
        foreach ($l in $lines) { [void]$list.Add($l) }
        [void]$list.Add("$ipClean $hnClean")
        Write-WPHostsSafe -HostsPath $hostsPath -Lines ([string[]]$list.ToArray([string]))
        & ipconfig.exe /flushdns 2>$null | Out-Null
        [void](Add-WPJournalEntry -Kind 'Network' -Target 'HostsEntry' -Action 'Add' -BeforeValue '' -AfterValue "$ipClean $hnClean" -Status 'OK' -Verified $true)
        return [PSCustomObject]@{ OK = $true; Message = "Added HOSTS entry: $ipClean $hnClean" }
    } catch { return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message } }
}

function Remove-WPHostsEntry {
    param([string]$HostName, [switch]$DryRun)
    $hnClean = "$HostName".Trim().ToLowerInvariant()
    if (-not $hnClean -or $hnClean -notmatch '^[a-z0-9\.\-]+$') { return [PSCustomObject]@{ OK = $false; Message = 'Invalid hostname.' } }
    if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would remove HOSTS entry for '$hnClean'" } }
    try {
        $hostsPath = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
        $lines = [System.IO.File]::ReadAllLines($hostsPath, [System.Text.Encoding]::UTF8)
        $out = @($lines | Where-Object { $_ -notmatch "^\s*\S+\s+$([regex]::Escape($hnClean))(\s|$|#)" })
        Write-WPHostsSafe -HostsPath $hostsPath -Lines $out
        & ipconfig.exe /flushdns 2>$null | Out-Null
        [void](Add-WPJournalEntry -Kind 'Network' -Target 'HostsEntry' -Action 'Remove' -BeforeValue $hnClean -AfterValue 'Removed' -Status 'OK' -Verified $true)
        return [PSCustomObject]@{ OK = $true; Message = "Removed HOSTS entry for '$hnClean'." }
    } catch { return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message } }
}

# ==============================================================================
# 2. PCIe MSI INTERRUPT MODE MANAGER (HARDENED WITH BOOT-STORAGE GUARDRAILS)
# ==============================================================================
function Get-WPMsiDevices {
    $devices = @()
    $targetClasses = @('Display','Net','Media','USB','SCSIAdapter','HDC')
    $pciRoot = 'HKLM:\SYSTEM\CurrentControlSet\Enum\PCI'
    if (-not (Test-Path -LiteralPath $pciRoot -ErrorAction SilentlyContinue)) { return [PSCustomObject]@{ Devices = @() } }
    try {
        foreach ($ven in @(Get-ChildItem -LiteralPath $pciRoot -ErrorAction SilentlyContinue)) {
            foreach ($inst in @(Get-ChildItem -LiteralPath $ven.PSPath -ErrorAction SilentlyContinue)) {
                $props = Get-ItemProperty -LiteralPath $inst.PSPath -ErrorAction SilentlyContinue
                if (-not $props -or -not $props.PSObject.Properties['Class']) { continue }
                $cls = "$($props.Class)"
                if ($targetClasses -notcontains $cls) { continue }
                $msiKey = Join-Path $inst.PSPath 'Device Parameters\Interrupt Management\MessageSignaledInterruptProperties'
                if (-not (Test-Path -LiteralPath $msiKey -ErrorAction SilentlyContinue)) { continue }
                $msiVal = Get-WPRegValue $msiKey 'MSISupported' 0
                $svc = if ($props.PSObject.Properties['Service']) { "$($props.Service)" } else { '' }
                $name = if ($props.PSObject.Properties['FriendlyName'] -and $props.FriendlyName) { "$($props.FriendlyName)" }
                        elseif ($props.PSObject.Properties['DeviceDesc'] -and $props.DeviceDesc) { ("$($props.DeviceDesc)" -split ';')[-1] }
                        else { $ven.PSChildName }
                $isBootRisk = ($cls -in @('SCSIAdapter','HDC') -or $svc -match '(?i)stornvme|iaStor|USBXHCI')
                $devices += [PSCustomObject]@{
                    Name = $name.Trim(); Class = $cls; Service = $svc; MSISupported = ($msiVal -eq 1)
                    HighRisk = $isBootRisk; InstancePath = "$($ven.PSChildName)\$($inst.PSChildName)"
                }
            }
        }
    } catch { }
    return [PSCustomObject]@{ Devices = @($devices | Sort-Object Class, Name | Select-Object -First 40) }
}

function Set-WPMsiMode {
    param([string]$InstancePath, [bool]$Enable, [switch]$DryRun)
    # Strict PCI instance path validation (blocks '..' traversal!)
    if ($InstancePath -notmatch '^VEN_[0-9A-Fa-f]{4}&DEV_[0-9A-Fa-f]{4}[^\\]*\\[^\\]+$' -or $InstancePath.Contains('..')) {
        return [PSCustomObject]@{ OK = $false; Message = 'Invalid PCI instance path.' }
    }
    $devKey = "HKLM:\SYSTEM\CurrentControlSet\Enum\PCI\$InstancePath"
    $msiKey = "$devKey\Device Parameters\Interrupt Management\MessageSignaledInterruptProperties"
    if (-not (Test-Path -LiteralPath $msiKey -ErrorAction SilentlyContinue)) {
        return [PSCustomObject]@{ OK = $false; Message = 'PCI device MSI key not found.' }
    }
    # Prevent disabling MSI on NVMe/xHCI boot-critical controllers (prevents INACCESSIBLE_BOOT_DEVICE BSOD!)
    $svc = Get-WPRegValue $devKey 'Service' ''
    if (-not $Enable -and "$svc" -match '(?i)^(stornvme|USBXHCI|iaStorVD)$') {
        return [PSCustomObject]@{ OK = $false; Blocked = $true; Message = "Safety Guard: Disabling MSI on '$svc' breaks modern NVMe/xHCI devices (BSOD risk)." }
    }
    Ensure-WPAutoBaseline -DryRun:$DryRun
    $before = Get-WPRegValue $msiKey 'MSISupported' 0
    $val = if ($Enable) { 1 } else { 0 }
    $undo = [PSCustomObject]@{ Kind='Registry'; Items=@([PSCustomObject]@{ Path=$msiKey; Name='MSISupported'; Existed=$true; Type='DWord'; Value=$before }) }
    if ($DryRun) {
        [void](Add-WPJournalEntry -Kind 'Hardware' -Target $InstancePath -Action "MSISupported=$val" -BeforeValue "MSISupported=$before" -AfterValue "DryRun:$val" -Status 'DryRun' -UndoPayload $undo -Verified $true)
        return [PSCustomObject]@{ OK = $true; Verified = $true; Message = "DryRun: Would set MSISupported=$val on $InstancePath (Reboot Required)" }
    }
    try {
        Set-WPRegProp -Path $msiKey -Name 'MSISupported' -Value $val -Type 'DWord'
        $chk = Get-WPRegValue $msiKey 'MSISupported' -1
        $ok = ($chk -eq $val)
        [void](Add-WPJournalEntry -Kind 'Hardware' -Target $InstancePath -Action "MSISupported=$val" -BeforeValue "MSISupported=$before" -AfterValue "MSISupported=$chk" -Status $(if($ok){'OK'}else{'Error'}) -UndoPayload $undo -Verified $ok)
        return [PSCustomObject]@{ OK = $ok; Verified = $ok; Message = "PCI MSI Mode set to $(if($Enable){'ON'}else{'OFF'}) (reboot required)." }
    } catch { return [PSCustomObject]@{ OK = $false; Verified = $false; Message = $_.Exception.Message } }
}

# ==============================================================================
# 3. LIVE CUSTOM PING
# ==============================================================================
function Invoke-WPLivePing {
    param([string]$Target = '1.1.1.1', [int]$Count = 4, [switch]$DryRun)
    $t = "$Target".Trim()
    $ipObj = $null
    $isIp = [System.Net.IPAddress]::TryParse($t, [ref]$ipObj)
    $isHost = ($t -match '^[A-Za-z0-9]([A-Za-z0-9\-]{0,61}[A-Za-z0-9])?(\.[A-Za-z0-9]([A-Za-z0-9\-]{0,61}[A-Za-z0-9])?)*$')
    if (-not $t -or (-not $isIp -and -not $isHost)) {
        return [PSCustomObject]@{ OK = $false; Message = 'Invalid hostname or IP address.' }
    }
    $cnt = [math]::Min(6, [math]::Max(1, $Count))
    if ($DryRun) {
        return [PSCustomObject]@{ OK=$true; Target=$t; Sent=$cnt; Received=$cnt; LossPct=0; MinMs=12; AvgMs=15; MaxMs=19; Replies=@(12,14,15,19); Message="DryRun Ping $t : Min=12ms Avg=15ms Max=19ms (0% loss)" }
    }
    $times = @()
    $ping = New-Object System.Net.NetworkInformation.Ping
    try {
        for ($i = 0; $i -lt $cnt; $i++) {
            try {
                $rep = $ping.Send($t, 1200)
                if ($rep.Status -eq [System.Net.NetworkInformation.IPStatus]::Success) { $times += [int]$rep.RoundtripTime }
            } catch { }
        }
    } finally { $ping.Dispose() }
    $rec = $times.Count
    $loss = [int][math]::Round((($cnt - $rec) / [double]$cnt) * 100)
    $min = if ($rec -gt 0) { ($times | Measure-Object -Minimum).Minimum } else { 0 }
    $max = if ($rec -gt 0) { ($times | Measure-Object -Maximum).Maximum } else { 0 }
    $avg = if ($rec -gt 0) { [int][math]::Round(($times | Measure-Object -Average).Average) } else { 0 }
    return [PSCustomObject]@{
        OK = ($rec -gt 0); Target = $t; Sent = $cnt; Received = $rec; LossPct = $loss; MinMs = $min; AvgMs = $avg; MaxMs = $max; Replies = $times
        Message = if ($rec -gt 0) { "Ping $t : Min=${min}ms Avg=${avg}ms Max=${max}ms (${loss}% loss)" } else { "Ping $t : 100% packet loss / unreachable." }
    }
}

# ==============================================================================
# 4. REGISTRY POLICY RESCUE (HKCU + HKLM + IFEO DEBUGGER HIJACKS!)
# ==============================================================================
function Invoke-WPRegistryRescue {
    param([switch]$DryRun)
    Ensure-WPAutoBaseline -DryRun:$DryRun
    $fixes = @(
        @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\System';   Name='DisableTaskMgr' },
        @{ Path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System';   Name='DisableTaskMgr' },
        @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\System';   Name='DisableRegistryTools' },
        @{ Path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System';   Name='DisableRegistryTools' },
        @{ Path='HKCU:\Software\Policies\Microsoft\Windows\System';                  Name='DisableCMD' },
        @{ Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\System';                  Name='DisableCMD' },
        @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Name='NoControlPanel' },
        @{ Path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Name='NoControlPanel' },
        @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Name='NoFolderOptions' },
        @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer'; Name='NoRun' },
        @{ Path='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\taskmgr.exe'; Name='Debugger' },
        @{ Path='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\regedit.exe'; Name='Debugger' },
        @{ Path='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\cmd.exe';     Name='Debugger' }
    )
    if ($DryRun) {
        [void](Add-WPJournalEntry -Kind 'Repair' -Target 'RegistryRescue' -Action 'UnblockPolicies' -BeforeValue '' -AfterValue "DryRun:$($fixes.Count) checks" -Status 'DryRun' -Verified $true)
        return [PSCustomObject]@{ OK = $true; Fixed = $fixes.Count; Message = 'DryRun: Would scan & clear HKCU/HKLM/IFEO locks on TaskMgr, Regedit, CMD, Control Panel & Run.' }
    }
    $cnt = 0
    foreach ($f in $fixes) {
        if ($null -ne (Get-WPRegValue $f.Path $f.Name $null)) {
            Remove-WPRegProp -Path $f.Path -Name $f.Name
            if ($null -eq (Get-WPRegValue $f.Path $f.Name $null)) { $cnt++ }
        }
    }
    [void](Add-WPJournalEntry -Kind 'Repair' -Target 'RegistryRescue' -Action 'UnblockPolicies' -BeforeValue '' -AfterValue "Cleared $cnt lock(s)" -Status 'OK' -Verified $true)
    return [PSCustomObject]@{ OK = $true; Fixed = $cnt; Message = "Registry Rescue verified: cleared $cnt HKCU/HKLM/IFEO lock(s)." }
}

# ==============================================================================
# 5. 3RD-PARTY DRIVERS BACKUP (FREE SPACE GUARD + ERROR CAPTURE)
# ==============================================================================
function Export-WPDriversBackup {
    param([switch]$DryRun)
    $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
    $dest = Join-Path $script:WPVaultRoot "DriversBackup_$stamp"
    if ($DryRun) {
        return [PSCustomObject]@{ OK = $true; Path = $dest; Message = "DryRun: Would verify >=5 GB free space & export all 3rd-party Windows drivers via pnputil to $dest" }
    }
    try {
        $di = New-Object System.IO.DriveInfo([System.IO.Path]::GetPathRoot($dest))
        if ($di.AvailableFreeSpace -lt 5GB) {
            return [PSCustomObject]@{ OK = $false; Message = "Insufficient free space on $($di.Name) (at least 5 GB required for driver backup)." }
        }
        New-Item -ItemType Directory -Path $dest -Force | Out-Null
        $out = (& pnputil.exe /export-driver * "$dest" 2>&1 | Out-String).Trim()
        $rc = $LASTEXITCODE
        $infCnt = @(Get-ChildItem -LiteralPath $dest -Filter '*.inf' -Recurse -ErrorAction SilentlyContinue).Count
        if ($rc -ne 0 -and $infCnt -eq 0) {
            Remove-Item -LiteralPath $dest -Recurse -Force -ErrorAction SilentlyContinue
            return [PSCustomObject]@{ OK = $false; Path = $dest; DriverCount = 0; Message = "pnputil failed ($rc): $out" }
        }
        [void](Add-WPJournalEntry -Kind 'Backup' -Target 'Drivers' -Action 'ExportAll' -BeforeValue '' -AfterValue "$infCnt drivers -> $dest" -Status 'OK' -Verified $true)
        return [PSCustomObject]@{ OK = $true; Path = $dest; DriverCount = $infCnt; Message = "Backed up $infCnt 3rd-party driver package(s) to $dest." }
    } catch { return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message } }
}

# ==============================================================================
# 6. STANDALONE .PS1 SCRIPT EXPORTER (ADMIN REQUIRED + ESCAPED + UINT32 SAFE)
# ==============================================================================
function Export-WPStandaloneScript {
    $twk = Get-WPTweaksState
    $defs = Get-WPTweakDefinitions
    $defMap = @{}
    foreach ($d in $defs) { $defMap[$d.Id] = $d }
    $enabled = @($twk.Tweaks | Where-Object { $_.Enabled })

    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('#Requires -Version 5.1')
    [void]$sb.AppendLine('#Requires -RunAsAdministrator')
    [void]$sb.AppendLine("# WinPulse Studio v7.0 Sovereign Edition — Standalone Transparent Script")
    [void]$sb.AppendLine("# Source PC: $env:COMPUTERNAME | Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')")
    [void]$sb.AppendLine("# Enabled Tweaks: $($enabled.Count) | Windows Update Mode: $($twk.WindowsUpdateMode)")
    [void]$sb.AppendLine('Set-StrictMode -Version Latest')
    [void]$sb.AppendLine('$ErrorActionPreference = "Continue"')
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('function Set-RegVal($Path, $Name, $Val, $Type) {')
    [void]$sb.AppendLine('    if (-not (Test-Path -LiteralPath $Path)) { New-Item -Path $Path -Force | Out-Null }')
    [void]$sb.AppendLine('    if ($Type -eq "DWord" -and [uint64]$Val -gt [int]::MaxValue) { $Val = [BitConverter]::ToInt32([BitConverter]::GetBytes([uint32]([uint64]$Val -band 0xFFFFFFFF)), 0) }')
    [void]$sb.AppendLine('    New-ItemProperty -LiteralPath $Path -Name $Name -Value $Val -PropertyType $Type -Force | Out-Null')
    [void]$sb.AppendLine('}')
    [void]$sb.AppendLine('')

    foreach ($t in $enabled) {
        if (-not $defMap.ContainsKey($t.Id)) { continue }
        $d = $defMap[$t.Id]
        [void]$sb.AppendLine("# [$($t.Category)] $($t.TitleEn) ($($t.Id))")
        foreach ($op in $d.Apply) {
            if ($op.ContainsKey('RemoveKey') -and $op.RemoveKey) {
                $rk = "$($op.RemoveKey)" -replace "'", "''"
                [void]$sb.AppendLine("if (Test-Path -LiteralPath '$rk') { Remove-Item -LiteralPath '$rk' -Recurse -Force -ErrorAction SilentlyContinue }")
            } elseif ($op.ContainsKey('Remove') -and $op.Remove) {
                $p = "$($op.Path)" -replace "'", "''"; $n = "$($op.Name)" -replace "'", "''"
                [void]$sb.AppendLine("Remove-ItemProperty -LiteralPath '$p' -Name '$n' -ErrorAction SilentlyContinue")
            } elseif ($op.ContainsKey('Name') -and $op.Name -eq '(default)') {
                $p = "$($op.Path)" -replace "'", "''"; $v = "$($op.Val)" -replace "'", "''"
                [void]$sb.AppendLine("if (-not (Test-Path -LiteralPath '$p')) { New-Item -Path '$p' -Force | Out-Null }; Set-Item -LiteralPath '$p' -Value '$v'")
            } elseif ($op.ContainsKey('Path') -and $op.ContainsKey('Name')) {
                $p = "$($op.Path)" -replace "'", "''"; $n = "$($op.Name)" -replace "'", "''"
                $v = if ($op.Type -in @('String','ExpandString')) { "'$("$($op.Val)" -replace "'", "''")'" } else { "$($op.Val)" }
                [void]$sb.AppendLine("Set-RegVal '$p' '$n' $v '$($op.Type)'")
            }
        }
        [void]$sb.AppendLine('')
    }
    [void]$sb.AppendLine('Write-Host "WinPulse v7.0 standalone script completed!" -ForegroundColor Green')
    return [PSCustomObject]@{ OK = $true; TweakCount = $enabled.Count; Script = $sb.ToString() }
}

# ==============================================================================
# 7. ISLC STANDBY MEMORY PURGER (ACCURATE STANDBY MB DELTA + PRIVILEGE REVERT!)
# ==============================================================================
function Get-WPStandbyCacheMB {
    $total = 0.0
    foreach ($cnt in @('Standby Cache Normal Priority Bytes','Standby Cache Core Bytes','Standby Cache Reserve Bytes')) {
        try {
            $pc = New-Object System.Diagnostics.PerformanceCounter('Memory', $cnt, $true)
            try { $total += [double]$pc.NextValue() } finally { $pc.Dispose() }
        } catch { }
    }
    return [math]::Round($total / 1MB, 0)
}

function Invoke-WPStandbyPurge {
    param([switch]$DryRun)
    if ($DryRun) {
        return [PSCustomObject]@{ OK = $true; FreedMB = 640; StandbyBeforeMB = 1280; StandbyAfterMB = 640; Message = 'DryRun: Would purge Windows Standby Memory List via NtSetSystemInformation(MemoryPurgeStandbyList) — zero active-app page faults.' }
    }
    try {
        $beforeStandby = Get-WPStandbyCacheMB
        if (-not ('WinPulseNative.WPStandbyPurge2' -as [type])) {
            $cs = @'
using System;
using System.Runtime.InteropServices;
namespace WinPulseNative {
    public static class WPStandbyPurge2 {
        [DllImport("advapi32.dll", SetLastError=true)] private static extern bool OpenProcessToken(IntPtr hProc, uint access, out IntPtr hTok);
        [DllImport("advapi32.dll", SetLastError=true, CharSet=CharSet.Auto)] private static extern bool LookupPrivilegeValue(string sys, string name, out long luid);
        [DllImport("advapi32.dll", SetLastError=true)] private static extern bool AdjustTokenPrivileges(IntPtr hTok, bool disAll, ref TokPriv1Luid newSt, int len, IntPtr prev, IntPtr retLen);
        [DllImport("kernel32.dll")] private static extern IntPtr GetCurrentProcess();
        [DllImport("kernel32.dll")] private static extern bool CloseHandle(IntPtr h);
        [DllImport("ntdll.dll")] private static extern int NtSetSystemInformation(int infoClass, ref int info, int infoLen);
        [StructLayout(LayoutKind.Sequential, Pack=1)] private struct TokPriv1Luid { public int Count; public long Luid; public int Attr; }
        public static int PurgeStandby(out int privErr) {
            privErr = 0;
            IntPtr hTok = IntPtr.Zero;
            long luid = 0;
            bool enabled = false;
            try {
                if (OpenProcessToken(GetCurrentProcess(), 0x28, out hTok) && LookupPrivilegeValue(null, "SeProfileSingleProcessPrivilege", out luid)) {
                    var tp = new TokPriv1Luid { Count = 1, Luid = luid, Attr = 2 };
                    AdjustTokenPrivileges(hTok, false, ref tp, 0, IntPtr.Zero, IntPtr.Zero);
                    privErr = Marshal.GetLastWin32Error();
                    enabled = (privErr == 0);
                }
                int cmd = 4; // MemoryPurgeStandbyList
                return NtSetSystemInformation(80, ref cmd, sizeof(int));
            } finally {
                if (enabled && hTok != IntPtr.Zero) {
                    var tpOff = new TokPriv1Luid { Count = 1, Luid = luid, Attr = 0 };
                    AdjustTokenPrivileges(hTok, false, ref tpOff, 0, IntPtr.Zero, IntPtr.Zero);
                }
                if (hTok != IntPtr.Zero) CloseHandle(hTok);
            }
        }
    }
}
'@
            Add-Type -TypeDefinition $cs -ErrorAction Stop | Out-Null
        }
        $privErr = 0
        $ntStatus = [WinPulseNative.WPStandbyPurge2]::PurgeStandby([ref]$privErr)
        Start-Sleep -Milliseconds 250
        $afterStandby = Get-WPStandbyCacheMB
        $gain = [math]::Max(0, ($beforeStandby - $afterStandby))
        if ($ntStatus -eq 0) {
            [void](Add-WPJournalEntry -Kind 'RAM' -Target 'StandbyList' -Action 'ISLC_Purge' -BeforeValue "Standby=${beforeStandby}MB" -AfterValue "Standby=${afterStandby}MB (+${gain}MB)" -Status 'OK' -Verified $true)
            return [PSCustomObject]@{ OK = $true; FreedMB = $gain; StandbyBeforeMB = $beforeStandby; StandbyAfterMB = $afterStandby; Message = "ISLC Standby List purged! Freed +${gain} MB from Standby Cache (${beforeStandby}MB -> ${afterStandby}MB)." }
        }
        $hex = ('0x{0:X8}' -f ([uint32]([int64]$ntStatus -band 0xFFFFFFFF)))
        return [PSCustomObject]@{ OK = $false; Message = "NtSetSystemInformation returned $hex (PrivErr=$privErr — requires Administrator)." }
    } catch { return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message } }
}

# ==============================================================================
# 8. DISK SPACE HUNTER + HARDENED RECYCLE BIN (NO PREFIX/SYMLINK BYPASS!)
# ==============================================================================
function Get-WPDiskSpaceHunter {
    param([int]$MinSizeMB = 50, [int]$MaxResults = 25)
    $roots = @(
        @{ Label='Downloads'; Path=(Join-Path $env:USERPROFILE 'Downloads') },
        @{ Label='Desktop';   Path=[Environment]::GetFolderPath('Desktop') },
        @{ Label='Videos';    Path=[Environment]::GetFolderPath('MyVideos') },
        @{ Label='Documents'; Path=[Environment]::GetFolderPath('MyDocuments') },
        @{ Label='Temp';      Path=$env:TEMP }
    )
    $minBytes = [int64]$MinSizeMB * 1MB
    $folderStats = @()
    $largeFiles = New-Object System.Collections.ArrayList
    $skipMask = 0x441400 # Skip ReparsePoint / Offline / OneDrive cloud-only placeholders

    foreach ($r in $roots) {
        if (-not $r.Path -or -not (Test-Path -LiteralPath $r.Path -ErrorAction SilentlyContinue)) { continue }
        $bytes = [int64]0; $fCount = 0; $trunc = $false
        try {
            $stack = New-Object System.Collections.Generic.Stack[string]
            $stack.Push($r.Path)
            while ($stack.Count -gt 0 -and $fCount -lt 8000) {
                $cur = $stack.Pop()
                try {
                    foreach ($f in [System.IO.Directory]::EnumerateFiles($cur)) {
                        try {
                            $fi = New-Object System.IO.FileInfo($f)
                            if (([int]$fi.Attributes -band $skipMask) -ne 0) { continue }
                            $bytes += $fi.Length; $fCount++
                            if ($fi.Length -ge $minBytes) {
                                [void]$largeFiles.Add([PSCustomObject]@{
                                    Name = $fi.Name; Path = $fi.FullName; SizeMB = [math]::Round($fi.Length / 1MB, 1)
                                    Modified = $fi.LastWriteTime.ToString('yyyy-MM-dd'); Folder = $r.Label
                                })
                            }
                        } catch { }
                        if ($fCount -ge 8000) { $trunc = $true; break }
                    }
                    foreach ($sub in [System.IO.Directory]::EnumerateDirectories($cur)) {
                        try {
                            $di = New-Object System.IO.DirectoryInfo($sub)
                            if (([int]$di.Attributes -band $skipMask) -eq 0) { $stack.Push($sub) }
                        } catch { }
                    }
                } catch { }
            }
        } catch { }
        $folderStats += [PSCustomObject]@{ Label = $r.Label; Path = $r.Path; SizeMB = [math]::Round($bytes / 1MB, 1); Files = $fCount; Truncated = $trunc }
    }
    return [PSCustomObject]@{
        MinSizeMB  = $MinSizeMB
        Folders    = @($folderStats | Sort-Object -Property SizeMB -Descending)
        LargeFiles = @($largeFiles.ToArray() | Sort-Object -Property SizeMB -Descending | Select-Object -First $MaxResults)
    }
}

function Remove-WPLargeFileSafe {
    param([Parameter(Mandatory = $true)][string]$FilePath, [switch]$DryRun)
    if (-not (Test-Path -LiteralPath $FilePath -PathType Leaf -ErrorAction SilentlyContinue)) {
        return [PSCustomObject]@{ OK = $false; Message = 'File not found.' }
    }
    $full = [System.IO.Path]::GetFullPath($FilePath)
    # 1. Explicit safe directory allowlist WITH trailing '\' (eliminates sibling prefix bypass & .ssh/NTUSER/Vault!)
    $allowedRoots = @(
        (Join-Path $env:USERPROFILE 'Downloads'),
        [Environment]::GetFolderPath('Desktop'),
        [Environment]::GetFolderPath('MyVideos'),
        [Environment]::GetFolderPath('MyDocuments'),
        [Environment]::GetFolderPath('MyPictures'),
        $env:TEMP
    ) | Where-Object { $_ } | ForEach-Object { ([System.IO.Path]::GetFullPath($_).TrimEnd('\') + '\') }

    $insideAllowed = $false
    foreach ($ar in $allowedRoots) {
        if ($full.StartsWith($ar, [System.StringComparison]::OrdinalIgnoreCase)) { $insideAllowed = $true; break }
    }
    if (-not $insideAllowed) {
        return [PSCustomObject]@{ OK = $false; Blocked = $true; Message = 'Safety Guard: Only files inside Downloads, Desktop, Videos, Documents, Pictures, or Temp can be recycled.' }
    }
    # 2. Protect WinPulse Vault & reject NTFS Symlinks/Junctions
    $vaultPrefix = if ($script:WPVaultRoot) { ([System.IO.Path]::GetFullPath($script:WPVaultRoot).TrimEnd('\') + '\') } else { '' }
    if ($vaultPrefix -and $full.StartsWith($vaultPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
        return [PSCustomObject]@{ OK = $false; Blocked = $true; Message = 'Safety Guard: Cannot delete files inside WinPulse Safety Vault.' }
    }
    if (Test-WPHasReparseAncestor -FullPath $full) {
        return [PSCustomObject]@{ OK = $false; Blocked = $true; Message = 'Safety Guard: Symlink/Junction reparse paths are blocked.' }
    }
    if ($DryRun) {
        return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would safely move '$full' to Recycle Bin (silent, 100% recoverable)." }
    }
    try {
        $ok = Invoke-WPSilentRecycleFile -FullPath $full
        if (-not $ok) { return [PSCustomObject]@{ OK = $false; Message = "Could not move '$(Split-Path -Leaf $full)' to Recycle Bin (file may be in use)." } }
        [void](Add-WPJournalEntry -Kind 'Cleanup' -Target (Split-Path -Leaf $full) -Action 'RecycleBin' -BeforeValue $full -AfterValue 'Recycled' -Status 'OK' -Verified $true)
        return [PSCustomObject]@{ OK = $true; Message = "Moved '$(Split-Path -Leaf $full)' safely to Recycle Bin." }
    } catch { return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message } }
}

# ==============================================================================
# 9. GPU SHADER CACHE CLEANER (INCL. MODERN NVIDIA/AMD/DIRECTX PATHS)
# ==============================================================================
function Get-WPShaderCacheTargets {
    $localLow = Join-Path $env:USERPROFILE 'AppData\LocalLow'
    return @(
        @{ Id='dx_cache';      Vendor='DirectX'; Label='Windows DirectX Shader Cache';   Path=(Join-Path $env:LOCALAPPDATA 'D3DSCache') },
        @{ Id='nv_dxcache';    Vendor='NVIDIA';  Label='NVIDIA DXCache';                 Path=(Join-Path $env:LOCALAPPDATA 'NVIDIA\DXCache') },
        @{ Id='nv_glcache';    Vendor='NVIDIA';  Label='NVIDIA GLCache';                 Path=(Join-Path $env:LOCALAPPDATA 'NVIDIA\GLCache') },
        @{ Id='nv_perdrv';     Vendor='NVIDIA';  Label='NVIDIA PerDriverVersion DXCache';Path=(Join-Path $localLow 'NVIDIA\PerDriverVersion\DXCache') },
        @{ Id='amd_dxcache';   Vendor='AMD';     Label='AMD Radeon DxCache';             Path=(Join-Path $env:LOCALAPPDATA 'AMD\DxCache') },
        @{ Id='amd_dxccache';  Vendor='AMD';     Label='AMD Radeon DxcCache';            Path=(Join-Path $env:LOCALAPPDATA 'AMD\DxcCache') },
        @{ Id='amd_vkcache';   Vendor='AMD';     Label='AMD Radeon Vulkan Cache';        Path=(Join-Path $env:LOCALAPPDATA 'AMD\VkCache') },
        @{ Id='amd_glcache';   Vendor='AMD';     Label='AMD Radeon GLCache';             Path=(Join-Path $env:LOCALAPPDATA 'AMD\GLCache') },
        @{ Id='intel_cache';   Vendor='Intel';   Label='Intel Shader Cache';             Path=(Join-Path $localLow 'Intel\ShaderCache') }
    )
}

function Get-WPShaderCacheAudit {
    $items = @(); $totalMB = 0
    foreach ($t in (Get-WPShaderCacheTargets)) {
        $sz = Get-WPFolderBytes -Path $t.Path -MaxFiles 10000
        $totalMB += $sz.SizeMB
        $items += [PSCustomObject]@{ Id=$t.Id; Vendor=$t.Vendor; Label=$t.Label; Path=$t.Path; Exists=$sz.Exists; SizeMB=$sz.SizeMB; Files=$sz.Files }
    }
    return [PSCustomObject]@{ TotalMB = [math]::Round($totalMB, 1); Items = $items }
}

function Invoke-WPShaderCacheClean {
    param([switch]$DryRun)
    if (-not $DryRun -and (Get-Command Test-WPDFIRForensicLock -ErrorAction SilentlyContinue) -and (Test-WPDFIRForensicLock)) {
        return [PSCustomObject]@{ OK = $false; FreedMB = 0; Message = 'Blocked by DFIR Forensic Lock: release Forensic Lock before purging caches.' }
    }
    $aud = Get-WPShaderCacheAudit
    if ($DryRun) { return [PSCustomObject]@{ OK = $true; FreedMB = $aud.TotalMB; Message = "DryRun: Would purge $($aud.TotalMB) MB of stale DirectX/NVIDIA/AMD/Intel GPU shader caches." } }
    $freedBytes = [int64]0
    foreach ($it in $aud.Items) {
        if (-not $it.Exists) { continue }
        $freedBytes += (Remove-WPFolderContentsSafe -RootPath $it.Path)
    }
    $freed = [math]::Round($freedBytes / 1MB, 1)
    [void](Add-WPJournalEntry -Kind 'GPU' -Target 'ShaderCache' -Action 'PurgeAll' -BeforeValue "$($aud.TotalMB)MB" -AfterValue "Freed ${freed}MB" -Status 'OK' -Verified $true)
    return [PSCustomObject]@{ OK = $true; FreedMB = $freed; Message = "Purged ${freed} MB of stale GPU shader caches." }
}

# ==============================================================================
# 10. TUNERO HARDWARE CHECKS (DDR3/4/5 AWARE + 59.94Hz SAFE)
# ==============================================================================
function Get-WPTuneroHardwareChecks {
    $checks = @()
    try {
        foreach ($g in @(Get-WPCim 'Win32_VideoController')) {
            if ($g.CurrentRefreshRate -and $g.CurrentRefreshRate -gt 0) {
                $hz = [int]$g.CurrentRefreshRate
                $maxHz = if ($g.MaxRefreshRate) { [int]$g.MaxRefreshRate } else { $hz }
                # Require >= 15Hz gap so 59.94Hz vs 60Hz panels NEVER false-warn!
                $subOpt = (($maxHz - $hz) -ge 15 -and $hz -le 65)
                $checks += [PSCustomObject]@{
                    Id='monitor_hz'; Status=$(if($subOpt){'WARN'}else{'PASS'})
                    TitleAr="معدل تحديث الشاشة ($($g.Name))"; TitleEn="Display Refresh Rate ($($g.Name))"
                    Detail="Current: ${hz} Hz | Max Reported: ${maxHz} Hz$(if($subOpt){' — Raise Refresh Rate in Display Settings!'})"
                }
            }
        }
    } catch { }
    try {
        foreach ($m in @(Get-WPCim 'Win32_PhysicalMemory')) {
            if ($m.Speed -and $m.Speed -gt 0) {
                $spd = [int]$m.Speed
                $cfg = if ($m.PSObject.Properties['ConfiguredClockSpeed'] -and $m.ConfiguredClockSpeed) { [int]$m.ConfiguredClockSpeed } else { $spd }
                $smType = if ($m.PSObject.Properties['SMBIOSMemoryType'] -and $m.SMBIOSMemoryType) { [int]$m.SMBIOSMemoryType } else { 0 }
                $ddr = switch ($smType) { 24 {'DDR3'} 26 {'DDR4'} 30 {'LPDDR4'} 34 {'DDR5'} 35 {'LPDDR5'} default {'RAM'} }
                $lowXmp = ($cfg -lt $spd) -or ($ddr -eq 'DDR4' -and $cfg -eq 2133 -and $spd -gt 2133) -or ($ddr -eq 'DDR5' -and $cfg -le 4800 -and $spd -gt 4800)
                $checks += [PSCustomObject]@{
                    Id="ram_xmp_$($m.DeviceLocator)"; Status=$(if($lowXmp){'WARN'}else{'PASS'})
                    TitleAr="سرعة الرام / XMP ($($m.DeviceLocator) · $ddr)"; TitleEn="RAM Speed / XMP ($($m.DeviceLocator) · $ddr)"
                    Detail="Configured: ${cfg} MHz | Rated: ${spd} MHz$(if($lowXmp){' — Check BIOS XMP/EXPO!'})"
                }
            }
        }
    } catch { }
    return [PSCustomObject]@{ Checks = $checks }
}

# ==============================================================================
# 11. DEFENDER EXCLUSIONS (BLOCKS DRIVE ROOTS, OS DIRS & WILDCARDS)
# ==============================================================================
function Get-WPDefenderExclusions {
    $paths = @(); $procs = @(); $err = ''
    try {
        $mp = Get-MpPreference -ErrorAction Stop
        if ($mp.ExclusionPath)    { $paths = @($mp.ExclusionPath) }
        if ($mp.ExclusionProcess) { $procs = @($mp.ExclusionProcess) }
    } catch { $err = $_.Exception.Message }
    return [PSCustomObject]@{ Paths = $paths; Processes = $procs; AccessDenied = ($err -ne ''); Error = $err }
}

function Set-WPDefenderExclusion {
    param([ValidateSet('Add','Remove')][string]$Action, [string]$Path, [switch]$DryRun)
    $clean = "$Path".Trim().Trim('"')
    if (-not $clean -or $clean -match '[\*\?]' -or $clean -notmatch '^[A-Za-z]:\\.+') {
        return [PSCustomObject]@{ OK = $false; Blocked = $true; Message = 'Security Guard: Wildcards and drive roots (e.g. C:\) are forbidden. Provide a specific folder like C:\Games.' }
    }
    $full = [System.IO.Path]::GetFullPath($clean).TrimEnd('\')
    $forbidden = @(
        $env:SystemRoot, (Join-Path $env:SystemRoot 'System32'), $env:ProgramFiles, ${env:ProgramFiles(x86)},
        $env:ProgramData, $env:USERPROFILE, $env:TEMP, $env:APPDATA, $env:LOCALAPPDATA
    ) | Where-Object { $_ } | ForEach-Object { [System.IO.Path]::GetFullPath($_).TrimEnd('\') }
    if ($Action -eq 'Add' -and ($forbidden -contains $full)) {
        return [PSCustomObject]@{ OK = $false; Blocked = $true; Message = "Security Guard: Excluding sensitive system/profile folder '$full' is blocked!" }
    }
    if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would $Action Windows Defender exclusion path '$full'" } }
    if ($Action -eq 'Add' -and -not (Test-Path -LiteralPath $full -PathType Container -ErrorAction SilentlyContinue)) {
        return [PSCustomObject]@{ OK = $false; Message = "Folder does not exist: '$full'" }
    }
    try {
        if ($Action -eq 'Add') { Add-MpPreference -ExclusionPath $full -ErrorAction Stop }
        else { Remove-MpPreference -ExclusionPath $full -ErrorAction Stop }
        [void](Add-WPJournalEntry -Kind 'Security' -Target 'DefenderExclusion' -Action "${Action}:$full" -BeforeValue '' -AfterValue $full -Status 'OK' -Verified $true)
        return [PSCustomObject]@{ OK = $true; Message = "Defender exclusion ${Action}: '$full'." }
    } catch { return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message } }
}

# ==============================================================================
# 12 & 13. LOCALE-INDEPENDENT NATIVE WLANAPI.DLL WI-FI DIAGNOSTICS & PROFILES
#          (100% WORKS ON ARABIC / GERMAN / FRENCH / CJK WINDOWS!)
# ==============================================================================
function Ensure-WPWlanNative {
    if ('WinPulseNative.WPWlanApi' -as [type]) { return $true }
    try {
        $cs = @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
namespace WinPulseNative {
    public sealed class WPWlanStatus {
        public bool Connected; public string SSID = ""; public int SignalPct; public string Radio = ""; public int RxMbps; public int TxMbps;
    }
    public static class WPWlanApi {
        [DllImport("wlanapi.dll")] private static extern uint WlanOpenHandle(uint ver, IntPtr res, out uint neg, out IntPtr hClient);
        [DllImport("wlanapi.dll")] private static extern uint WlanCloseHandle(IntPtr hClient, IntPtr res);
        [DllImport("wlanapi.dll")] private static extern void WlanFreeMemory(IntPtr pMem);
        [DllImport("wlanapi.dll")] private static extern uint WlanEnumInterfaces(IntPtr hClient, IntPtr res, out IntPtr ppList);
        [DllImport("wlanapi.dll")] private static extern uint WlanGetProfileList(IntPtr hClient, ref Guid ifGuid, IntPtr res, out IntPtr ppList);
        [DllImport("wlanapi.dll", CharSet = CharSet.Unicode)] private static extern uint WlanGetProfile(IntPtr hClient, ref Guid ifGuid, string profileName, IntPtr res, out IntPtr pstrXml, ref uint flags, out uint access);
        [DllImport("wlanapi.dll", CharSet = CharSet.Unicode)] private static extern uint WlanDeleteProfile(IntPtr hClient, ref Guid ifGuid, string profileName, IntPtr res);
        [DllImport("wlanapi.dll")] private static extern uint WlanQueryInterface(IntPtr hClient, ref Guid ifGuid, int opCode, IntPtr res, out uint dataSize, out IntPtr ppData, IntPtr valType);

        private static List<Guid> GetInterfaceGuids(IntPtr hClient) {
            var guids = new List<Guid>();
            IntPtr pList = IntPtr.Zero;
            if (WlanEnumInterfaces(hClient, IntPtr.Zero, out pList) == 0 && pList != IntPtr.Zero) {
                try {
                    int count = Marshal.ReadInt32(pList, 0);
                    // WLAN_INTERFACE_INFO: 16B Guid + 512B WCHAR[256] + 4B State = 532 bytes; header = 8 bytes
                    for (int i = 0; i < count; i++) {
                        IntPtr itemPtr = new IntPtr(pList.ToInt64() + 8 + i * 532);
                        byte[] gb = new byte[16];
                        Marshal.Copy(itemPtr, gb, 0, 16);
                        guids.Add(new Guid(gb));
                    }
                } finally { WlanFreeMemory(pList); }
            }
            return guids;
        }

        public static WPWlanStatus GetStatus() {
            var st = new WPWlanStatus();
            uint neg; IntPtr h = IntPtr.Zero;
            if (WlanOpenHandle(2, IntPtr.Zero, out neg, out h) != 0) return st;
            try {
                foreach (Guid g in GetInterfaceGuids(h)) {
                    uint sz; IntPtr pData = IntPtr.Zero;
                    // wlan_intf_opcode_current_connection = 7
                    if (WlanQueryInterface(h, ref g, 7, IntPtr.Zero, out sz, out pData, IntPtr.Zero) == 0 && pData != IntPtr.Zero) {
                        try {
                            int state = Marshal.ReadInt32(pData, 0);
                            if (state == 1) { // wlan_interface_state_connected
                                st.Connected = true;
                                // WLAN_CONNECTION_ATTRIBUTES: state(4)+mode(4)+profileName(512) = offset 520 -> WLAN_ASSOCIATION_ATTRIBUTES
                                // dot11Ssid: uSSIDLength(4) + ucSSID(32) at offset 520
                                int ssidLen = Marshal.ReadInt32(pData, 520);
                                if (ssidLen > 0 && ssidLen <= 32) {
                                    byte[] sb = new byte[ssidLen];
                                    Marshal.Copy(new IntPtr(pData.ToInt64() + 524), sb, 0, ssidLen);
                                    st.SSID = Encoding.UTF8.GetString(sb);
                                }
                                // bssType(4) at 556, bssid(6+2pad) at 560, phyType(4) at 568, phyIndex(4) at 572, signalQuality(4) at 576, rxRate(4) at 580, txRate(4) at 584
                                int phy = Marshal.ReadInt32(pData, 568);
                                st.SignalPct = Marshal.ReadInt32(pData, 576);
                                st.RxMbps = Marshal.ReadInt32(pData, 580) / 1000;
                                st.TxMbps = Marshal.ReadInt32(pData, 584) / 1000;
                                st.Radio = phy == 8 ? "Wi-Fi 5 (802.11ac)" : phy == 10 ? "Wi-Fi 6/6E (802.11ax)" : phy == 11 ? "Wi-Fi 7 (802.11be)" : phy == 7 ? "Wi-Fi 4 (802.11n)" : ("802.11 (PHY " + phy + ")");
                                break;
                            }
                        } finally { WlanFreeMemory(pData); }
                    }
                }
            } finally { WlanCloseHandle(h, IntPtr.Zero); }
            return st;
        }

        public static string[] ListProfileNames() {
            var names = new List<string>();
            uint neg; IntPtr h = IntPtr.Zero;
            if (WlanOpenHandle(2, IntPtr.Zero, out neg, out h) != 0) return names.ToArray();
            try {
                foreach (Guid g in GetInterfaceGuids(h)) {
                    IntPtr pList = IntPtr.Zero;
                    Guid gg = g;
                    if (WlanGetProfileList(h, ref gg, IntPtr.Zero, out pList) == 0 && pList != IntPtr.Zero) {
                        try {
                            int count = Marshal.ReadInt32(pList, 0);
                            // WLAN_PROFILE_INFO: WCHAR[256] (512B) + DWORD flags (4B) = 516 bytes; header = 8 bytes
                            for (int i = 0; i < count; i++) {
                                IntPtr itemPtr = new IntPtr(pList.ToInt64() + 8 + i * 516);
                                string nm = Marshal.PtrToStringUni(itemPtr);
                                if (!string.IsNullOrEmpty(nm) && !names.Contains(nm)) names.Add(nm);
                            }
                        } finally { WlanFreeMemory(pList); }
                    }
                }
            } finally { WlanCloseHandle(h, IntPtr.Zero); }
            return names.ToArray();
        }

        public static string GetProfileKey(string profileName) {
            uint neg; IntPtr h = IntPtr.Zero;
            if (WlanOpenHandle(2, IntPtr.Zero, out neg, out h) != 0) return "";
            try {
                foreach (Guid g in GetInterfaceGuids(h)) {
                    Guid gg = g;
                    IntPtr pXml = IntPtr.Zero;
                    uint flags = 4; // WLAN_PROFILE_GET_PLAINTEXT_KEY
                    uint access;
                    if (WlanGetProfile(h, ref gg, profileName, IntPtr.Zero, out pXml, ref flags, out access) == 0 && pXml != IntPtr.Zero) {
                        try {
                            string xml = Marshal.PtrToStringUni(pXml);
                            var m = Regex.Match(xml, "<keyMaterial>([^<]+)</keyMaterial>", RegexOptions.IgnoreCase);
                            if (m.Success) return m.Groups[1].Value;
                        } finally { WlanFreeMemory(pXml); }
                    }
                }
            } finally { WlanCloseHandle(h, IntPtr.Zero); }
            return "";
        }

        public static bool DeleteProfile(string profileName) {
            uint neg; IntPtr h = IntPtr.Zero;
            if (WlanOpenHandle(2, IntPtr.Zero, out neg, out h) != 0) return false;
            try {
                bool deleted = false;
                foreach (Guid g in GetInterfaceGuids(h)) {
                    Guid gg = g;
                    if (WlanDeleteProfile(h, ref gg, profileName, IntPtr.Zero) == 0) deleted = true;
                }
                return deleted;
            } finally { WlanCloseHandle(h, IntPtr.Zero); }
        }
    }
}
'@
        Add-Type -TypeDefinition $cs -ErrorAction Stop | Out-Null
        return $true
    } catch { return $false }
}

function Get-WPWifiDiagnostics {
    if (Ensure-WPWlanNative) {
        try {
            $s = [WinPulseNative.WPWlanApi]::GetStatus()
            return [PSCustomObject]@{
                Connected = $s.Connected; SSID = $s.SSID
                Signal    = if ($s.Connected) { "$($s.SignalPct)%" } else { '' }
                Radio     = $s.Radio; Channel = ''
                RxMbps    = if ($s.RxMbps -gt 0) { "$($s.RxMbps) Mbps" } else { '' }
                TxMbps    = if ($s.TxMbps -gt 0) { "$($s.TxMbps) Mbps" } else { '' }
            }
        } catch { }
    }
    return [PSCustomObject]@{ Connected = $false; SSID = ''; Signal = ''; Radio = ''; Channel = ''; RxMbps = ''; TxMbps = '' }
}

function Get-WPWifiProfiles {
    param([switch]$MaskKeys)
    $profiles = @()
    if (Ensure-WPWlanNative) {
        try {
            foreach ($ssid in @([WinPulseNative.WPWlanApi]::ListProfileNames() | Select-Object -First 40)) {
                $profiles += [PSCustomObject]@{
                    SSID   = $ssid
                    HasKey = $true
                    Key    = if ($MaskKeys) { '' } else { [WinPulseNative.WPWlanApi]::GetProfileKey($ssid) }
                }
            }
        } catch { }
    }
    return [PSCustomObject]@{ Profiles = $profiles }
}

function Get-WPWifiProfilePassword {
    param([Parameter(Mandatory = $true)][string]$SSID)
    $clean = "$SSID".Trim()
    if (-not $clean) { return [PSCustomObject]@{ OK = $false; Message = 'Missing SSID.' } }
    if (Ensure-WPWlanNative) {
        $k = [WinPulseNative.WPWlanApi]::GetProfileKey($clean)
        return [PSCustomObject]@{ OK = $true; SSID = $clean; Key = $k; HasKey = ($k.Length -gt 0) }
    }
    return [PSCustomObject]@{ OK = $false; Message = 'WLAN API unavailable.' }
}

function Remove-WPWifiProfile {
    param([Parameter(Mandatory = $true)][string]$SSID, [switch]$DryRun)
    $clean = "$SSID".Trim()
    if (-not $clean -or $clean -match '["|&;<>]') { return [PSCustomObject]@{ OK = $false; Message = 'Invalid SSID.' } }
    if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would forget saved Wi-Fi profile '$clean'" } }
    try {
        $ok = $false
        if (Ensure-WPWlanNative) { $ok = [WinPulseNative.WPWlanApi]::DeleteProfile($clean) }
        if (-not $ok) {
            $null = & netsh.exe wlan delete profile name="$clean" 2>&1
            $ok = ($LASTEXITCODE -eq 0)
        }
        if (-not $ok) { return [PSCustomObject]@{ OK = $false; Message = "Failed to delete Wi-Fi profile '$clean' (not found or access denied)." } }
        [void](Add-WPJournalEntry -Kind 'Network' -Target "WiFi:$clean" -Action 'ForgetProfile' -BeforeValue '' -AfterValue 'Deleted' -Status 'OK' -Verified $true)
        return [PSCustomObject]@{ OK = $true; Message = "Forgot Wi-Fi profile '$clean'." }
    } catch { return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message } }
}

# ==============================================================================
# 14. CONTEXT MENU SHELL EXTENSION MANAGER (HKLM+HKCU + DLL VENDOR RESOLUTION)
# ==============================================================================
function Get-WPContextMenuItems {
    $blocked = @{}
    foreach ($bk in @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked'
    )) {
        if (Test-Path -LiteralPath $bk -ErrorAction SilentlyContinue) {
            try {
                $bp = Get-ItemProperty -LiteralPath $bk -ErrorAction SilentlyContinue
                if ($bp) {
                    foreach ($p in $bp.PSObject.Properties) {
                        if ($p.Name -match '^\{[0-9A-Fa-f\-]{36}\}$') { $blocked[$p.Name.ToLower()] = $true }
                    }
                }
            } catch { }
        }
    }
    $items = @(); $seen = @{}
    $roots = @(
        @{ Scope='All Files (*)';     Path='Registry::HKEY_CLASSES_ROOT\*\shellex\ContextMenuHandlers' },
        @{ Scope='Folder Background'; Path='Registry::HKEY_CLASSES_ROOT\Directory\Background\shellex\ContextMenuHandlers' },
        @{ Scope='Directories';       Path='Registry::HKEY_CLASSES_ROOT\Directory\shellex\ContextMenuHandlers' }
    )
    foreach ($r in $roots) {
        if (-not (Test-Path -LiteralPath $r.Path -ErrorAction SilentlyContinue)) { continue }
        foreach ($sub in @(Get-ChildItem -LiteralPath $r.Path -ErrorAction SilentlyContinue)) {
            $clsid = ''
            if ($sub.PSChildName -match '^\{[0-9A-Fa-f\-]{36}\}$') { $clsid = $sub.PSChildName }
            else { try { $clsid = "$((Get-Item -LiteralPath $sub.PSPath -ErrorAction Stop).GetValue(''))".Trim() } catch { } }
            if ($clsid -notmatch '^\{[0-9A-Fa-f\-]{36}\}$') { continue }
            $k = "$($r.Scope)|$($clsid.ToLower())"
            if ($seen.ContainsKey($k)) { continue }
            $seen[$k] = $true
            $dll = ''
            try { $dll = "$((Get-Item -LiteralPath "Registry::HKEY_CLASSES_ROOT\CLSID\$clsid\InprocServer32" -ErrorAction Stop).GetValue(''))".Trim() } catch { }
            $isMs = ($dll -match '(?i)\\Windows\\(System32|SysWOW64|SystemApps)\\|shell32\.dll|windows\.storage\.dll')
            $items += [PSCustomObject]@{
                Name = $sub.PSChildName; Scope = $r.Scope; CLSID = $clsid; DllPath = $dll
                IsSystem = $isMs; Enabled = (-not $blocked.ContainsKey($clsid.ToLower()))
            }
        }
    }
    return [PSCustomObject]@{ Items = @($items | Sort-Object IsSystem, Scope, Name | Select-Object -First 45) }
}

function Set-WPContextMenuItem {
    param([string]$CLSID, [bool]$Enable, [switch]$DryRun)
    if ($CLSID -notmatch '^\{[0-9A-Fa-f]{8}-([0-9A-Fa-f]{4}-){3}[0-9A-Fa-f]{12}\}$') {
        return [PSCustomObject]@{ OK = $false; Message = 'Invalid GUID format for CLSID.' }
    }
    Ensure-WPAutoBaseline -DryRun:$DryRun
    $blockedKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked'
    $wasBlocked = ($null -ne (Get-WPRegValue $blockedKey $CLSID $null))
    $undo = [PSCustomObject]@{ Kind='Registry'; Items=@([PSCustomObject]@{ Path=$blockedKey; Name=$CLSID; Existed=$wasBlocked; Type='String'; Value='Blocked by WinPulse Studio' }) }
    if ($DryRun) { return [PSCustomObject]@{ OK = $true; Verified = $true; Message = "DryRun: Would $(if($Enable){'enable'}else{'block'}) Shell Context Menu CLSID $CLSID" } }
    try {
        if ($Enable) {
            Remove-WPRegProp -Path $blockedKey -Name $CLSID
            Remove-WPRegProp -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked' -Name $CLSID
        } else {
            Set-WPRegProp -Path $blockedKey -Name $CLSID -Value 'Blocked by WinPulse Studio' -Type 'String'
        }
        $nowBlocked = ($null -ne (Get-WPRegValue $blockedKey $CLSID $null))
        $ok = ($Enable -and -not $nowBlocked) -or (-not $Enable -and $nowBlocked)
        [void](Add-WPJournalEntry -Kind 'Shell' -Target $CLSID -Action $(if($Enable){'EnableMenu'}else{'BlockMenu'}) -BeforeValue "Blocked=$wasBlocked" -AfterValue "Blocked=$nowBlocked" -Status $(if($ok){'OK'}else{'Error'}) -UndoPayload $undo -Verified $ok)
        return [PSCustomObject]@{ OK = $ok; Verified = $ok; Message = "Context menu handler $CLSID -> $(if($Enable){'Enabled'}else{'Disabled'}). Restart Explorer to apply." }
    } catch { return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message } }
}

# ==============================================================================
# 15. SAFE MULTI-BROWSER CACHE CLEANER (ALL PROFILES + RUNNING-BROWSER GUARD!)
# ==============================================================================
function Get-WPChromiumCacheDirs {
    param([string]$UserDataDir)
    $dirs = @()
    if (-not (Test-Path -LiteralPath $UserDataDir -ErrorAction SilentlyContinue)) { return $dirs }
    foreach ($prof in @(Get-ChildItem -LiteralPath $UserDataDir -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq 'Default' -or $_.Name -like 'Profile *' })) {
        foreach ($sub in @('Cache\Cache_Data','Cache','Code Cache','GPUCache')) {
            $p = Join-Path $prof.FullName $sub
            if (Test-Path -LiteralPath $p -ErrorAction SilentlyContinue) { $dirs += $p }
        }
    }
    return $dirs
}

function Get-WPBrowserTargets {
    return @(
        @{ Id='chrome';  Name='Google Chrome';   Proc='chrome';  Dirs=(Get-WPChromiumCacheDirs (Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data')) },
        @{ Id='edge';    Name='Microsoft Edge';  Proc='msedge';  Dirs=(Get-WPChromiumCacheDirs (Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\User Data')) },
        @{ Id='brave';   Name='Brave Browser';   Proc='brave';   Dirs=(Get-WPChromiumCacheDirs (Join-Path $env:LOCALAPPDATA 'BraveSoftware\Brave-Browser\User Data')) },
        @{ Id='opera';   Name='Opera / GX';      Proc='opera';   Dirs=@((Join-Path $env:LOCALAPPDATA 'Opera Software\Opera Stable\Cache\Cache_Data'), (Join-Path $env:LOCALAPPDATA 'Opera Software\Opera GX Stable\Cache\Cache_Data')) },
        @{ Id='firefox'; Name='Mozilla Firefox'; Proc='firefox'; Dirs=@(Get-ChildItem -LiteralPath (Join-Path $env:LOCALAPPDATA 'Mozilla\Firefox\Profiles') -Directory -ErrorAction SilentlyContinue | ForEach-Object { Join-Path $_.FullName 'cache2' }) }
    )
}

function Get-WPBrowserAudit {
    $browsers = @(); $totalMB = 0
    foreach ($b in (Get-WPBrowserTargets)) {
        $mb = 0; $files = 0; $exists = $false
        $running = (@(Get-Process -Name $b.Proc -ErrorAction SilentlyContinue).Count -gt 0)
        foreach ($p in @($b.Dirs)) {
            if (-not $p) { continue }
            $sz = Get-WPFolderBytes -Path $p -MaxFiles 10000
            if ($sz.Exists) { $exists = $true; $mb += $sz.SizeMB; $files += $sz.Files }
        }
        $totalMB += $mb
        $browsers += [PSCustomObject]@{ Id=$b.Id; Name=$b.Name; Installed=$exists; Running=$running; CacheMB=[math]::Round($mb, 1); Files=$files }
    }
    return [PSCustomObject]@{ TotalMB = [math]::Round($totalMB, 1); Browsers = $browsers }
}

function Invoke-WPBrowserClean {
    param([string[]]$Ids = @(), [switch]$DryRun)
    $targets = Get-WPBrowserTargets
    $selected = @($targets | Where-Object { -not $Ids -or $Ids.Count -eq 0 -or $Ids -contains $_.Id })
    if ($DryRun) {
        $simMB = 0
        foreach ($b in $selected) { foreach ($p in @($b.Dirs)) { if ($p) { $simMB += (Get-WPFolderBytes -Path $p -MaxFiles 10000).SizeMB } } }
        $simMB = [math]::Round($simMB, 1)
        return [PSCustomObject]@{ OK = $true; FreedMB = $simMB; Message = "DryRun: Would safely clear $simMB MB across $($selected.Count) browser(s) (skips running browsers; Passwords/Bookmarks/Cookies untouched)." }
    }
    $freedBytes = [int64]0; $skipped = @()
    foreach ($b in $selected) {
        if (@(Get-Process -Name $b.Proc -ErrorAction SilentlyContinue).Count -gt 0) {
            $skipped += $b.Name; continue
        }
        foreach ($p in @($b.Dirs)) {
            if ($p -and (Test-Path -LiteralPath $p -ErrorAction SilentlyContinue)) {
                $freedBytes += (Remove-WPFolderContentsSafe -RootPath $p)
            }
        }
    }
    $freed = [math]::Round($freedBytes / 1MB, 1)
    $skipNote = if ($skipped.Count -gt 0) { " (Skipped running: $($skipped -join ', ') — close first for full clean)" } else { '' }
    [void](Add-WPJournalEntry -Kind 'Cleanup' -Target 'BrowserCaches' -Action 'SafeClean' -BeforeValue '' -AfterValue "Freed ${freed}MB" -Status 'OK' -Verified $true)
    return [PSCustomObject]@{ OK = $true; FreedMB = $freed; SkippedRunning = $skipped; Message = "Cleared ${freed} MB of browser caches$skipNote." }
}

# ==============================================================================
# 16. WINDOWS LICENSE & OEM KEY VIEWER (MASKED ON GET, FULL ONLY ON POST REVEAL)
# ==============================================================================
function Get-WPLicenseInfo {
    param([switch]$MaskKey)
    $edition = Get-WPRegValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'EditionID' 'Unknown'
    $oemKey = ''; $status = 'Unknown'
    try {
        $sls = Get-WPCim 'SoftwareLicensingService' | Select-Object -First 1
        if ($sls -and $sls.OA3xOriginalProductKey) { $oemKey = "$($sls.OA3xOriginalProductKey)" }
    } catch { }
    try {
        $slps = @(Get-WPCim 'SoftwareLicensingProduct' -Filter "ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL")
        $slp = ($slps | Sort-Object @{ Expression = { if ($_.LicenseStatus -eq 1) { 0 } else { 1 } } } | Select-Object -First 1)
        if ($slp) {
            $stMap = @{ 0='Unlicensed'; 1='Licensed (Activated)'; 2='OOB Grace'; 3='OOT Grace'; 4='Non-Genuine Grace'; 5='Notification'; 6='Extended Grace' }
            $ls = [int]$slp.LicenseStatus
            $status = if ($stMap.ContainsKey($ls)) { $stMap[$ls] } else { "Status $ls" }
        }
    } catch { }
    return [PSCustomObject]@{
        Edition       = $edition
        LicenseStatus = $status
        HasOemKey     = ($oemKey.Length -gt 5)
        OemKeyMasked  = if ($oemKey.Length -ge 10) { "XXXXX-XXXXX-XXXXX-XXXXX-" + $oemKey.Substring($oemKey.Length - 5) } else { 'Digital License / No BIOS Key' }
        OemKeyFull    = if ($MaskKey) { '' } else { $oemKey }
    }
}


function Get-WPFileLockHandles {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { return [pscustomobject]@{ Ok = $false; Message = 'Path required'; Holders = @() } }
    if ('WinPulse.Core.WinPulseForensics' -as [type]) {
        $holders = @([WinPulse.Core.WinPulseForensics]::ProbeLockedHandles($Path))
        return [pscustomobject]@{ Ok = $true; Path = $Path; Holders = $holders; Count = $holders.Count }
    }
    return [pscustomobject]@{ Ok = $false; Message = 'Native forensic core unavailable'; Holders = @() }
}
