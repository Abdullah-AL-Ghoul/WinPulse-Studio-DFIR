#Requires -Version 5.1
<#
.SYNOPSIS
    WinPulse Studio v7.0 — Elevated Silent Weekly Maintenance Runner.
    Safely cleans temp caches and runs SSD TRIM only (skips battery/HDD defrag).
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'

$libDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$root   = Split-Path -Parent $libDir

. (Join-Path $libDir 'SystemTelemetry.ps1')
. (Join-Path $libDir 'SafetyVault.ps1')
. (Join-Path $libDir 'AppsAndStartup.ps1')
$dfirLib = Join-Path $libDir 'DeepCleanDFIR.ps1'
if (Test-Path -LiteralPath $dfirLib) { . $dfirLib }
if ((Get-Command Test-WPDFIRForensicLock -ErrorAction SilentlyContinue) -and [bool](Test-WPDFIRForensicLock)) {
    Write-Output 'Weekly maintenance aborted: DFIR Forensic Lock is active (preserving volatile & unallocated disk evidence).'
    exit 0
}

Initialize-WPSafetyVault -BaseDir $root
$cleanRes = Invoke-WPJunkCleanup -Ids @('user_temp','win_temp','wer_reports','do_cache')
$optNote = 'Skipped'
try {
    $hw = Get-WPStaticHardwareProfile
    if ($hw.Traits.IsSSD) {
        Optimize-Volume -DriveLetter ($env:SystemDrive.TrimEnd(':')) -ReTrim -ErrorAction Stop | Out-Null
        $optNote = 'SSD ReTrim OK'
    }
} catch {
    $optNote = "Optimize skipped: $($_.Exception.Message)"
}
[void](Add-WPJournalEntry -Kind 'Automation' -Target 'WeeklyMaintenance' -Action 'SilentRun' -BeforeValue '' -AfterValue "Freed=$($cleanRes.FreedMB)MB | $optNote" -Status $(if($cleanRes.OK){'OK'}else{'Warn'}) -Verified $true)
