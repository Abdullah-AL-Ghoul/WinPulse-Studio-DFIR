#Requires -Version 5.1
<#
.SYNOPSIS
    WinPulse Studio v7.0 — Hardened Apps, Startup (incl. UWP StartupTask & RunOnce),
    Safe Bloat Cleaner, Junction-Safe Junk Cleaner & Elevated Maintenance Runner.
#>

Set-StrictMode -Version Latest

function Get-WPApprovedState {
    param([string]$RegPath, [string]$Name)
    try {
        if (-not (Test-Path -LiteralPath $RegPath -ErrorAction SilentlyContinue)) { return $true }
        $b = (Get-ItemProperty -LiteralPath $RegPath -Name $Name -ErrorAction Stop).$Name
        if ($b -and $b.Length -ge 1) { return (($b[0] % 2) -eq 0) }
    } catch { }
    return $true
}

function Get-WPStartupAndTasks {
    param([switch]$StartupOnly)
    $startup = @()
    $regSources = @(
        @{ Path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run';             Approved='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run';   Scope='HKLM-Run' },
        @{ Path='HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; Approved='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32'; Scope='HKLM-Run32' },
        @{ Path='HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run';             Approved='HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run';   Scope='HKCU-Run' },
        @{ Path='HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce';         Approved=''; Scope='HKCU-RunOnce' }
    )
    foreach ($src in $regSources) {
        if (-not (Test-Path -LiteralPath $src.Path -ErrorAction SilentlyContinue)) { continue }
        try {
            $props = Get-ItemProperty -LiteralPath $src.Path -ErrorAction Stop
            foreach ($p in $props.PSObject.Properties) {
                if ($p.Name -in @('PSPath','PSParentPath','PSChildName','PSDrive','PSProvider')) { continue }
                $startup += [PSCustomObject]@{
                    Name         = $p.Name
                    Command      = "$($p.Value)"
                    Source       = $src.Scope
                    ApprovedPath = $src.Approved
                    Enabled      = if ($src.Approved) { Get-WPApprovedState $src.Approved $p.Name } else { $true }
                }
            }
        } catch { }
    }

    $folders = @(
        @{ Path=[Environment]::GetFolderPath('Startup');       Approved='HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'; Scope='User-Folder' },
        @{ Path=[Environment]::GetFolderPath('CommonStartup'); Approved='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'; Scope='AllUsers-Folder' }
    )
    foreach ($fs in $folders) {
        if (-not $fs.Path -or -not (Test-Path -LiteralPath $fs.Path -ErrorAction SilentlyContinue)) { continue }
        foreach ($fi in @(Get-ChildItem -LiteralPath $fs.Path -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'desktop.ini' })) {
            $startup += [PSCustomObject]@{
                Name         = $fi.Name
                Command      = $fi.FullName
                Source       = $fs.Scope
                ApprovedPath = $fs.Approved
                Enabled      = (Get-WPApprovedState $fs.Approved $fi.Name)
            }
        }
    }

    # Modern UWP/MSIX StartupTask entries (Teams, PowerToys, Phone Link, Terminal, Copilot)
    $uwpRoot = 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\SystemAppData'
    if (Test-Path -LiteralPath $uwpRoot -ErrorAction SilentlyContinue) {
        try {
            foreach ($pkg in @(Get-ChildItem -LiteralPath $uwpRoot -ErrorAction SilentlyContinue)) {
                foreach ($tk in @(Get-ChildItem -LiteralPath $pkg.PSPath -ErrorAction SilentlyContinue)) {
                    $stVal = Get-WPRegValue $tk.PSPath 'State' $null
                    if ($null -ne $stVal) {
                        $startup += [PSCustomObject]@{
                            Name         = "$($pkg.PSChildName.Split('_')[0]) :: $($tk.PSChildName)"
                            Command      = "$($pkg.PSChildName)\$($tk.PSChildName)"
                            Source       = 'UWP-StartupTask'
                            ApprovedPath = $tk.PSPath
                            Enabled      = ([int]$stVal -in @(2, 4))
                        }
                    }
                }
            }
        } catch { }
    }

    $tasks = @()
    if (-not $StartupOnly) {
        # Safe telemetry task watch list (excludes Autochk & DiskDiagnostic so disk health checks stay intact!)
        $msWatch = 'Customer Experience|Application Experience|Feedback|Maps|Speech|Windows Error Reporting|Consolidator|UsbCeip|ProgramDataUpdater'
        try {
            foreach ($t in @(Get-ScheduledTask -ErrorAction Stop)) {
                $isMs = ($t.TaskPath -like '\Microsoft\*')
                if ($isMs -and -not ($t.TaskPath -match $msWatch -or $t.TaskName -match $msWatch)) { continue }
                $act = ''
                if ($t.Actions -and $t.Actions.Count -gt 0) {
                    $a0 = $t.Actions[0]
                    if ($a0.PSObject.Properties['Execute']) {
                        $arg = if ($a0.PSObject.Properties['Arguments']) { "$($a0.Arguments)" } else { '' }
                        $act = "$($a0.Execute) $arg".Trim()
                    } else {
                        $act = '[COM Handler]'
                    }
                }
                $tasks += [PSCustomObject]@{
                    TaskName    = $t.TaskName
                    TaskPath    = $t.TaskPath
                    State       = "$($t.State)"
                    Enabled     = ($t.State -ne 'Disabled')
                    IsTelemetry = $isMs
                    Action      = $act
                }
            }
        } catch { }
    }

    return [PSCustomObject]@{
        StartupItems   = $startup
        ScheduledTasks = @($tasks | Sort-Object -Property IsTelemetry, TaskName | Select-Object -First 120)
    }
}

function Set-WPStartupItemState {
    param([string]$Source, [string]$Name, [bool]$Enable, [switch]$DryRun)
    $map = @{
        'HKLM-Run'        = @{ Approved='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run';           Origin='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run' }
        'HKLM-Run32'      = @{ Approved='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32';         Origin='HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run' }
        'HKCU-Run'        = @{ Approved='HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run';           Origin='HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run' }
        'User-Folder'     = @{ Approved='HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'; Origin=[Environment]::GetFolderPath('Startup') }
        'AllUsers-Folder' = @{ Approved='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'; Origin=[Environment]::GetFolderPath('CommonStartup') }
    }
    if (-not $map.ContainsKey($Source)) { return [PSCustomObject]@{ OK = $false; Message = "Unsupported startup source: $Source" } }
    if ([string]::IsNullOrWhiteSpace($Name) -or $Name.Contains('..') -or $Name.Contains('\')) {
        return [PSCustomObject]@{ OK = $false; Message = "Invalid startup item name." }
    }

    # Verify item actually exists in source Run key/folder (prevents writing orphan StartupApproved entries!)
    $orig = $map[$Source].Origin
    $exists = $false
    if ($Source -like '*-Folder') {
        $exists = (Test-Path -LiteralPath (Join-Path $orig $Name) -PathType Leaf -ErrorAction SilentlyContinue)
    } else {
        $exists = ($null -ne (Get-WPRegValue $orig $Name $null))
    }
    if (-not $exists -and -not $DryRun) {
        return [PSCustomObject]@{ OK = $false; Message = "Startup item '$Name' not found in $Source." }
    }

    Ensure-WPAutoBaseline -DryRun:$DryRun
    $regPath = $map[$Source].Approved
    $prevEnabled = Get-WPApprovedState $regPath $Name
    $undo = [PSCustomObject]@{
        Kind = 'Registry'
        Items = @([PSCustomObject]@{ Path = $regPath; Name = $Name; Existed = $true; Type = 'Binary'; Value = $(if($prevEnabled){[byte[]](2,0,0,0,0,0,0,0,0,0,0,0)}else{[byte[]](3,0,0,0,0,0,0,0,0,0,0,0)}) })
    }
    if ($DryRun) {
        [void](Add-WPJournalEntry -Kind 'Startup' -Target $Name -Action "Enable=$Enable" -BeforeValue "$prevEnabled" -AfterValue "DryRun:$Enable" -Status 'DryRun' -UndoPayload $undo)
        return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would set Startup '$Name' Enabled=$Enable" }
    }
    try {
        if (-not (Test-Path -LiteralPath $regPath)) { New-Item -Path $regPath -Force | Out-Null }
        $bytes = if ($Enable) { [byte[]](2,0,0,0,0,0,0,0,0,0,0,0) } else { [byte[]](3,0,0,0,0,0,0,0,0,0,0,0) }
        New-ItemProperty -LiteralPath $regPath -Name $Name -Value $bytes -PropertyType Binary -Force -ErrorAction Stop | Out-Null
        [void](Add-WPJournalEntry -Kind 'Startup' -Target $Name -Action "Enable=$Enable" -BeforeValue "$prevEnabled" -AfterValue "$Enable" -Status 'OK' -UndoPayload $undo)
        return [PSCustomObject]@{ OK = $true; Message = "Startup item '$Name' -> Enabled=$Enable" }
    } catch {
        return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message }
    }
}

function Set-WPScheduledTaskState {
    param([string]$TaskPath, [string]$TaskName, [bool]$Enable, [switch]$DryRun)
    # Protect critical Windows Defender, SystemRestore & Time tasks from accidental disabling
    $critTaskRx = '(?i)\\Windows Defender\\|\\SystemRestore\\|\\Time Synchronization\\|\\Autochk\\|\\DiskDiagnostic\\'
    if (-not $Enable -and ("$TaskPath$TaskName" -match $critTaskRx)) {
        return [PSCustomObject]@{ OK = $false; Blocked = $true; Message = "Safety Guard: Cannot disable critical Windows protection/diagnostic task '$TaskName'." }
    }
    Ensure-WPAutoBaseline -DryRun:$DryRun
    $undo = [PSCustomObject]@{ Kind = 'ScheduledTask'; TaskPath = $TaskPath; TaskName = $TaskName; WasEnabled = (-not $Enable) }
    if ($DryRun) {
        [void](Add-WPJournalEntry -Kind 'Task' -Target $TaskName -Action "Enable=$Enable" -BeforeValue '' -AfterValue "DryRun:$Enable" -Status 'DryRun' -UndoPayload $undo)
        return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would set Task '$TaskName' Enabled=$Enable" }
    }
    try {
        if ($Enable) { Enable-ScheduledTask -TaskPath $TaskPath -TaskName $TaskName -ErrorAction Stop | Out-Null }
        else { Disable-ScheduledTask -TaskPath $TaskPath -TaskName $TaskName -ErrorAction Stop | Out-Null }
        [void](Add-WPJournalEntry -Kind 'Task' -Target $TaskName -Action "Enable=$Enable" -BeforeValue '' -AfterValue "$Enable" -Status 'OK' -UndoPayload $undo)
        return [PSCustomObject]@{ OK = $true; Message = "Task '$TaskName' -> Enabled=$Enable" }
    } catch {
        return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message }
    }
}

