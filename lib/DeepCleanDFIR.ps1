#Requires -Version 5.1
<#
.SYNOPSIS
    DeepClean DFIR & Incident Response Ultra Engine v7.4 (Integrated into WinPulse Studio).
    Features: Forensic Lock, Multi-Case History & Diff, Interactive Process Tree, LNK/ADS/Firewall/Proxy/SMB/RDP,
    Opt-in ACL-verified YARA, DPAPI Quarantine Vault + Service/Task Rollback, and Case Bundle ZIP Export.
#>
Set-StrictMode -Version Latest

$script:DFIRSignatureCache = @{}
$script:DFIRUtf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Get-WPDFIRRoot {
    $baseVault = if ($script:WPVaultRoot -and -not [string]::IsNullOrWhiteSpace($script:WPVaultRoot)) {
        $script:WPVaultRoot
    } else {
        Join-Path (Split-Path -Parent $PSScriptRoot) 'Vault'
    }
    $dir = Join-Path $baseVault 'DFIR'
    foreach ($sub in @($dir, (Join-Path $dir 'Quarantine'), (Join-Path $dir 'Cases'))) {
        if (-not (Test-Path -LiteralPath $sub)) { New-Item -ItemType Directory -Path $sub -Force | Out-Null }
    }
    return $dir
}

function Test-WPDFIRForensicLock {
    $lockFile = Join-Path (Get-WPDFIRRoot) 'forensic_lock.json'
    if (-not (Test-Path -LiteralPath $lockFile)) { return $false }
    try {
        $o = Get-Content -LiteralPath $lockFile -Raw -Encoding UTF8 | ConvertFrom-Json
        return [bool]$o.locked
    } catch { return $false }
}

function Set-WPDFIRForensicLock {
    param([bool]$Locked, [string]$Reason = 'Active DFIR Investigation')
    $lockFile = Join-Path (Get-WPDFIRRoot) 'forensic_lock.json'
    $now = [DateTime]::UtcNow.ToString('o')
    $o = [ordered]@{
        locked    = $Locked
        reason    = $Reason
        updatedUtc = $now
        updatedAt = $now
        lockedBy  = [Environment]::UserName
    }
    [System.IO.File]::WriteAllText($lockFile, ($o | ConvertTo-Json), $script:DFIRUtf8NoBom)
    return [pscustomobject]@{ OK=$true; locked=$Locked; Message=$(if($Locked){'Forensic Lock ENABLED: Temp/Prefetch cleaners paused.'}else{'Forensic Lock RELEASED.'}) }
}

function Redact-DFIRCommandLine {
    param([string]$Value)
    if ([string]::IsNullOrWhiteSpace($Value)) { return $Value }
    $v = $Value
    $v = [regex]::Replace($v, '(?i)(password|passwd|pwd|token|secret|api[_-]?key|client_secret|access_token)(\s*[:=]\s*|\s+)(["''])(?:\\.|(?!\3).)*\3', '$1$2$3[REDACTED]$3')
    $v = [regex]::Replace($v, '(?i)(password|passwd|pwd|token|secret|api[_-]?key|client_secret|access_token|-p)(\s*[:=]\s*|\s+)([^\s"'';&|]+)', '$1$2[REDACTED]')
    $v = [regex]::Replace($v, '(?i)(Bearer\s+|Basic\s+)[A-Za-z0-9._~+/=-]+', '$1[REDACTED]')
    $v = [regex]::Replace($v, '(?i)([?&]sig=)[^&\s]+', '$1[REDACTED]')
    $v = [regex]::Replace($v, '\bAKIA[0-9A-Z]{16}\b', '[REDACTED_AWS_KEY]')
    return $v
}

function Resolve-DFIRDriverPath {
    param([string]$Raw)
    if ([string]::IsNullOrWhiteSpace($Raw)) { return $null }
    $p = $Raw.Trim()
    if ($p -match '^"([^"]+)"') { $p = $matches[1] }
    $p = $p -replace '^\\SystemRoot\\', "$env:WINDIR\" -replace '^\\\?\?\\', ''
    if ($p -match '^(?i)system32\\') { $p = Join-Path $env:WINDIR $p }
    if ($p -match '^(?i)(.+?\.sys)(?:\s|$)') { $p = $matches[1] }
    return [Environment]::ExpandEnvironmentVariables($p)
}

function Get-DFIRSignatureInfo {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) {
        return [pscustomobject]@{ signature='Unavailable'; signer=$null; sha256=$null; exists=$false }
    }
    $key = $Path.ToLowerInvariant()
    if ($script:DFIRSignatureCache.ContainsKey($key)) { return $script:DFIRSignatureCache[$key] }
    $r = [ordered]@{ signature='Unavailable'; signer=$null; sha256=$null; exists=$false }
    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        $r.exists = $true
        try {
            $s = Get-AuthenticodeSignature -LiteralPath $Path -ErrorAction Stop
            $r.signature = [string]$s.Status
            if ($s.SignerCertificate) { $r.signer = $s.SignerCertificate.Subject }
        } catch {}
        try { $r.sha256 = (Get-FileHash -LiteralPath $Path -Algorithm SHA256 -ErrorAction Stop).Hash } catch {}
    }
    $obj = [pscustomobject]$r
    $script:DFIRSignatureCache[$key] = $obj
    return $obj
}

function Test-DFIRProtectedTarget {
    param([string]$TargetName, [string]$StartMode = '')
    if ([string]::IsNullOrWhiteSpace($TargetName)) { return $false }
    if ($StartMode -eq 'Boot') { return $true }
    $critical = @(
        'ntoskrnl','hal','pci','acpi','disk','partmgr','volmgr','volsnap','ntfs','refs',
        'storport','storahci','stornvme','fltmgr','ksecdd','cng','tcpip','ndis','afd',
        'RpcSs','RpcEptMapper','DcomLaunch','LSM','SamSs','PlugPlay','Power','EventLog',
        'WinDefend','WdNisSvc','mpssvc','BFE','nsi','Dhcp','Dnscache'
    )
    $clean = [IO.Path]::GetFileNameWithoutExtension($TargetName.Trim())
    return ($critical -contains $clean)
}

function Test-DFIRAdminOwnedFile {
    param([string]$Path)
    if (-not [IO.Path]::IsPathRooted($Path) -or -not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $false }
    try {
        $acl = Get-Acl -LiteralPath $Path -ErrorAction Stop
        $owner = $acl.Owner
        return ($owner -match '(?i)(BUILTIN\\Administrators|NT AUTHORITY\\SYSTEM)')
    } catch { return $false }
}

function Set-DFIRStatusAtomic {
    param([string]$StatusFile, [string]$State, [string]$Profile, [string]$CaseId, [string]$ActiveEngine, [int]$Count = 0)
    $tmp = "$StatusFile.tmp"
    $obj = @{ state=$State; profile=$Profile; caseId=$CaseId; activeEngine=$ActiveEngine; recordsSoFar=$Count; updatedAt=[DateTime]::UtcNow.ToString('o'); mode='read-only' }
    [System.IO.File]::WriteAllText($tmp, ($obj | ConvertTo-Json -Compress), $script:DFIRUtf8NoBom)
    Move-Item -LiteralPath $tmp -Destination $StatusFile -Force
}

function Write-DFIREventLine {
    param([string]$EventsFile, [string]$Engine, [string]$Type, [string]$Title, [object]$Data, [string]$Severity = 'Inventory', [string]$State = 'Recorded')
    $o = [ordered]@{
        id=[guid]::NewGuid().ToString(); timestamp=[DateTime]::UtcNow.ToString('o'); engine=$Engine
        type=$Type; title=$Title; severity=$Severity; status=$State; data=$Data
    }
    [System.IO.File]::AppendAllText($EventsFile, (($o | ConvertTo-Json -Depth 7 -Compress) + [Environment]::NewLine), $script:DFIRUtf8NoBom)
}

function Add-DFIRPendingApproval {
    param([string]$ApprovalFile, [string]$Title, [string]$Target, [string]$Severity, [string]$Reason, [string]$Action = 'quarantine', [int]$Confidence = 75)
    $list = @()
    if (Test-Path -LiteralPath $ApprovalFile) {
        try { $list = @(Get-Content -LiteralPath $ApprovalFile -Raw -Encoding UTF8 | ConvertFrom-Json) } catch { $list = @() }
    }
    if ($list | Where-Object { $_.target -eq $Target -and $_.status -eq 'pending' }) { return }
    $item = [ordered]@{
        id=[guid]::NewGuid().ToString('N').Substring(0, 12); title=$Title; target=$Target; severity=$Severity
        confidence=$Confidence; reason=$Reason; suggestedAction=$Action
        protectedTarget=(Test-DFIRProtectedTarget -TargetName $Target); status='pending'
        createdAt=[DateTime]::UtcNow.ToString('o'); reviewedAt=$null; reviewNote=''; rollbackData=$null
    }
    $list += [pscustomobject]$item
    [System.IO.File]::WriteAllText($ApprovalFile, ($list | ConvertTo-Json -Depth 7), $script:DFIRUtf8NoBom)
}

