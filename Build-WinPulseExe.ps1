#Requires -Version 5.1
<#
.SYNOPSIS
    Builds the single-file portable WinPulseStudio.exe v7.0 Sovereign Edition:
      - Native C# Core HTTP/Telemetry Engine (core\WinPulseCore.cs) + Tray Launcher (launcher\WinPulseLauncher.cs)
      - Dynamically resolves csc.exe (works on any drive letter / OS build)
      - Stamps Version + SHA-256 PayloadHash into generated BuildMeta.cs (prevents stale extraction cache!)
      - Embeds PerMonitorV2 DPI manifest (launcher\app.manifest), AssemblyInfo metadata, and WinPulsePayload.zip
#>
[CmdletBinding()]
param(
    [switch]$SkipSign,
    [switch]$Sign
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$root      = Split-Path -Parent $MyInvocation.MyCommand.Path
$coreCs    = Join-Path $root 'core\WinPulseCore.cs'
$launchCs  = Join-Path $root 'launcher\WinPulseLauncher.cs'
$manifest  = Join-Path $root 'launcher\app.manifest'
$verFile   = Join-Path $root 'version.json'
$outExe    = Join-Path $root 'WinPulseStudio.exe'

# Dynamic csc.exe discovery via .NET RuntimeEnvironment
$fwDir   = [System.Runtime.InteropServices.RuntimeEnvironment]::GetRuntimeDirectory()
$cscPath = Join-Path $fwDir 'csc.exe'
if (-not (Test-Path -LiteralPath $cscPath)) {
    $cscPath = Join-Path $env:SystemRoot 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
}
if (-not (Test-Path -LiteralPath $cscPath)) { throw "C# compiler not found at $cscPath" }

$verObj  = Get-Content -LiteralPath $verFile -Raw -Encoding UTF8 | ConvertFrom-Json
$appVer  = [string]$verObj.Version
$asmVer  = if ($appVer -match '^\d+\.\d+\.\d+$') { "$appVer.0" } else { '7.0.0.0' }

$stageDir = Join-Path $env:TEMP ("wp_stage_" + [guid]::NewGuid().ToString().Substring(0, 8))
$zipPath  = Join-Path $env:TEMP ("wp_payload_" + [guid]::NewGuid().ToString().Substring(0, 8) + '.zip')
$metaCs   = Join-Path $env:TEMP ("wp_meta_" + [guid]::NewGuid().ToString().Substring(0, 8) + '.cs')
# Compile into TEMP first: csc creates Win32-resource temp files next to /out,
# and some sandboxes deny that inside the repository even in workspace-write mode.
$buildOut = Join-Path $env:TEMP ("wp_exe_" + [guid]::NewGuid().ToString().Substring(0, 8) + '.exe')
New-Item -ItemType Directory -Path $stageDir -Force | Out-Null

try {
    # 1. Explicit allowlist staging for WinPulsePayload.zip
    Copy-Item -LiteralPath (Join-Path $root 'Start-WinPulseServer.ps1') -Destination $stageDir -Force
    Copy-Item -LiteralPath $verFile                                     -Destination $stageDir -Force
    Copy-Item -LiteralPath (Join-Path $root 'core')                     -Destination (Join-Path $stageDir 'core') -Recurse -Force
    Copy-Item -LiteralPath (Join-Path $root 'lib')                      -Destination (Join-Path $stageDir 'lib')  -Recurse -Force
    Copy-Item -LiteralPath (Join-Path $root 'ui')                       -Destination (Join-Path $stageDir 'ui')   -Recurse -Force

    # 2. Build a per-file SHA-256 manifest and embed it in BuildMeta.cs.
    # The launcher verifies every extracted payload file before starting the elevated core.
    $manifestLines = New-Object System.Collections.Generic.List[string]
    $stageFull = [System.IO.Path]::GetFullPath($stageDir).TrimEnd('\') + '\'
    Get-ChildItem -LiteralPath $stageDir -Recurse -File | Sort-Object FullName | ForEach-Object {
        $rel = $_.FullName.Substring($stageFull.Length).Replace('\', '/')
        $fileHash = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
        $manifestLines.Add("$fileHash  $rel")
    }
    $manifestText = ($manifestLines -join "`n")
    $manifestB64 = [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($manifestText))

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [System.IO.Compression.ZipFile]::CreateFromDirectory($stageDir, $zipPath, [System.IO.Compression.CompressionLevel]::Optimal, $false)

    $hashFull = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()
    $hash8    = $hashFull.Substring(0, 8)

    # 2. Generate BuildMeta.cs with Assembly metadata + versioned PayloadHash
    $metaCode = @"
using System.Reflection;
[assembly: AssemblyTitle("WinPulse Studio")]
[assembly: AssemblyDescription("WinPulse Studio v$appVer Sovereign Edition — Offline Windows Optimizer & Diagnostics")]
[assembly: AssemblyProduct("WinPulse Studio")]
[assembly: AssemblyCompany("WinPulse Open Engineering")]
[assembly: AssemblyVersion("$asmVer")]
[assembly: AssemblyFileVersion("$asmVer")]

namespace WinPulseStudio
{
    internal static class BuildMeta
    {
        public const string AppVersion = "$appVer";
        public const string PayloadHash8 = "$hash8";
        public const string PayloadSha256 = "$hashFull";
        public const string PayloadManifestB64 = "$manifestB64";
    }
}
"@
    [System.IO.File]::WriteAllText($metaCs, $metaCode, (New-Object System.Text.UTF8Encoding($false)))

    # 3. Compile Native C# Core + Tray Launcher into single portable EXE
    $cscArgs = @(
        '/nologo',
        '/target:winexe',
        '/optimize+',
        '/platform:anycpu',
        '/r:System.dll',
        '/r:System.Core.dll',
        '/r:System.Web.Extensions.dll',
        '/r:System.Drawing.dll',
        '/r:System.Windows.Forms.dll',
        '/r:System.IO.Compression.dll',
        '/r:System.IO.Compression.FileSystem.dll',
        "/win32manifest:$manifest",
        "/resource:$zipPath,WinPulsePayload.zip",
        "/out:$buildOut",
        $coreCs,
        $launchCs,
        $metaCs
    )
    $out = & $cscPath @cscArgs 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw "csc.exe failed ($LASTEXITCODE): $($out -join "`n")"
    }
    Copy-Item -LiteralPath $buildOut -Destination $outExe -Force
    $szKB = [math]::Round((Get-Item -LiteralPath $outExe).Length / 1KB, 1)
    Write-Host "[OK] Built single-file WinPulseStudio.exe v$appVer ($szKB KB, payload=$hash8) with Native C# Core!" -ForegroundColor Green

    # 4. Optional Authenticode signing. A personal/portable build stays unsigned:
    # never create a self-signed certificate and present it as trusted.
    if ($Sign -and -not $SkipSign) {
        try {
            $cert = Get-ChildItem -Path 'Cert:\CurrentUser\My' -CodeSigningCert -ErrorAction SilentlyContinue |
                Where-Object { $_.Subject -like '*WinPulse Studio*' } | Select-Object -First 1
            if (-not $cert) {
                Write-Host "[WARN] No existing WinPulse code-signing certificate found; build remains unsigned." -ForegroundColor Yellow
            } else {
                $sig = Set-AuthenticodeSignature -FilePath $outExe -Certificate $cert -HashAlgorithm SHA256 -ErrorAction Stop
                $certDir = Join-Path $root 'certs'
                if (-not (Test-Path -LiteralPath $certDir)) { New-Item -ItemType Directory -Path $certDir -Force | Out-Null }
                $cerFile = Join-Path $certDir 'WinPulseStudio.cer'
                Export-Certificate -Cert $cert -FilePath $cerFile -Force | Out-Null
                Write-Host "[OK] Signed WinPulseStudio.exe (Status=$($sig.Status), Thumbprint=$($cert.Thumbprint))" -ForegroundColor Green
            }
        } catch {
            Write-Host "[WARN] Authenticode signing skipped in this environment: $($_.Exception.Message)" -ForegroundColor Yellow
        }
    } else {
        Write-Host "[INFO] Unsigned portable build (personal edition). Use -Sign with an existing certificate to sign." -ForegroundColor Yellow
    }
} finally {
    if (Test-Path -LiteralPath $stageDir) { Remove-Item -LiteralPath $stageDir -Recurse -Force -ErrorAction SilentlyContinue }
    if (Test-Path -LiteralPath $zipPath)  { Remove-Item -LiteralPath $zipPath  -Force -ErrorAction SilentlyContinue }
    if (Test-Path -LiteralPath $metaCs)   { Remove-Item -LiteralPath $metaCs   -Force -ErrorAction SilentlyContinue }
    if (Test-Path -LiteralPath $buildOut) { Remove-Item -LiteralPath $buildOut -Force -ErrorAction SilentlyContinue }
}