function Get-WPProtectedUwpRegex {
    return '(?i)(WindowsStore|StorePurchaseApp|DesktopAppInstaller|VCLibs|NET\.Native|UI\.Xaml|WindowsAppRuntime|WindowsCalculator|Windows\.Photos|ScreenSketch|WindowsNotepad|SecHealthUI|XboxIdentityProvider|GamingServices|AAD\.BrokerPlugin|StartMenuExperienceHost|ShellExperienceHost|WindowsTerminal)'
}

function Get-WPAppsInventory {
    # Split SafeBloat (auto-cleanable ads/junk) vs Optional (never auto-nuked in 1-click clean!)
    $safeBloatRx = '(?i)(Clipchamp|BingNews|BingWeather|BingFinance|BingSports|MicrosoftSolitaireCollection|CandyCrush|FeedbackHub|GetHelp|Getstarted|MicrosoftOfficeHub|People|MixedReality|WildTangent|TikTok|Disney|LinkedIn|SkypeApp|PowerAutomateDesktop|Paint3D|3DViewer|McAfee|Norton|CCleaner|Driver Booster|HPJumpStart)'
    $protectedRx = Get-WPProtectedUwpRegex

    $uwp = @()
    try {
        foreach ($p in @(Get-AppxPackage -ErrorAction Stop | Where-Object { -not $_.IsFramework -and -not $_.NonRemovable })) {
            if ($p.Name -match $protectedRx) { continue }
            $uwp += [PSCustomObject]@{
                Id       = $p.Name
                FullName = $p.PackageFullName
                Version  = "$($p.Version)"
                Kind     = 'UWP'
                IsBloat  = ($p.Name -match $safeBloatRx)
            }
        }
    } catch { }

    $seen = @{}
    $win32 = @()
    foreach ($up in @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )) {
        foreach ($it in @(Get-ItemProperty -Path $up -ErrorAction SilentlyContinue)) {
            if (-not $it.PSObject.Properties['DisplayName']) { continue }
            if ($it.PSObject.Properties['ParentKeyName'] -and $it.ParentKeyName) { continue } # Skip minor patches/updates
            $dn = "$($it.DisplayName)".Trim()
            if (-not $dn -or $seen.ContainsKey($dn)) { continue }
            if ($it.PSObject.Properties['SystemComponent'] -and $it.SystemComponent -eq 1) { continue }
            $seen[$dn] = $true
            $sz = if ($it.PSObject.Properties['EstimatedSize'] -and $it.EstimatedSize) { [math]::Round(([int64]$it.EstimatedSize) / 1024, 1) } else { 0 }
            $win32 += [PSCustomObject]@{
                Id        = $dn
                Publisher = if ($it.PSObject.Properties['Publisher']) { "$($it.Publisher)".Trim() } else { '' }
                Version   = if ($it.PSObject.Properties['DisplayVersion']) { "$($it.DisplayVersion)".Trim() } else { '' }
                SizeMB    = $sz
                Kind      = 'Win32'
                IsBloat   = ($dn -match $safeBloatRx)
            }
        }
    }

    return [PSCustomObject]@{
        UWP   = @($uwp | Sort-Object @{ Expression = { if ($_.IsBloat) { 0 } else { 1 } } }, Id)
        Win32 = @($win32 | Sort-Object @{ Expression = { if ($_.IsBloat) { 0 } else { 1 } } }, @{ Expression = { -$_.SizeMB } } | Select-Object -First 250)
    }
}