function Invoke-WPDFIRScan {
    param([ValidateSet('quick','standard','deep')][string]$Profile = 'standard', [switch]$DryRun, [switch]$IncludeFullCommandLine)
    $root = Get-WPDFIRRoot
    $caseId = (Get-Date -Format 'yyyyMMdd_HHmmss') + '_' + [guid]::NewGuid().ToString('N').Substring(0, 6)
    $caseDir = Join-Path (Join-Path $root 'Cases') $caseId
    if (-not (Test-Path -LiteralPath $caseDir)) { New-Item -ItemType Directory -Path $caseDir -Force | Out-Null }
    $eventsFile   = Join-Path $caseDir 'events.jsonl'
    $activeEvents = Join-Path $root 'events.jsonl'
    $manifestFile = Join-Path $root 'evidence-manifest.json'
    $approvalFile = Join-Path $root 'approval-queue.json'
    $statusFile   = Join-Path $root 'status.json'
    $start  = [DateTime]::UtcNow
    $count  = 0

    $cancelFlag = Join-Path $root 'cancel.flag'; if (Test-Path -LiteralPath $cancelFlag) { Remove-Item -LiteralPath $cancelFlag -Force -ErrorAction SilentlyContinue }
    $skippedList = New-Object System.Collections.Generic.List[string]
    [System.IO.File]::WriteAllText($eventsFile, '', $script:DFIRUtf8NoBom)
    Set-DFIRStatusAtomic $statusFile 'running' $Profile $caseId 'RFC3227 Volatile & Host' 0
    if ($IncludeFullCommandLine) {
        Write-DFIREventLine $eventsFile ([ordered]@{ timestampUtc=[DateTime]::UtcNow.ToString('o'); engine='Policy'; severity='info'; title='Full CommandLine Capture Enabled (Sensitive)'; details='User explicitly enabled unredacted command lines for DFIR triage.' })
        $count++
    }
    # 0. RFC 3227 Volatile Network & Users (Captured First)
    try {
        $vol = Get-DFIRVolatileNetworkAndUsers
        [System.IO.File]::WriteAllText((Join-Path $caseDir 'volatile_rfc3227.json'), ($vol | ConvertTo-Json -Depth 6), $script:DFIRUtf8NoBom)
        foreach ($wl in @($vol.WildcardListeners)) {
            Write-DFIREventLine $eventsFile ([ordered]@{ timestampUtc=[DateTime]::UtcNow.ToString('o'); engine='VolatileNetwork'; severity='medium'; title="Wildcard Listener $($wl.LocalAddress):$($wl.LocalPort) ($($wl.ProcessName))"; path=$wl.Path; sha256=$wl.Sha256; pid=$wl.Pid })
            $count++
        }
    } catch {}

    # 1. Host & Kernel
    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        $sb = $null; try { $sb = Confirm-SecureBootUEFI -ErrorAction Stop } catch {}
        $lsa = $null; try { $lsa = (Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -ErrorAction Stop).RunAsPPL } catch {}
        $hvci = $null; try { $hvci = (Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' -ErrorAction Stop).Enabled } catch {}
        Write-DFIREventLine $eventsFile 'Host & Boot' 'host-state' 'Host & Kernel security baseline' @{
            computer=$env:COMPUTERNAME; caption=$os.Caption; build=$os.BuildNumber; secureBoot=$sb; lsaRunAsPPL=$lsa; hvciEnabled=$hvci
        } | Out-Null; $count++
    } catch {}

    # 2. Processes + Masquerading + Parent-Child + LOLBins
    Set-DFIRStatusAtomic $statusFile 'running' $Profile $caseId 'Processes' $count
    $procs = @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue)
    $procMap = @{}; foreach ($p in $procs) { $procMap[[uint32]$p.ProcessId] = $p }
    foreach ($p in $procs) {
        $parent = if ($procMap.ContainsKey([uint32]$p.ParentProcessId)) { $procMap[[uint32]$p.ParentProcessId] } else { $null }
        $pName = if ($parent) { $parent.Name } else { $null }
        $sig = if ($p.ExecutablePath) { Get-DFIRSignatureInfo -Path $p.ExecutablePath } else { $null }
        $cmd = Redact-DFIRCommandLine -Value $p.CommandLine
        $unusual = ($p.ExecutablePath -and $p.ExecutablePath -match '(?i)(\\Temp\\|\\Users\\Public\\|\\AppData\\Local\\Temp\\)')
        $lolbin  = ($cmd -and $cmd -match '(?i)(powershell.*-enc|mshta\s+http|certutil.*-urlcache|rundll32.*,|regsvr32.*scrobj)')
        $officeSpawn = ($pName -and $pName -match '(?i)^(winword|excel|powerpnt|outlook)\.exe$' -and $p.Name -match '(?i)^(cmd|powershell|wscript|cscript|mshta|rundll32)\.exe$')
        $masq = $false
        if ($p.ExecutablePath -and (Test-Path -LiteralPath $p.ExecutablePath -PathType Leaf)) {
            try {
                $vi = [Diagnostics.FileVersionInfo]::GetVersionInfo($p.ExecutablePath)
                if ($vi.OriginalFilename -and $p.Name -in @('svchost.exe','lsass.exe','csrss.exe','services.exe') -and $vi.OriginalFilename -ne $p.Name) { $masq = $true }
            } catch {}
        }
        $sev = if ($unusual -or $lolbin -or $officeSpawn -or $masq) { 'Review required' } else { 'Inventory' }
        Write-DFIREventLine $eventsFile 'Processes' 'process' "Process: $($p.Name)" @{
            pid=$p.ProcessId; parentPid=$p.ParentProcessId; parentName=$pName; name=$p.Name; path=$p.ExecutablePath; commandLine=$cmd
            created=$p.CreationDate; signature=if($sig){$sig.signature}else{'Unavailable'}; sha256=if($sig){$sig.sha256}else{$null}
            unusualPath=$unusual; lolbinSignal=$lolbin; officeSpawn=$officeSpawn; masquerading=$masq
        } $sev | Out-Null; $count++
        if (($masq -or ($unusual -and $sig -and $sig.signature -ne 'Valid')) -and $p.ExecutablePath) {
            Add-DFIRPendingApproval $approvalFile "Suspicious process: $($p.Name)" $p.ExecutablePath 'High' "Unusual path ($unusual) or masquerading ($masq) without valid signature." 'quarantine' 85
        }
    }

    # 3. Drivers + Code Integrity
    Set-DFIRStatusAtomic $statusFile 'running' $Profile $caseId 'Drivers' $count
    foreach ($d in @(Get-CimInstance Win32_SystemDriver -ErrorAction SilentlyContinue)) {
        $dp = Resolve-DFIRDriverPath -Raw $d.PathName
        $sig = Get-DFIRSignatureInfo -Path $dp
        Write-DFIREventLine $eventsFile 'Drivers' 'driver' "Driver: $($d.Name)" @{
            name=$d.Name; state=$d.State; startMode=$d.StartMode; path=$dp; signature=$sig.signature; signer=$sig.signer; sha256=$sig.sha256
        } $(if($sig.exists -and $sig.signature -ne 'Valid'){'Review required'}else{'Inventory'}) | Out-Null; $count++
    }
    try {
        foreach ($ci in (Get-WinEvent -FilterHashtable @{ LogName='Microsoft-Windows-CodeIntegrity/Operational'; Id=@(3004,3033,3076,3077) } -MaxEvents 40 -ErrorAction Stop)) {
            Write-DFIREventLine $eventsFile 'Drivers' 'code-integrity' "CodeIntegrity Event $($ci.Id)" @{ eventId=$ci.Id; time=$ci.TimeCreated; message=(Redact-DFIRCommandLine ($ci.Message -replace '[\r\n]+',' ')) } 'Review required' | Out-Null; $count++
        }
    } catch {}

    # 4. Services
    Set-DFIRStatusAtomic $statusFile 'running' $Profile $caseId 'Services' $count
    foreach ($s in @(Get-CimInstance Win32_Service -ErrorAction SilentlyContinue)) {
        $unquoted = ($s.PathName -and $s.PathName -notmatch '^\s*"' -and $s.PathName -match '^\s*[A-Za-z]:\\[^"]*?\s+[^"]*?\.exe')
        Write-DFIREventLine $eventsFile 'Services' 'service' "Service: $($s.Name)" @{
            name=$s.Name; state=$s.State; startMode=$s.StartMode; startName=$s.StartName; path=$s.PathName; unquotedPath=$unquoted
        } $(if($unquoted){'Review required'}else{'Inventory'}) | Out-Null; $count++
    }

    # 5. Persistence + LNK Shortcut Inspection
    Set-DFIRStatusAtomic $statusFile 'running' $Profile $caseId 'Persistence' $count
    foreach ($key in @('HKLM:\Software\Microsoft\Windows\CurrentVersion\Run','HKCU:\Software\Microsoft\Windows\CurrentVersion\Run','HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run','HKLM:\Software\Microsoft\Windows NT\CurrentVersion\Winlogon','HKLM:\System\CurrentControlSet\Control\Session Manager')) {
        if (Test-Path -LiteralPath $key) {
            $item = Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue
            foreach ($prop in $item.PSObject.Properties | Where-Object { $_.Name -notmatch '^PS' }) {
                Write-DFIREventLine $eventsFile 'Persistence' 'registry-autostart' "Autostart: $($prop.Name)" @{ location=$key; name=$prop.Name; command=(Redact-DFIRCommandLine ([string]$prop.Value)) } | Out-Null; $count++
            }
        }
    }
    try {
        foreach ($t in (Get-ScheduledTask -ErrorAction Stop | Select-Object -First 400)) {
            $cmdStr = ($t.Actions | ForEach-Object { "$($_.Execute) $($_.Arguments)" }) -join '; '
            $suspTask = ($cmdStr -match '(?i)(powershell.*-enc|mshta|certutil|AppData\\Local\\Temp)')
            Write-DFIREventLine $eventsFile 'Persistence' 'scheduled-task' "Task: $($t.TaskName)" @{
                name=$t.TaskName; location=$t.TaskPath; state=[string]$t.State; command=(Redact-DFIRCommandLine $cmdStr); suspicious=$suspTask
            } $(if($suspTask){'Review required'}else{'Inventory'}) | Out-Null; $count++
            if ($suspTask) {
                Add-DFIRPendingApproval $approvalFile "Suspicious Scheduled Task: $($t.TaskName)" "$($t.TaskPath)$($t.TaskName)" 'High' "Task runs suspicious command: $(Redact-DFIRCommandLine $cmdStr)" 'disable-task' 80
            }
        }
    } catch {}
    foreach ($wmiClass in @('__EventFilter','__EventConsumer','__FilterToConsumerBinding')) {
        try {
            foreach ($w in (Get-CimInstance -Namespace root\subscription -ClassName $wmiClass -ErrorAction Stop)) {
                Write-DFIREventLine $eventsFile 'Persistence' 'wmi-subscription' "WMI $wmiClass" @{ class=$wmiClass; name=$w.Name; command=(Redact-DFIRCommandLine ([string]$w.CommandLineTemplate)) } 'Review required' | Out-Null; $count++
            }
        } catch {}
    }
    if (Test-Path -LiteralPath 'HKCU:\Software\Classes\CLSID') {
        Get-ChildItem -LiteralPath 'HKCU:\Software\Classes\CLSID' -ErrorAction SilentlyContinue | Select-Object -First 150 | ForEach-Object {
            $inproc = Join-Path $_.PSPath 'InprocServer32'
            if (Test-Path -LiteralPath $inproc) {
                $val = (Get-ItemProperty -LiteralPath $inproc -ErrorAction SilentlyContinue).'(default)'
                if ($val) { Write-DFIREventLine $eventsFile 'Persistence' 'com-hijack' 'User CLSID InprocServer32' @{ location=$inproc; path=$val } 'Review required' | Out-Null; $count++ }
            }
        }
    }
    try {
        $shell = New-Object -ComObject WScript.Shell
        foreach ($lnkDir in @("$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Startup", "$env:USERPROFILE\Desktop")) {
            if (Test-Path -LiteralPath $lnkDir) {
                Get-ChildItem -LiteralPath $lnkDir -Filter '*.lnk' -File -ErrorAction SilentlyContinue | Select-Object -First 60 | ForEach-Object {
                    $sc = $shell.CreateShortcut($_.FullName)
                    $full = "$($sc.TargetPath) $($sc.Arguments)"
                    $susp = ($full -match '(?i)(powershell|cmd\.exe|mshta|wscript|cscript).*(-enc|http|temp)')
                    Write-DFIREventLine $eventsFile 'Persistence' 'lnk-shortcut' "LNK: $($_.Name)" @{ path=$_.FullName; target=$sc.TargetPath; args=(Redact-DFIRCommandLine $sc.Arguments); suspicious=$susp } $(if($susp){'Review required'}else{'Inventory'}) | Out-Null; $count++
                }
            }
        }
    } catch {}

    # 6. Network, Firewall, Proxy, SMB/RDP & Security Events
    Set-DFIRStatusAtomic $statusFile 'running' $Profile $caseId 'Network & Security' $count
    try {
        foreach ($c in (Get-NetTCPConnection -ErrorAction Stop | Select-Object -First 250)) {
            $pn = if ($procMap.ContainsKey([uint32]$c.OwningProcess)) { $procMap[[uint32]$c.OwningProcess].Name } else { $null }
            Write-DFIREventLine $eventsFile 'Network' 'tcp' "TCP $($c.LocalAddress):$($c.LocalPort) -> $($c.RemoteAddress):$($c.RemotePort)" @{
                local="$($c.LocalAddress):$($c.LocalPort)"; remote="$($c.RemoteAddress):$($c.RemotePort)"; state=[string]$c.State; pid=$c.OwningProcess; process=$pn
            } | Out-Null; $count++
        }
    } catch {}
    try {
        $proxy = Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction SilentlyContinue
        if ($proxy -and $proxy.ProxyEnable -eq 1) {
            Write-DFIREventLine $eventsFile 'Network' 'proxy-config' "WinINET Proxy Enabled: $($proxy.ProxyServer)" @{ proxyServer=$proxy.ProxyServer } 'Review required' | Out-Null; $count++
        }
    } catch {}
    foreach ($logCfg in @(@{n='Microsoft-Windows-Windows Defender/Operational';ids=@(1116,1117,5001,5007)}, @{n='System';ids=@(7045)}, @{n='Security';ids=@(4625,4720,4732)})) {
        try {
            foreach ($ev in (Get-WinEvent -FilterHashtable @{ LogName=$logCfg.n; Id=$logCfg.ids } -MaxEvents 40 -ErrorAction Stop)) {
                Write-DFIREventLine $eventsFile 'Windows Security' 'security-event' "$($logCfg.n) ID $($ev.Id)" @{ eventId=$ev.Id; time=$ev.TimeCreated; message=(Redact-DFIRCommandLine ($ev.Message -replace '[\r\n]+',' ')) } 'Review required' | Out-Null; $count++
            }
        } catch {}
    }

    # 7. Standard / Deep: Filesystem ADS, Double Extensions, Prefetch & Opt-in YARA
    if ($Profile -in @('standard','deep')) {
        Set-DFIRStatusAtomic $statusFile 'running' $Profile $caseId 'Filesystem' $count
        foreach ($scanDir in @($env:TEMP, "$env:USERPROFILE\Downloads", "$env:PUBLIC")) {
            if ($scanDir -and (Test-Path -LiteralPath $scanDir)) {
                Get-ChildItem -LiteralPath $scanDir -File -ErrorAction SilentlyContinue | Select-Object -First 100 | ForEach-Object {
                    if ($_.Name -match '\.(pdf|docx?|xlsx?|jpg|png)\.(exe|scr|bat|vbs|ps1)$') {
                        Write-DFIREventLine $eventsFile 'Filesystem' 'double-ext' "Double extension: $($_.Name)" @{ path=$_.FullName } 'Review required' | Out-Null; $count++
                        Add-DFIRPendingApproval $approvalFile "Double-extension executable: $($_.Name)" $_.FullName 'High' 'Classic masquerading filename with double extension.' 'quarantine' 90
                    }
                    try {
                        $streams = @(Get-Item -LiteralPath $_.FullName -Stream * -ErrorAction Stop | Where-Object { $_.Stream -notin @(':$DATA','Zone.Identifier') })
                        if ($streams.Count -gt 0) {
                            Write-DFIREventLine $eventsFile 'Filesystem' 'ntfs-ads' "Hidden NTFS ADS on $($_.Name)" @{ path=$_.FullName; streams=($streams.Stream -join ',') } 'Review required' | Out-Null; $count++
                        }
                    } catch {}
                }
            }
        }
        $pfDir = Join-Path $env:WINDIR 'Prefetch'
        if (Test-Path -LiteralPath $pfDir) {
            Get-ChildItem -LiteralPath $pfDir -Filter '*.pf' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 80 | ForEach-Object {
                Write-DFIREventLine $eventsFile 'Filesystem' 'prefetch' "Prefetch: $($_.Name)" @{ name=$_.Name; modifiedUtc=$_.LastWriteTimeUtc; length=$_.Length } | Out-Null; $count++
            }
        }
        $yaraCfgPath = Join-Path $root 'yara.json'
        if ($Profile -eq 'deep' -and (Test-Path -LiteralPath $yaraCfgPath) -and (Test-DFIRAdminOwnedFile $yaraCfgPath)) {
            try {
                $yc = Get-Content -LiteralPath $yaraCfgPath -Raw | ConvertFrom-Json
                if ($yc.enabled -and (Test-DFIRAdminOwnedFile $yc.executable) -and (Test-Path -LiteralPath $yc.rulesDirectory -PathType Container)) {
                    $rules = @(Get-ChildItem -LiteralPath $yc.rulesDirectory -Filter '*.yar*' -File | Select-Object -First 20 | ForEach-Object { $_.FullName })
                    if ($rules.Count -gt 0) {
                        foreach ($p in ($procs | Where-Object { $_.ExecutablePath } | Select-Object -ExpandProperty ExecutablePath -Unique | Select-Object -First 30)) {
                            $yo = @(& $yc.executable -a 20 -m @rules $p 2>$null)
                            if ($LASTEXITCODE -eq 0 -and $yo.Count -gt 0) {
                                Write-DFIREventLine $eventsFile 'Filesystem' 'yara-match' "YARA match on $(Split-Path -Leaf $p)" @{ path=$p; match=($yo -join ' ') } 'Review required' | Out-Null; $count++
                            }
                        }
                    }
                }
            } catch {}
        }
    }

    $sha = (Get-FileHash -LiteralPath $eventsFile -Algorithm SHA256).Hash
    $manifest = [ordered]@{
        caseId=$caseId; profile=$Profile; startedUtc=$start.ToString('o'); completedUtc=[DateTime]::UtcNow.ToString('o')
        recordCount=$count; eventFileSha256=$sha; collectionMode='read-only'
        limitations=@('Live RAM acquisition is not performed automatically','UEFI/firmware rootkits remain outside user-mode visibility')
    }
    [System.IO.File]::WriteAllText($manifestFile, ($manifest | ConvertTo-Json -Depth 5), $script:DFIRUtf8NoBom)

    # Archive case into Vault\DFIR\Cases\<caseId>\
    $caseDir = Join-Path (Join-Path $root 'Cases') $caseId
    New-Item -ItemType Directory -Path $caseDir -Force | Out-Null
    Copy-Item -LiteralPath $eventsFile -Destination $activeEvents -Force
    Copy-Item -LiteralPath $manifestFile -Destination (Join-Path $caseDir 'evidence-manifest.json') -Force

    $null = Build-WPDFIRFindingsAndCase -EventsPath $eventsFile -CaseDir $caseDir -CaseId $caseId -Profile $Profile -Skipped $skippedList
    Set-DFIRStatusAtomic $statusFile 'completed' $Profile $caseId 'Completed' $count
    return [pscustomobject]@{ OK=$true; Message="DFIR $Profile scan completed ($count records)."; caseId=$caseId; recordCount=$count; sha256=$sha }
}

