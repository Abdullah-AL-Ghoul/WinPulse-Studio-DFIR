#Requires -Version 5.1
<#
.SYNOPSIS
    WinPulse Studio v8.3.0 — Portable USB Offline Triage Collector Builder.
    Generates a standalone zero-dependency PowerShell + C# triage package for field responders.
#>
param(
    [string]$OutputDir = (Join-Path $PSScriptRoot 'dist\USB_Responder'),
    [ValidateSet('quick','standard','deep')][string]$Profile = 'standard'
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $OutputDir)) {
    New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
}
$libTarget = Join-Path $OutputDir 'lib'
New-Item -ItemType Directory -Path $libTarget -Force | Out-Null
Copy-Item (Join-Path $PSScriptRoot 'lib\DeepCleanDFIR.ps1') -Destination $libTarget -Force
Copy-Item (Join-Path $PSScriptRoot 'version.json') -Destination $OutputDir -Force

$runner = @"
#Requires -Version 5.1
`$ErrorActionPreference = 'Continue'
`$here = Split-Path -Parent `$MyInvocation.MyCommand.Path
. (Join-Path `$here 'lib\DeepCleanDFIR.ps1')
Write-Host '[WinPulse USB Responder] Activating Forensic Lock & collecting $Profile triage...' -ForegroundColor Cyan
`$null = Set-WPDFIRForensicLock -Locked `$true
`$res = Invoke-WPDFIRScan -Profile '$Profile'
`$zip = Export-WPDFIRBundleZip
Write-Host "[DONE] Bundle: `$(`$zip.path) | SHA-256: `$(`$zip.bundleSha256)" -ForegroundColor Green
"@
[System.IO.File]::WriteAllText((Join-Path $OutputDir 'Run-USBTriage.ps1'), $runner, (New-Object System.Text.UTF8Encoding($false)))
Write-Output ([pscustomobject]@{ OK = $true; OutputDir = $OutputDir; Profile = $Profile; Message = "Built USB Offline Triage Collector in $OutputDir" })