function Split-WPCommandLineSafe {
    param([string]$CmdLine)
    $s = "$CmdLine".Trim()
    if (-not $s) { return $null }
    # Handle msiexec explicitly
    if ($s -match '(?i)^"?([^"]*msiexec(?:\.exe)?)"?\s+(.*)$') {
        return [PSCustomObject]@{ FilePath = (Join-Path $env:SystemRoot 'System32\msiexec.exe'); Arguments = ($Matches[2] -replace '/I', '/X') }
    }
    if ($s.StartsWith('"')) {
        $endQ = $s.IndexOf('"', 1)
        if ($endQ -gt 1) {
            return [PSCustomObject]@{ FilePath = $s.Substring(1, $endQ - 1); Arguments = $s.Substring($endQ + 1).Trim() }
        }
    }
    # Match first .exe token (even unquoted with spaces!)
    if ($s -match '(?i)^(.+?\.exe)(?:\s+(.*))?$') {
        return [PSCustomObject]@{ FilePath = $Matches[1].Trim(); Arguments = "$($Matches[2])".Trim() }
    }
    return $null
}

function Remove-WPAppItem {
    param([ValidateSet('UWP','Win32')][string]$Kind, [string]$Id, [switch]$DryRun)
    Ensure-WPAutoBaseline -DryRun:$DryRun
    if ($Kind -eq 'UWP') {
        # Security: strictly reject wildcards (*, ?) and enforce protected OS/Store/Xbox identity regex!
        if (-not $Id -or $Id -notmatch '^[A-Za-z0-9\.\-_]+$') {
            return [PSCustomObject]@{ OK = $false; Blocked = $true; Message = "Security Guard: Invalid UWP package ID '$Id' (wildcards forbidden)." }
        }
        if ($Id -match (Get-WPProtectedUwpRegex)) {
            return [PSCustomObject]@{ OK = $false; Blocked = $true; Message = "Safety Guard: '$Id' is a protected core Windows/Store component." }
        }
        if ($DryRun) {
            [void](Add-WPJournalEntry -Kind 'App' -Target $Id -Action 'RemoveUWP' -BeforeValue 'Installed' -AfterValue 'DryRun' -Status 'DryRun')
            return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would safely remove UWP app '$Id'" }
        }
        try {
            $pkgs = @(Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue | Where-Object { $_.Name -ceq $Id })
            if ($pkgs.Count -eq 0) { $pkgs = @(Get-AppxPackage -ErrorAction SilentlyContinue | Where-Object { $_.Name -ceq $Id }) }
            if ($pkgs.Count -eq 0) { return [PSCustomObject]@{ OK = $false; Message = "UWP package '$Id' not found." } }
            foreach ($p in $pkgs) { Remove-AppxPackage -Package $p.PackageFullName -AllUsers -ErrorAction Stop }
            Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -eq $Id } | ForEach-Object {
                Remove-AppxProvisionedPackage -Online -PackageName $_.PackageName -ErrorAction SilentlyContinue | Out-Null
            }
            [void](Add-WPJournalEntry -Kind 'App' -Target $Id -Action 'RemoveUWP' -BeforeValue 'Installed' -AfterValue 'Removed' -Status 'OK' -Verified $true)
            return [PSCustomObject]@{ OK = $true; Message = "Removed UWP package '$Id'." }
        } catch {
            return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message }
        }
    } else {
        if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would launch verified Win32 uninstaller for '$Id'" } }
        foreach ($up in @(
            'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
            'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
            'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
        )) {
            $match = Get-ItemProperty -Path $up -ErrorAction SilentlyContinue | Where-Object { $_.PSObject.Properties['DisplayName'] -and "$($_.DisplayName)".Trim() -eq $Id } | Select-Object -First 1
            if ($match) {
                $cmd = if ($match.PSObject.Properties['UninstallString'] -and $match.UninstallString) { "$($match.UninstallString)" }
                       elseif ($match.PSObject.Properties['QuietUninstallString'] -and $match.QuietUninstallString) { "$($match.QuietUninstallString)" } else { '' }
                $parsed = Split-WPCommandLineSafe -CmdLine $cmd
                if ($parsed -and (Test-Path -LiteralPath $parsed.FilePath -PathType Leaf -ErrorAction SilentlyContinue)) {
                    # Direct executable invocation — ZERO cmd.exe /c command injection!
                    if ($parsed.Arguments) { Start-Process -FilePath $parsed.FilePath -ArgumentList $parsed.Arguments -WindowStyle Normal }
                    else { Start-Process -FilePath $parsed.FilePath -WindowStyle Normal }
                    [void](Add-WPJournalEntry -Kind 'App' -Target $Id -Action 'LaunchUninstall' -BeforeValue 'Installed' -AfterValue 'Launched' -Status 'OK')
                    return [PSCustomObject]@{ OK = $true; Message = "Launched interactive uninstaller for '$Id'." }
                }
            }
        }
        return [PSCustomObject]@{ OK = $false; Message = "Safe uninstaller executable not found for '$Id'." }
    }
}