function Build-DFIRProcessTree {
    param([array]$Events)
    $procEvs = @($Events | Where-Object { $_.engine -eq 'Processes' -and $_.data })
    if ($procEvs.Count -eq 0) { return @() }
    $byPid = @{}
    foreach ($e in $procEvs) { $byPid[[int]$e.data.pid] = $e }
    $tree = @()
    foreach ($e in ($procEvs | Select-Object -First 150)) {
        $depth = 0; $cur = [int]$e.data.parentPid; $guard = 0
        while ($byPid.ContainsKey($cur) -and $guard -lt 6) {
            $depth++; $nextPid = [int]$byPid[$cur].data.parentPid
            if ($nextPid -eq $cur) { break }
            $cur = $nextPid; $guard++
        }
        $tree += [pscustomobject]@{
            pid=$e.data.pid; parentPid=$e.data.parentPid; name=$e.data.name; parentName=$e.data.parentName
            depth=$depth; signature=$e.data.signature; path=$e.data.path; severity=$e.severity
        }
    }
    return $tree
}

function Get-WPDFIRCases {
    $casesDir = Join-Path (Get-WPDFIRRoot) 'Cases'
    $out = @()
    foreach ($d in (Get-ChildItem -LiteralPath $casesDir -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending)) {
        $mf = Join-Path $d.FullName 'evidence-manifest.json'
        if (Test-Path -LiteralPath $mf) {
            try { $out += (Get-Content -LiteralPath $mf -Raw -Encoding UTF8 | ConvertFrom-Json) } catch {}
        }
    }
    return [pscustomobject]@{ OK=$true; cases=$out }
}

