#Requires -Version 5.1
<#
.SYNOPSIS
    WinPulse Studio v7.0 Sovereign Edition — Native C# Core HTTP/Telemetry Host Launcher.
    Compiles & hosts core\WinPulseCore.cs in-process (exact same engine embedded in WinPulseStudio.exe)
    paired with dual Win32-Job-Object-bound persistent PowerShell 5.1 workers (core\WinPulseWorker.ps1).
#>
[CmdletBinding()]
param(
    [int]$Port = 0,
    [switch]$DryRun,
    [switch]$NoBrowser,
    [string]$TokenFile = '',
    [string]$VaultDir = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
try {
    [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
    $OutputEncoding = [System.Text.Encoding]::UTF8
} catch { }

$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$verPath    = Join-Path $scriptRoot 'version.json'
$version    = '7.0.0'
if (Test-Path -LiteralPath $verPath) {
    try { $version = (Get-Content -LiteralPath $verPath -Raw -Encoding UTF8 | ConvertFrom-Json).Version } catch { }
}

$coreCs = Join-Path $scriptRoot 'core\WinPulseCore.cs'
if (-not ('WinPulseStudio.WinPulseCoreHost' -as [type])) {
    Add-Type -Path $coreCs -ReferencedAssemblies @('System.dll', 'System.Core.dll', 'System.Web.Extensions.dll') -ErrorAction Stop
}

$resolvedVault = if ($VaultDir) { $VaultDir } else { Join-Path $scriptRoot 'Vault' }
$coreHost = New-Object WinPulseStudio.WinPulseCoreHost($scriptRoot, $resolvedVault, $Port, [bool]$DryRun, $version)

try {
    $coreHost.Start()
    $url = $coreHost.Url
    $tok = $coreHost.SessionToken
    $launchUrl = $coreHost.CreateLaunchUrl()

    if ($TokenFile) {
        $meta = [PSCustomObject]@{
            Port      = $coreHost.Port
            Url       = $url
            LaunchUrl = $launchUrl
            Token     = $tok
            PID       = $PID
            Version   = $version
        } | ConvertTo-Json -Compress
        [System.IO.File]::WriteAllText($TokenFile, $meta, (New-Object System.Text.UTF8Encoding($false)))
    }

    Write-Host ''
    Write-Host "  ================================================================" -ForegroundColor Cyan
    Write-Host "   WinPulse Studio v$version (Sovereign C# Core + Worker Pool)" -ForegroundColor White
    Write-Host "   URL     : $url" -ForegroundColor Green
    Write-Host "   Launch  : $launchUrl" -ForegroundColor Green
    Write-Host "   Mode    : $(if($DryRun){'DRY-RUN SANDBOX'}elseif($coreHost.IsAdministrator){'LIVE EXPERT (ADMIN)'}else{'LIMITED (NON-ADMIN)'})" -ForegroundColor Yellow
    Write-Host "   Vault   : $resolvedVault" -ForegroundColor DarkGray
    Write-Host "   Security: Strict Host/Origin + one-time nonce + HttpOnly cookie + CSP + JobObject" -ForegroundColor DarkCyan
    Write-Host "  ================================================================" -ForegroundColor Cyan

    if (-not $NoBrowser) {
        $isAdmin = $false
        try {
            $wp = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
            $isAdmin = $wp.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
        } catch { }
        if ($isAdmin) {
            # Never open a browser from this elevated PowerShell. Explorer handoff is not
            # guaranteed to preserve medium integrity, so the URL must be opened manually.
            Write-Host '[SECURITY] Elevated server: browser auto-open disabled. Open the Launch URL above in a normal browser.' -ForegroundColor Yellow
        } else {
            $browsers = @(
                (Join-Path ${env:ProgramFiles(x86)} 'Microsoft\Edge\Application\msedge.exe'),
                (Join-Path $env:ProgramFiles 'Microsoft\Edge\Application\msedge.exe'),
                (Join-Path $env:ProgramFiles 'Google\Chrome\Application\chrome.exe'),
                (Join-Path ${env:ProgramFiles(x86)} 'Google\Chrome\Application\chrome.exe')
            ) | Where-Object { $_ -and (Test-Path -LiteralPath $_) }
            if ($browsers.Count -gt 0) {
                Start-Process -FilePath $browsers[0] -ArgumentList "--app=$launchUrl --window-size=1440,920"
            } else {
                Start-Process $launchUrl
            }
        }
    }

    while ($coreHost.IsRunning) {
        Start-Sleep -Milliseconds 250
    }
} finally {
    try { $coreHost.Stop() } catch { }
    try { $coreHost.Dispose() } catch { }
    if ($TokenFile -and (Test-Path -LiteralPath $TokenFile)) {
        Remove-Item -LiteralPath $TokenFile -Force -ErrorAction SilentlyContinue
    }
}