function Get-WPFolderBytes {
    param([string]$Path, [int]$MaxFiles = 12000)
    if (-not (Test-Path -LiteralPath $Path -ErrorAction SilentlyContinue)) {
        return [PSCustomObject]@{ Exists = $false; SizeMB = 0; Files = 0 }
    }
    $bytes = [int64]0; $cnt = 0
    try {
        $stack = New-Object System.Collections.Generic.Stack[string]
        $stack.Push($Path)
        while ($stack.Count -gt 0 -and $cnt -lt $MaxFiles) {
            $d = $stack.Pop()
            try {
                foreach ($f in [System.IO.Directory]::EnumerateFiles($d)) {
                    try {
                        $fi = New-Object System.IO.FileInfo($f)
                        if (([int]$fi.Attributes -band 0x1400) -eq 0) { $bytes += $fi.Length; $cnt++ }
                    } catch { }
                    if ($cnt -ge $MaxFiles) { break }
                }
                foreach ($s in [System.IO.Directory]::EnumerateDirectories($d)) {
                    try {
                        $di = New-Object System.IO.DirectoryInfo($s)
                        if (-not ($di.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) { $stack.Push($s) }
                    } catch { }
                }
            } catch { }
        }
    } catch { }
    return [PSCustomObject]@{ Exists = $true; SizeMB = [math]::Round($bytes / 1MB, 1); Files = $cnt }
}

function Remove-WPFolderContentsSafe {
    param([string]$RootPath, [int]$MinAgeMinutes = 0)
    # Junction-safe recursive file deleter with exact deleted-byte accounting!
    $freedBytes = [int64]0
    if (-not (Test-Path -LiteralPath $RootPath -ErrorAction SilentlyContinue)) { return $freedBytes }
    $cutoff = (Get-Date).AddMinutes(-$MinAgeMinutes)
    $dirsToPrune = New-Object System.Collections.Generic.Stack[string]
    $stack = New-Object System.Collections.Generic.Stack[string]
    $stack.Push($RootPath)
    while ($stack.Count -gt 0) {
        $cur = $stack.Pop()
        try {
            foreach ($f in [System.IO.Directory]::EnumerateFiles($cur)) {
                try {
                    $fi = New-Object System.IO.FileInfo($f)
                    if ($fi.Attributes -band [System.IO.FileAttributes]::ReparsePoint) { continue }
                    if ($MinAgeMinutes -gt 0 -and $fi.LastWriteTime -gt $cutoff) { continue }
                    $sz = $fi.Length
                    [System.IO.File]::Delete($f)
                    $freedBytes += $sz
                } catch { }
            }
            foreach ($sub in [System.IO.Directory]::EnumerateDirectories($cur)) {
                try {
                    $di = New-Object System.IO.DirectoryInfo($sub)
                    # NEVER recurse into NTFS junctions/symlinks!
                    if ($di.Attributes -band [System.IO.FileAttributes]::ReparsePoint) { continue }
                    $stack.Push($sub)
                    $dirsToPrune.Push($sub)
                } catch { }
            }
        } catch { }
    }
    while ($dirsToPrune.Count -gt 0) {
        $d = $dirsToPrune.Pop()
        try { [System.IO.Directory]::Delete($d, $false) } catch { }
    }
    return $freedBytes
}

function Get-WPJunkTargets {
    return @(
        @{ Id='user_temp';     LabelAr='ملفات المستخدم المؤقتة (%TEMP%)'; LabelEn='User Temp Files (%TEMP%)'; Path=$env:TEMP; SafeAuto=$true; MinAgeMin=60 },
        @{ Id='win_temp';      LabelAr='ملفات ويندوز المؤقتة (Windows\Temp)'; LabelEn='Windows Temp Folder'; Path=(Join-Path $env:SystemRoot 'Temp'); SafeAuto=$true; MinAgeMin=60 },
        @{ Id='wu_cache';      LabelAr='مخبأ تحديثات ويندوز (SoftwareDistribution)'; LabelEn='Windows Update Download Cache'; Path=(Join-Path $env:SystemRoot 'SoftwareDistribution\Download'); SafeAuto=$true; MinAgeMin=0 },
        @{ Id='wer_reports';   LabelAr='تقارير أخطاء ويندوز (WER)'; LabelEn='Windows Error Reports (WER)'; Path=(Join-Path $env:ProgramData 'Microsoft\Windows\WER'); SafeAuto=$true; MinAgeMin=0 },
        @{ Id='do_cache';      LabelAr='مخبأ Delivery Optimization'; LabelEn='Delivery Optimization Cache'; Path=(Join-Path $env:SystemRoot 'ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache'); SafeAuto=$true; MinAgeMin=0 },
        @{ Id='chrome_cache';  LabelAr='كاش متصفح Google Chrome'; LabelEn='Google Chrome Cache'; Path=(Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data\Default\Cache\Cache_Data'); SafeAuto=$false; MinAgeMin=0 },
        @{ Id='edge_cache';    LabelAr='كاش متصفح Microsoft Edge'; LabelEn='Microsoft Edge Cache'; Path=(Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\User Data\Default\Cache\Cache_Data'); SafeAuto=$false; MinAgeMin=0 }
    )
}

function Get-WPJunkAudit {
    $items = @()
    $totalMB = 0; $safeMB = 0
    foreach ($t in (Get-WPJunkTargets)) {
        $sz = Get-WPFolderBytes -Path $t.Path
        $totalMB += $sz.SizeMB
        if ($t.SafeAuto) { $safeMB += $sz.SizeMB }
        $items += [PSCustomObject]@{
            Id = $t.Id; LabelAr = $t.LabelAr; LabelEn = $t.LabelEn; Path = $t.Path; SizeMB = $sz.SizeMB; Files = $sz.Files; SafeAuto = $t.SafeAuto
        }
    }
    return [PSCustomObject]@{ TotalMB = [math]::Round($totalMB, 1); SafeTotalMB = [math]::Round($safeMB, 1); Items = $items }
}

function Invoke-WPJunkCleanup {
    param([string[]]$Ids, [switch]$DryRun)
    if (-not $DryRun -and (Get-Command Test-WPDFIRForensicLock -ErrorAction SilentlyContinue) -and (Test-WPDFIRForensicLock)) {
        return [PSCustomObject]@{ OK = $false; FreedMB = 0; Message = 'Blocked by DFIR Forensic Lock: release Forensic Lock before cleaning Temp/Prefetch.' }
    }
    $all = Get-WPJunkTargets
    $freedMB = 0
    $cleaned = @()
    foreach ($t in $all) {
        if ($Ids -and $Ids.Count -gt 0 -and ($Ids -notcontains $t.Id)) { continue }
        if ($DryRun) {
            $mb = (Get-WPFolderBytes -Path $t.Path).SizeMB
            $freedMB += $mb
            $cleaned += "$($t.Id): ${mb}MB"
            continue
        }
        $wasWuRun = $false; $wasBitsRun = $false
        if ($t.Id -eq 'wu_cache') {
            $wasWuRun   = ((Get-Service -Name 'wuauserv' -ErrorAction SilentlyContinue).Status -eq 'Running')
            $wasBitsRun = ((Get-Service -Name 'BITS'     -ErrorAction SilentlyContinue).Status -eq 'Running')
            Stop-Service -Name 'wuauserv','BITS' -Force -ErrorAction SilentlyContinue
        }
        $bytesFreed = Remove-WPFolderContentsSafe -RootPath $t.Path -MinAgeMinutes $t.MinAgeMin
        if ($t.Id -eq 'wu_cache') {
            if ($wasBitsRun) { Start-Service -Name 'BITS'     -ErrorAction SilentlyContinue }
            if ($wasWuRun)   { Start-Service -Name 'wuauserv' -ErrorAction SilentlyContinue }
        }
        $mb = [math]::Round($bytesFreed / 1MB, 1)
        $freedMB += $mb
        $cleaned += "$($t.Id): ${mb}MB"
    }
    [void](Add-WPJournalEntry -Kind 'Cleanup' -Target 'JunkCleaner' -Action 'Clean' -BeforeValue '' -AfterValue "Freed $([math]::Round($freedMB,1)) MB" -Status $(if ($DryRun) { 'DryRun' } else { 'OK' }))
    return [PSCustomObject]@{ OK = $true; FreedMB = [math]::Round($freedMB, 1); Message = "Freed $([math]::Round($freedMB,1)) MB across $($cleaned.Count) location(s) (junction-safe)." }
}

function Invoke-WPMaintenanceTool {
    param([ValidateSet('sfc','dism','dism_check','dism_scan','winsxs','chkdsk','defrag')][string]$Tool, [switch]$DryRun)
    $cmdMap = @{
        'sfc'        = 'sfc.exe /scannow'
        'dism'       = 'dism.exe /Online /Cleanup-Image /RestoreHealth'
        'dism_check' = 'dism.exe /Online /Cleanup-Image /CheckHealth'
        'dism_scan'  = 'dism.exe /Online /Cleanup-Image /ScanHealth'
        'winsxs' = 'dism.exe /Online /Cleanup-Image /StartComponentCleanup'
        'chkdsk' = "chkdsk.exe $env:SystemDrive /scan"
        'defrag' = "defrag.exe $env:SystemDrive /O /U"
    }
    $cmd = $cmdMap[$Tool]
    if ($DryRun) { return [PSCustomObject]@{ OK = $true; Message = "DryRun: Would open elevated console running: $cmd" } }
    try {
        $isAdm = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
        $p = @{ FilePath = 'cmd.exe'; ArgumentList = "/k title WinPulse Maintenance - $Tool && echo Running: $cmd && $cmd && echo. && echo DONE!"; WindowStyle = 'Normal' }
        if (-not $isAdm) { $p['Verb'] = 'RunAs' }
        Start-Process @p
        [void](Add-WPJournalEntry -Kind 'Maintenance' -Target $Tool -Action 'Launched' -BeforeValue '' -AfterValue $cmd -Status 'OK')
        return [PSCustomObject]@{ OK = $true; Message = "Launched '$cmd' in an elevated progress window." }
    } catch {
        return [PSCustomObject]@{ OK = $false; Message = $_.Exception.Message }
    }
}

function Invoke-WPMassBloatClean {
    param([switch]$DryRun)
    Ensure-WPAutoBaseline -DryRun:$DryRun
    $inv = Get-WPAppsInventory
    $targets = @($inv.UWP | Where-Object { $_.IsBloat })
    if ($targets.Count -eq 0) {
        return [PSCustomObject]@{ OK = $true; Removed = 0; Message = 'No safe-to-remove UWP bloatware detected — system is clean!' }
    }
    if ($DryRun) {
        [void](Add-WPJournalEntry -Kind 'Apps' -Target 'MassBloatClean' -Action 'DryRun' -BeforeValue '' -AfterValue "$($targets.Count) bloat apps" -Status 'DryRun')
        return [PSCustomObject]@{ OK = $true; Removed = $targets.Count; Message = "DryRun: Would safely remove $($targets.Count) ad/bloat UWP app(s) (Store/Xbox/Photos/Notes/OEM protected)." }
    }
    $ok = 0
    foreach ($t in $targets) {
        $r = Remove-WPAppItem -Kind 'UWP' -Id $t.Id -DryRun:$false
        if ($r.OK) { $ok++ }
    }
    return [PSCustomObject]@{ OK = $true; Removed = $ok; Message = "Safely removed $ok of $($targets.Count) UWP bloatware app(s)." }
}