function Compare-WPDFIRCases {
    param([string]$BaseCaseId, [string]$TargetCaseId)
    $casesDir = Join-Path (Get-WPDFIRRoot) 'Cases'
    $f1 = Join-Path (Join-Path $casesDir $BaseCaseId) 'events.jsonl'
    $f2 = Join-Path (Join-Path $casesDir $TargetCaseId) 'events.jsonl'
    if (-not (Test-Path -LiteralPath $f1) -or -not (Test-Path -LiteralPath $f2)) {
        return [pscustomobject]@{ OK=$false; Message='One or both case IDs not found.' }
    }
    $set1 = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    foreach ($ln in (Get-Content -LiteralPath $f1 -Encoding UTF8 | Where-Object { $_ })) {
        try { $o = $ln | ConvertFrom-Json; [void]$set1.Add("$($o.engine)|$($o.title)|$($o.sha256)|$($o.path)") } catch {}
    }
    $added = @()
    foreach ($ln in (Get-Content -LiteralPath $f2 -Encoding UTF8 | Where-Object { $_ })) {
        try {
            $o = $ln | ConvertFrom-Json
            if (-not $set1.Contains("$($o.engine)|$($o.title)|$($o.sha256)|$($o.path)")) { $added += [pscustomobject]@{ engine=$o.engine; title=$o.title; severity=$o.severity; sha256=$o.sha256; path=$o.path } }
        } catch {}
    }
    return [pscustomobject]@{ OK=$true; baseCase=$BaseCaseId; targetCase=$TargetCaseId; addedCount=$added.Count; added=@($added | Select-Object -First 150) }
}

function Get-WPDFIRSnapshot {
    $root = Get-WPDFIRRoot
    $eventsFile   = Join-Path $root 'events.jsonl'
    $manifestFile = Join-Path $root 'evidence-manifest.json'
    $approvalFile = Join-Path $root 'approval-queue.json'
    $statusFile   = Join-Path $root 'status.json'
    $qDir         = Join-Path $root 'Quarantine'

    $status = @{ state='idle'; profile='standard'; caseId=$null; activeEngine='Ready'; recordsSoFar=0; updatedAt=$null }
    if (Test-Path -LiteralPath $statusFile) { try { $status = Get-Content -LiteralPath $statusFile -Raw -Encoding UTF8 | ConvertFrom-Json } catch {} }
    $manifest = $null
    if (Test-Path -LiteralPath $manifestFile) { try { $manifest = Get-Content -LiteralPath $manifestFile -Raw -Encoding UTF8 | ConvertFrom-Json } catch {} }

    $verified = $false; $verifyMsg = 'No evidence ledger yet'
    if ($manifest -and (Test-Path -LiteralPath $eventsFile)) {
        $actual = (Get-FileHash -LiteralPath $eventsFile -Algorithm SHA256).Hash
        $verified = ($actual.ToLowerInvariant() -eq [string]$manifest.eventFileSha256.ToLowerInvariant())
        $verifyMsg = if ($verified) { 'SHA-256 Ledger Verified' } else { 'TAMPER WARNING: Hash Mismatch' }
    }

    $events = @()
    if (Test-Path -LiteralPath $eventsFile) {
        foreach ($ln in (Get-Content -LiteralPath $eventsFile -Encoding UTF8 | Where-Object { $_ } | Select-Object -Last 800)) {
            try { $events += ($ln | ConvertFrom-Json) } catch {}
        }
    }

    $groups = @{}
    foreach ($ev in $events) {
        $d = $ev.data; if ($null -eq $d) { continue }
        $keys = @()
        if ($d.PSObject.Properties['sha256'] -and $d.sha256) { $keys += "sha256:$($d.sha256.ToString().ToLowerInvariant())" }
        if ($d.PSObject.Properties['path'] -and $d.path)     { $keys += "path:$($d.path.ToString().ToLowerInvariant())" }
        if ($d.PSObject.Properties['pid'] -and $d.PSObject.Properties['created'] -and $d.pid -and $d.created) { $keys += "proc:$($d.pid)@$($d.created)" }
        foreach ($k in $keys) { if (-not $groups.ContainsKey($k)) { $groups[$k] = @() }; $groups[$k] += $ev.engine }
    }
    $corrs = @($groups.GetEnumerator() | Where-Object { $_.Value.Count -gt 1 } | ForEach-Object {
        $parts = $_.Key -split ':', 2; $uniqEng = @($_.Value | Select-Object -Unique)
        [pscustomobject]@{ relation=$parts[0]; value=$parts[1]; count=$_.Value.Count; confidence=[math]::Min(95, 45 + ($uniqEng.Count * 15) + ($_.Value.Count * 5)); engines=($uniqEng -join ', ') }
    } | Sort-Object confidence -Descending | Select-Object -First 100)

    $approvals = @()
    if (Test-Path -LiteralPath $approvalFile) { try { $approvals = @(Get-Content -LiteralPath $approvalFile -Raw -Encoding UTF8 | ConvertFrom-Json) } catch {} }
    $quarantine = @()
    foreach ($mf in (Get-ChildItem -LiteralPath $qDir -Filter '*.meta.json' -File -ErrorAction SilentlyContinue)) {
        try { $quarantine += (Get-Content -LiteralPath $mf.FullName -Raw -Encoding UTF8 | ConvertFrom-Json) } catch {}
    }

    $fFile = Join-Path $root 'findings.json'
    $fList = if (Test-Path -LiteralPath $fFile) { try { @(Get-Content -LiteralPath $fFile -Raw -Encoding UTF8 | ConvertFrom-Json) } catch { @() } } else { @() }
    $nObj = Get-WPDFIRCaseNotes
    return [pscustomobject]@{
        OK=$true; forensicLock=(Test-WPDFIRForensicLock); status=$status; manifest=$manifest
        verification=[pscustomobject]@{ valid=$verified; message=$verifyMsg ; findings = $fList; notes = $nObj.Notes }
        events=@($events | Select-Object -Last 300); processTree=(Build-DFIRProcessTree $events)
        correlations=$corrs; approvals=$approvals; quarantine=$quarantine; cases=(Get-WPDFIRCases).cases
    }
}

function Invoke-WPDFIRApprovalReview {
    param([string]$Id, [string]$Decision, [string]$Note = '', [switch]$DryRun)
    if ($Decision -notin @('quarantine','disable-service','disable-task','reject','ignore')) {
        return [pscustomobject]@{ OK=$false; Message="Unsupported decision: $Decision" }
    }
    $root = Get-WPDFIRRoot
    $approvalFile = Join-Path $root 'approval-queue.json'
    if (-not (Test-Path -LiteralPath $approvalFile)) { return [pscustomobject]@{ OK=$false; Message='Approval queue empty' } }
    $items = @(Get-Content -LiteralPath $approvalFile -Raw -Encoding UTF8 | ConvertFrom-Json)
    $targetItem = $items | Where-Object { $_.id -eq $Id } | Select-Object -First 1
    if ($null -eq $targetItem) { return [pscustomobject]@{ OK=$false; Message='Approval item not found' } }
    if ($targetItem.status -ne 'pending') { return [pscustomobject]@{ OK=$false; Message='Item already reviewed' } }

    if ($Decision -in @('quarantine','disable-service') -and (Test-DFIRProtectedTarget -TargetName $targetItem.target)) {
        return [pscustomobject]@{ OK=$false; Message="Blocked by Protected Boot Allowlist: $($targetItem.target)" }
    }

    $rbData = $null
    if ($Decision -eq 'quarantine' -and -not $DryRun -and (Test-Path -LiteralPath $targetItem.target -PathType Leaf)) {
        $qDir = Join-Path $root 'Quarantine'; $qid = [guid]::NewGuid().ToString('N').Substring(0, 12)
        $bytes = [System.IO.File]::ReadAllBytes($targetItem.target)
        $sha = (Get-FileHash -LiteralPath $targetItem.target -Algorithm SHA256).Hash
        Add-Type -AssemblyName System.Security -ErrorAction SilentlyContinue
        $enc = [System.Security.Cryptography.ProtectedData]::Protect($bytes, $null, [System.Security.Cryptography.DataProtectionScope]::CurrentUser)
        $qPath = Join-Path $qDir "$qid.quar"; [System.IO.File]::WriteAllBytes($qPath, $enc)
        $meta = [ordered]@{ id=$qid; originalPath=$targetItem.target; vaultPath=$qPath; sha256=$sha; quarantinedAt=[DateTime]::UtcNow.ToString('o'); restored=$false }
        [System.IO.File]::WriteAllText((Join-Path $qDir "$qid.meta.json"), ($meta | ConvertTo-Json), $script:DFIRUtf8NoBom)
        Remove-Item -LiteralPath $targetItem.target -Force
    } elseif ($Decision -eq 'disable-task' -and -not $DryRun) {
        try {
            $tPath = Split-Path -Parent $targetItem.target; $tName = Split-Path -Leaf $targetItem.target
            $tObj = Get-ScheduledTask -TaskPath "$tPath\" -TaskName $tName -ErrorAction Stop
            $rbData = @{ kind='task'; taskPath="$tPath\"; taskName=$tName; prevState=[string]$tObj.State; rolledBack=$false }
            Disable-ScheduledTask -TaskPath "$tPath\" -TaskName $tName -ErrorAction Stop | Out-Null
        } catch { return [pscustomobject]@{ OK=$false; Message="Task disable failed: $($_.Exception.Message)" } }
    } elseif ($Decision -eq 'disable-service' -and -not $DryRun) {
        try {
            $svc = Get-CimInstance Win32_Service -Filter "Name='$($targetItem.target)'" -ErrorAction Stop
            $rbData = @{ kind='service'; name=$targetItem.target; prevStartMode=$svc.StartMode; rolledBack=$false }
            & sc.exe config $targetItem.target start= disabled | Out-Null
        } catch { return [pscustomobject]@{ OK=$false; Message="Service disable failed: $($_.Exception.Message)" } }
    }

    $targetItem.status = $Decision; $targetItem.reviewedAt = [DateTime]::UtcNow.ToString('o'); $targetItem.reviewNote = $Note; $targetItem.rollbackData = $rbData
    [System.IO.File]::WriteAllText($approvalFile, ($items | ConvertTo-Json -Depth 7), $script:DFIRUtf8NoBom)
    return [pscustomobject]@{ OK=$true; Message="Decision '$Decision' applied to $($targetItem.target)" }
}

function Invoke-WPDFIRRollbackAction {
    param([string]$Id, [switch]$DryRun)
    $root = Get-WPDFIRRoot; $approvalFile = Join-Path $root 'approval-queue.json'
    if (-not (Test-Path -LiteralPath $approvalFile)) { return [pscustomobject]@{ OK=$false; Message='No approval records' } }
    $items = @(Get-Content -LiteralPath $approvalFile -Raw -Encoding UTF8 | ConvertFrom-Json)
    $item = $items | Where-Object { $_.id -eq $Id } | Select-Object -First 1
    if ($null -eq $item -or $null -eq $item.rollbackData) { return [pscustomobject]@{ OK=$false; Message='No rollback metadata available' } }
    if ($item.rollbackData.rolledBack) { return [pscustomobject]@{ OK=$false; Message='Already rolled back' } }
    if (-not $DryRun) {
        if ($item.rollbackData.kind -eq 'task') {
            if ($item.rollbackData.prevState -eq 'Disabled') {
                Disable-ScheduledTask -TaskPath $item.rollbackData.taskPath -TaskName $item.rollbackData.taskName -ErrorAction Stop | Out-Null
            } else {
                Enable-ScheduledTask -TaskPath $item.rollbackData.taskPath -TaskName $item.rollbackData.taskName -ErrorAction Stop | Out-Null
            }
        } elseif ($item.rollbackData.kind -eq 'service') {
            $psMode = [string]$item.rollbackData.prevStartMode
            $mode = switch -Regex ($psMode) {
                '^(?i)Auto(matic)?$' { 'auto'; break }
                '^(?i)Delayed'        { 'delayed-auto'; break }
                '^(?i)Disabled$'      { 'disabled'; break }
                default               { 'demand' }
            }
            & sc.exe config $item.rollbackData.name start= $mode | Out-Null
        }
        $item.rollbackData.rolledBack = $true
        [System.IO.File]::WriteAllText($approvalFile, ($items | ConvertTo-Json -Depth 7), $script:DFIRUtf8NoBom)
    }
    return [pscustomobject]@{ OK=$true; Message="Rolled back $($item.target)" }
}

function Invoke-WPDFIRQuarantineRestore {
    param([string]$QuarantineId, [switch]$DryRun)
    $root = Get-WPDFIRRoot
    $metaPath = Join-Path (Join-Path $root 'Quarantine') "$QuarantineId.meta.json"
    if (-not (Test-Path -LiteralPath $metaPath)) { return [pscustomobject]@{ OK=$false; Message='Quarantine item not found' } }
    $meta = Get-Content -LiteralPath $metaPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($meta.restored) { return [pscustomobject]@{ OK=$false; Message='Already restored' } }
    if (-not $DryRun) {
        Add-Type -AssemblyName System.Security -ErrorAction SilentlyContinue
        $enc = [System.IO.File]::ReadAllBytes($meta.vaultPath)
        $dec = [System.Security.Cryptography.ProtectedData]::Unprotect($enc, $null, [System.Security.Cryptography.DataProtectionScope]::CurrentUser)
        $parent = Split-Path -Parent $meta.originalPath
        if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
        [System.IO.File]::WriteAllBytes($meta.originalPath, $dec)
        $meta.restored = $true
        [System.IO.File]::WriteAllText($metaPath, ($meta | ConvertTo-Json), $script:DFIRUtf8NoBom)
    }
    return [pscustomobject]@{ OK=$true; Message="Restored $($meta.originalPath)" }
}

function Export-WPDFIRReport {
    $snap = Get-WPDFIRSnapshot
    $sha = if ($snap.manifest) { $snap.manifest.eventFileSha256 } else { 'N/A' }
    $rows = ($snap.events | ForEach-Object {
        "<tr><td>$([System.Net.WebUtility]::HtmlEncode($_.timestamp))</td><td>$([System.Net.WebUtility]::HtmlEncode($_.engine))</td><td>$([System.Net.WebUtility]::HtmlEncode($_.title))</td><td>$([System.Net.WebUtility]::HtmlEncode($_.severity))</td></tr>"
    }) -join "`n"
    $html = "<!doctype html><html><head><meta charset='utf-8'><title>WinPulse + DeepClean DFIR Ultra Report</title><style>body{font-family:Segoe UI,Arial,sans-serif;background:#0b1220;color:#e7edf6;padding:24px}table{width:100%;border-collapse:collapse}td,th{border:1px solid #24364c;padding:8px;font-size:12px;text-align:left}</style></head><body><h1>WinPulse Studio v7.4 + DeepClean DFIR Ultra Report</h1><p>Integrity: $([System.Net.WebUtility]::HtmlEncode($snap.verification.message)) | SHA-256: $sha</p><table><thead><tr><th>Timestamp</th><th>Engine</th><th>Observation</th><th>Severity</th></tr></thead><tbody>$rows</tbody></table></body></html>"
    return [pscustomobject]@{ OK=$true; Html=$html }
}

function Save-WPDFIRDeepArtifactsBundle {
    $root = Get-WPDFIRRoot
    $deepObj = [ordered]@{
        acquiredUtc = [DateTime]::UtcNow.ToString('o')
        host        = $env:COMPUTERNAME
        user        = $env:USERNAME
        tool        = 'WinPulse Studio DeepClean DFIR'
        version     = '8.0.1'
        ntfsUsnAds  = (Get-DFIRNtfsUsnAndAds)
        prefetchShim = (Get-DFIRPrefetchAndShimCache)
        memoryRwx   = (Get-DFIRMemoryAnomalies)
        eventGaps   = (Get-DFIREventGapsAndCorrelation)
        etwSessions = (Get-DFIREtwSessions)
        volatileRfc3227 = (Get-DFIRVolatileNetworkAndUsers)
        userAssistUsb   = (Get-DFIRUserAssistAndUsb)
    }
    $deepPath = Join-Path $root 'v8_deep_artifacts.json'
    [System.IO.File]::WriteAllText($deepPath, ($deepObj | ConvertTo-Json -Depth 7), $script:DFIRUtf8NoBom)
    return $deepPath
}

function Export-WPDFIRBundleZip {
    $root = Get-WPDFIRRoot
    $null = Save-WPDFIRDeepArtifactsBundle
    $null = Export-WPDFIRTimelineCsv
    $rep = Export-WPDFIRReport
    $repFile = Join-Path $root 'DFIR_Report.html'
    [System.IO.File]::WriteAllText($repFile, $rep.Html, $script:DFIRUtf8NoBom)
    $bundlePath = Join-Path $root ("DFIR_Bundle_" + (Get-Date -Format 'yyyyMMdd_HHmmss') + ".zip")
    $stage = Join-Path $root '_bundle_stage'
    if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
    New-Item -ItemType Directory -Path $stage -Force | Out-Null
    $hashes = @()
    foreach ($fn in @('events.jsonl','evidence-manifest.json','approval-queue.json','DFIR_Report.html','v8_deep_artifacts.json','forensic_lock.json','DFIR_Timeline.csv','findings.json','iocs.json','investigator-notes.md')) {
        $p = Join-Path $root $fn
        if (Test-Path -LiteralPath $p) {
            Copy-Item -LiteralPath $p -Destination $stage -Force
            $h = (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash
            $hashes += [pscustomobject]@{ file = $fn; sha256 = $h; sizeBytes = (Get-Item -LiteralPath $p).Length }
        }
    }
    $casesSrc = Join-Path $root 'Cases'
    if (Test-Path -LiteralPath $casesSrc) {
        Copy-Item -LiteralPath $casesSrc -Destination (Join-Path $stage 'Cases') -Recurse -Force
    }
    $custody = [ordered]@{
        acquiredUtc = [DateTime]::UtcNow.ToString('o')
        host        = $env:COMPUTERNAME
        user        = $env:USERNAME
        toolVersion = '8.0.1'
        artifacts   = $hashes
    }
    [System.IO.File]::WriteAllText((Join-Path $stage 'artifact-hashes.json'), ($custody | ConvertTo-Json -Depth 6), $script:DFIRUtf8NoBom)
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    if (Test-Path -LiteralPath $bundlePath) { Remove-Item -LiteralPath $bundlePath -Force }
    [System.IO.Compression.ZipFile]::CreateFromDirectory($stage, $bundlePath)
    Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue
    $zipHash = (Get-FileHash -LiteralPath $bundlePath -Algorithm SHA256).Hash
    [System.IO.File]::WriteAllText(($bundlePath + '.sha256'), "$zipHash  $(Split-Path -Leaf $bundlePath)", $script:DFIRUtf8NoBom)
    return [pscustomobject]@{ OK=$true; path=$bundlePath; bundleSha256=$zipHash; artifactCount=$hashes.Count; Message="Exported DFIR Case Bundle ($($hashes.Count) artifacts, ZIP SHA-256: $zipHash)" }
}


# === v8.0 ENTERPRISE FORENSIC ENGINES (Raw NTFS, Prefetch/ShimCache, Memory RWX, Event Gaps, ETW) ===
function Get-DFIRFalsePositiveHashes {
    $fpPath = Join-Path (Get-WPDFIRRoot) 'falsepositive_hashes.json'
    if (Test-Path $fpPath) {
        try {
            $obj = Get-Content -LiteralPath $fpPath -Raw | ConvertFrom-Json
            if ($obj -and $obj.hashes) { return @($obj.hashes) }
        } catch {}
    }
    return @()
}

function Test-DFIRPathExcluded {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { return $true }
    if ($Path.StartsWith('\\')) { return $true }
    if ($Path -match '(?i)\\(OneDrive|Dropbox|Google Drive|iCloudDrive)\\') { return $true }
    return $false
}

function Get-DFIRNtfsUsnAndAds {
    param([int]$MaxUsn = 80, [int]$MaxAds = 40)
    $usn = @()
    $ads = @()
    try {
        if ('WinPulse.Core.WinPulseForensics' -as [type]) {
            $usn = @([WinPulse.Core.WinPulseForensics]::ReadUsnJournalRecent('C', $MaxUsn))
            $tempDir = [System.IO.Path]::GetTempPath()
            $pubDir = 'C:\Users\Public'
            $ads += @([WinPulse.Core.WinPulseForensics]::ScanAlternateDataStreams($tempDir, $MaxAds))
            if (Test-Path $pubDir) {
                $ads += @([WinPulse.Core.WinPulseForensics]::ScanAlternateDataStreams($pubDir, $MaxAds))
            }
        }
    } catch {}
    return [pscustomobject]@{
        UsnEntries = $usn
        AdsEntries = $ads
        UsnCount   = @($usn | Where-Object { -not $_.Error }).Count
        AdsCount   = $ads.Count
    }
}

function Get-DFIRPrefetchAndShimCache {
    param([int]$MaxPrefetch = 40)
    $pf = @()
    $shim = @()
    try {
        if ('WinPulse.Core.WinPulseForensics' -as [type]) {
            $pf = @([WinPulse.Core.WinPulseForensics]::ParsePrefetchDirectory($MaxPrefetch))
        }
    } catch {}
    try {
        $regPath = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\AppCompatCache'
        if (Test-Path $regPath) {
            $raw = (Get-ItemProperty -Path $regPath -Name 'AppCompatCache' -ErrorAction SilentlyContinue).AppCompatCache
            if ($raw -and $raw.Length -gt 64) {
                $txt = [System.Text.Encoding]::Unicode.GetString($raw)
                $matches = [regex]::Matches($txt, '[A-Za-z]:\\[^\x00\r\n]{4,180}\.(?:exe|dll|ps1|bat|cmd|scr)')
                $seen = @{}
                foreach ($m in $matches) {
                    $p = $m.Value
                    if (-not $seen.ContainsKey($p)) {
                        $seen[$p] = $true
                        $shim += [pscustomobject]@{ Path = $p; Source = 'AppCompatCache' }
                        if ($shim.Count -ge 60) { break }
                    }
                }
            }
        }
    } catch {}
    return [pscustomobject]@{
        Prefetch      = $pf
        ShimCache     = $shim
        PrefetchCount = $pf.Count
        ShimCount     = $shim.Count
    }
}

function Get-DFIRMemoryAnomalies {
    $items = @()
    try {
        if ('WinPulse.Core.WinPulseForensics' -as [type]) {
            $items = @([WinPulse.Core.WinPulseForensics]::ScanProcessMemoryAnomalies())
        }
    } catch {}
    return [pscustomobject]@{
        Anomalies = $items
        Count     = $items.Count
    }
}

function Get-DFIREventGapsAndCorrelation {
    $cleared = @()
    $gaps = @()
    $corr = @()
    foreach ($logName in @('Security', 'System')) {
        try {
            $evts = @(Get-WinEvent -FilterHashtable @{ LogName = $logName } -MaxEvents 120 -ErrorAction SilentlyContinue)
            $prevId = $null
            foreach ($e in $evts) {
                if ($e.Id -in @(1102, 104)) {
                    $cleared += [pscustomobject]@{ Log = $logName; EventId = $e.Id; Time = $e.TimeCreated.ToString('o'); RecordId = $e.RecordId }
                }
                if ($null -ne $prevId -and ($prevId - $e.RecordId) -gt 1) {
                    $gaps += [pscustomobject]@{ Log = $logName; FromId = $e.RecordId; ToId = $prevId; Missing = ($prevId - $e.RecordId - 1) }
                }
                $prevId = $e.RecordId
            }
            $susp = @($evts | Where-Object { $_.Id -in @(7045, 4625, 4720, 4732) })
            if ($susp.Count -ge 2) {
                $corr += [pscustomobject]@{
                    Log = $logName
                    ClusterCount = $susp.Count
                    EventIds = (($susp | Select-Object -ExpandProperty Id -Unique) -join ',')
                    WindowStart = ($susp[-1].TimeCreated.ToString('o'))
                    WindowEnd   = ($susp[0].TimeCreated.ToString('o'))
                }
            }
        } catch {}
    }
    return [pscustomobject]@{
        ClearedEvents = $cleared
        SequenceGaps  = $gaps
        Correlations  = $corr
        GapCount      = ($cleared.Count + $gaps.Count)
    }
}

function Get-DFIREtwSessions {
    try {
        if ('WinPulse.Core.WinPulseForensics' -as [type]) {
            return [WinPulse.Core.WinPulseForensics]::GetLiveEtwTelemetrySnapshot()
        }
    } catch {}
    return [pscustomobject]@{ ActiveTraceSessions = 0; QueryStatus = -1; TimestampUtc = [DateTime]::UtcNow.ToString('o') }
}


# === v8.1 RFC 3227 VOLATILE TRIAGE, USERASSIST/USBSTOR & TIMELINE CSV ===
function ConvertFrom-ROT13 {
    param([string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return '' }
    $sb = New-Object System.Text.StringBuilder($Text.Length)
    foreach ($ch in $Text.ToCharArray()) {
        $c = [int]$ch
        if ($c -ge 65 -and $c -le 90) { $c = (($c - 65 + 13) % 26) + 65 }
        elseif ($c -ge 97 -and $c -le 122) { $c = (($c - 97 + 13) % 26) + 97 }
        [void]$sb.Append([char]$c)
    }
    return $sb.ToString()
}

function Get-DFIRVolatileNetworkAndUsers {
    $dns = @()
    $arp = @()
    $users = @()
    $wildListen = @()
    try {
        if (Get-Command Get-DnsClientCache -ErrorAction SilentlyContinue) {
            $dns = @(Get-DnsClientCache -ErrorAction SilentlyContinue | Select-Object -First 80 Entry, Name, Data, Type, TimeToLive)
        }
    } catch {}
    try {
        if (Get-Command Get-NetNeighbor -ErrorAction SilentlyContinue) {
            $arp = @(Get-NetNeighbor -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.State -ne 'Unreachable' } | Select-Object -First 60 IPAddress, LinkLayerAddress, State, InterfaceAlias)
        }
    } catch {}
    try {
        $qu = & quser 2>$null
        if ($qu) { $users = @($qu | Select-Object -Skip 1) }
    } catch {}
    if ($users.Count -eq 0) { $users = @("$env:USERDOMAIN\$env:USERNAME (Current)") }
    try {
        if (Get-Command Get-NetTCPConnection -ErrorAction SilentlyContinue) {
            $listeners = @(Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Where-Object { $_.LocalAddress -in @('0.0.0.0', '::') })
            foreach ($l in $listeners) {
                $pPath = ''; $pName = ''; $pHash = ''
                try {
                    $proc = Get-Process -Id $l.OwningProcess -ErrorAction SilentlyContinue
                    if ($proc) {
                        $pName = $proc.ProcessName
                        $pPath = $proc.Path
                        if ($pPath -and (Test-Path -LiteralPath $pPath)) {
                            $pHash = (Get-FileHash -LiteralPath $pPath -Algorithm SHA256 -ErrorAction SilentlyContinue).Hash
                        }
                    }
                } catch {}
                $wildListen += [pscustomobject]@{
                    LocalAddress = $l.LocalAddress
                    LocalPort    = $l.LocalPort
                    Pid          = $l.OwningProcess
                    ProcessName  = $pName
                    Path         = $pPath
                    Sha256       = $pHash
                    WildcardFlag = $true
                }
            }
        }
    } catch {}
    return [pscustomobject]@{
        CapturedUtc      = [DateTime]::UtcNow.ToString('o')
        DnsCache         = $dns
        ArpNeighbors     = $arp
        LoggedOnUsers    = $users
        WildcardListeners = $wildListen
    }
}

function Get-DFIRUserAssistAndUsb {
    $uaItems = @()
    $usbItems = @()
    try {
        $uaBase = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\UserAssist'
        if (Test-Path $uaBase) {
            foreach ($guidKey in (Get-ChildItem -Path $uaBase -ErrorAction SilentlyContinue)) {
                $cntKey = Join-Path $guidKey.PSPath 'Count'
                if (Test-Path $cntKey) {
                    $props = (Get-ItemProperty -Path $cntKey -ErrorAction SilentlyContinue).PSObject.Properties | Where-Object { $_.Name -notmatch '^PS' }
                    foreach ($p in $props) {
                        $decoded = ConvertFrom-ROT13 -Text $p.Name
                        if ($decoded -match '\.(exe|lnk|msi|bat|ps1)' -or $decoded -match '\\') {
                            $runCnt = 0
                            if ($p.Value -is [byte[]] -and $p.Value.Length -ge 8) {
                                $runCnt = [BitConverter]::ToInt32($p.Value, 4)
                            }
                            $uaItems += [pscustomobject]@{ Program = $decoded; RunCount = $runCnt }
                            if ($uaItems.Count -ge 80) { break }
                        }
                    }
                }
                if ($uaItems.Count -ge 80) { break }
            }
        }
    } catch {}
    try {
        $usbBase = 'HKLM:\SYSTEM\CurrentControlSet\Enum\USBSTOR'
        if (Test-Path $usbBase) {
            foreach ($dev in (Get-ChildItem -Path $usbBase -ErrorAction SilentlyContinue)) {
                foreach ($inst in (Get-ChildItem -Path $dev.PSPath -ErrorAction SilentlyContinue)) {
                    $p = Get-ItemProperty -Path $inst.PSPath -ErrorAction SilentlyContinue
                    $usbItems += [pscustomobject]@{
                        DeviceClass  = $dev.PSChildName
                        Serial       = $inst.PSChildName
                        FriendlyName = [string]$p.FriendlyName
                        Mfg          = [string]$p.Mfg
                    }
                }
            }
        }
    } catch {}
    return [pscustomobject]@{
        UserAssist = $uaItems
        UsbHistory = $usbItems
    }
}

function Export-WPDFIRTimelineCsv {
    $root = Get-WPDFIRRoot
    $eventsFile = Join-Path $root 'events.jsonl'
    $rows = New-Object System.Collections.Generic.List[string]
    $rows.Add('TimeGenerated,Source,EventId,Computer,User,Severity,Payload,Sha256,Path')
    if (Test-Path -LiteralPath $eventsFile) {
        foreach ($ln in (Get-Content -LiteralPath $eventsFile -Encoding UTF8 | Where-Object { $_ })) {
            try {
                $o = $ln | ConvertFrom-Json
                $ts = ([string]$o.timestampUtc) -replace ',', ' '
                $eng = ([string]$o.engine) -replace ',', ' '
                $tit = ([string]$o.title) -replace '[,"\r\n]', ' '
                $sev = ([string]$o.severity) -replace ',', ' '
                $det = ([string]$o.details) -replace '[,"\r\n]', ' '
                $sha = ([string]$o.sha256) -replace ',', ' '
                $pth = ([string]$o.path) -replace '[,"\r\n]', ' '
                $rows.Add("$ts,$eng,$tit,$env:COMPUTERNAME,$env:USERNAME,$sev,$det,$sha,$pth")
            } catch {}
        }
    }
    $csvText = ($rows -join "`r`n")
    $csvPath = Join-Path $root 'DFIR_Timeline.csv'
    [System.IO.File]::WriteAllText($csvPath, $csvText, $script:DFIRUtf8NoBom)
    return [pscustomobject]@{ OK = $true; Path = $csvPath; Csv = $csvText; RowCount = ($rows.Count - 1) }
}


# === v8.2 FINDINGS, MITRE ATT&CK, CANCEL, IOC MATCHER & CASE NOTES ===
function Get-DFIRMitreTagAndStatus {
    param([string]$Engine, [string]$Title, [string]$Severity)
    $tags = @()
    $t = "$Engine $Title"
    if ($t -match '(?i)hollow|rwx|inject')        { $tags += 'T1055.012' }
    if ($t -match '(?i)lolbin|certutil|mshta|regsvr32|rundll32') { $tags += 'T1218' }
    if ($t -match '(?i)run|startup|winlogon')    { $tags += 'T1547.001' }
    if ($t -match '(?i)task|schtask')           { $tags += 'T1053.005' }
    if ($t -match '(?i)wmi|subscription')        { $tags += 'T1546.003' }
    if ($t -match '(?i)service|7045')            { $tags += 'T1543.003' }
    if ($t -match '(?i)1102|104|gap|clear')      { $tags += 'T1070.001' }
    if ($t -match '(?i)ads|stream')              { $tags += 'T1564.004' }
    if ($t -match '(?i)masquerad|svchost|lsass') { $tags += 'T1036.005' }
    if ($t -match '(?i)listener|0\.0\.0\.0')     { $tags += 'T1049' }
    $st = if ($Severity -in @('critical', 'high')) { 'review_required' } elseif ($Severity -eq 'medium') { 'suspicious' } else { 'collected' }
    return [pscustomobject]@{ MitreTags = $tags; Status = $st }
}

function Request-WPDFIRCancelScan {
    $flag = Join-Path (Get-WPDFIRRoot) 'cancel.flag'
    [System.IO.File]::WriteAllText($flag, [DateTime]::UtcNow.ToString('o'), $script:DFIRUtf8NoBom)
    return [pscustomobject]@{ OK = $true; Message = 'DFIR scan cancellation requested.' }
}

function Test-WPDFIRCancelRequested {
    $flag = Join-Path (Get-WPDFIRRoot) 'cancel.flag'
    return (Test-Path -LiteralPath $flag)
}

function Get-WPDFIRIocs {
    $p = Join-Path (Get-WPDFIRRoot) 'iocs.json'
    if (Test-Path -LiteralPath $p) {
        try { return (Get-Content -LiteralPath $p -Raw -Encoding UTF8 | ConvertFrom-Json) } catch {}
    }
    return [pscustomobject]@{ hashes=@(); paths=@(); ips=@(); strings=@() }
}

function Set-WPDFIRIocs {
    param($IocObj)
    $p = Join-Path (Get-WPDFIRRoot) 'iocs.json'
    [System.IO.File]::WriteAllText($p, ($IocObj | ConvertTo-Json -Depth 5), $script:DFIRUtf8NoBom)
    return [pscustomobject]@{ OK = $true; Message = 'Saved local IOC list.' }
}

function Get-WPDFIRCaseNotes {
    $p = Join-Path (Get-WPDFIRRoot) 'investigator-notes.md'
    if (Test-Path -LiteralPath $p) { return [pscustomobject]@{ OK = $true; Notes = (Get-Content -LiteralPath $p -Raw -Encoding UTF8) } }
    return [pscustomobject]@{ OK = $true; Notes = '' }
}

function Set-WPDFIRCaseNotes {
    param([string]$Notes)
    $p = Join-Path (Get-WPDFIRRoot) 'investigator-notes.md'
    [System.IO.File]::WriteAllText($p, [string]$Notes, $script:DFIRUtf8NoBom)
    return [pscustomobject]@{ OK = $true; Message = 'Investigator notes saved.' }
}

function Build-WPDFIRFindingsAndCase {
    param([string]$EventsPath, [string]$CaseDir, [string]$CaseId, [string]$Profile, [string[]]$Skipped)
    $root = Get-WPDFIRRoot
    $findings = @()
    $iocs = Get-WPDFIRIocs
    $iocHashes = @($iocs.hashes | Where-Object { $_ } | ForEach-Object { $_.ToLowerInvariant() })
    $iocPaths  = @($iocs.paths | Where-Object { $_ })
    $iocStrs   = @($iocs.strings | Where-Object { $_ })

    if (Test-Path -LiteralPath $EventsPath) {
        foreach ($ln in (Get-Content -LiteralPath $EventsPath -Encoding UTF8 | Where-Object { $_ })) {
            try {
                $o = $ln | ConvertFrom-Json
                $meta = Get-DFIRMitreTagAndStatus -Engine ([string]$o.engine) -Title ([string]$o.title) -Severity ([string]$o.severity)
                $matchedIoc = $false
                if ($o.sha256 -and ($iocHashes -contains ([string]$o.sha256).ToLowerInvariant())) { $matchedIoc = $true }
                foreach ($ip in $iocPaths) { if ($o.path -and $o.path -like "*$ip*") { $matchedIoc = $true } }
                foreach ($st in $iocStrs)  { if ("$($o.title) $($o.details) $($o.path)" -match [regex]::Escape($st)) { $matchedIoc = $true } }
                if ($matchedIoc -or $o.severity -in @('critical', 'high', 'medium')) {
                    $findings += [pscustomobject]@{
                        timestampUtc = $o.timestampUtc
                        engine       = $o.engine
                        title        = $o.title
                        severity     = if ($matchedIoc) { 'critical' } else { $o.severity }
                        status       = if ($matchedIoc) { 'review_required' } else { $meta.Status }
                        mitreTags    = if ($matchedIoc) { @($meta.MitreTags + 'IOC-Match') } else { $meta.MitreTags }
                        sha256       = $o.sha256
                        path         = $o.path
                    }
                }
            } catch {}
        }
    }
    $fJson = ($findings | ConvertTo-Json -Depth 6)
    if ([string]::IsNullOrWhiteSpace($fJson)) { $fJson = '[]' }
    [System.IO.File]::WriteAllText((Join-Path $root 'findings.json'), $fJson, $script:DFIRUtf8NoBom)
    if ($CaseDir -and (Test-Path -LiteralPath $CaseDir)) {
        [System.IO.File]::WriteAllText((Join-Path $CaseDir 'findings.json'), $fJson, $script:DFIRUtf8NoBom)
        $caseMeta = [ordered]@{
            caseId       = $CaseId
            examiner     = $env:USERNAME
            host         = $env:COMPUTERNAME
            profile      = $Profile
            completedUtc = [DateTime]::UtcNow.ToString('o')
            toolVersion  = '8.2.0'
            findingCount = $findings.Count
            skipped      = @($Skipped)
        }
        [System.IO.File]::WriteAllText((Join-Path $CaseDir 'case.json'), ($caseMeta | ConvertTo-Json -Depth 5), $script:DFIRUtf8NoBom)
    }
    return $findings
}
