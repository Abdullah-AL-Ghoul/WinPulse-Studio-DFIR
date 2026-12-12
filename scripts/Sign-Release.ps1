#Requires -Version 5.1
param(
    [Parameter(Mandatory=$true)][string]$Thumbprint,
    [string]$TimestampServer = 'http://timestamp.digicert.com'
)
$cert = Get-ChildItem Cert:\CurrentUser\My\$Thumbprint, Cert:\LocalMachine\My\$Thumbprint -ErrorAction Stop | Select-Object -First 1
$targets = @()
if (Test-Path '.\WinPulseStudio.exe') { $targets += (Resolve-Path '.\WinPulseStudio.exe').Path }
$targets += (Get-ChildItem -Recurse -Filter '*.ps1').FullName
foreach ($f in $targets) {
    Set-AuthenticodeSignature -FilePath $f -Certificate $cert -TimestampServer $TimestampServer -HashAlgorithm SHA256 | Out-Null
}
Write-Output "Signed $($targets.Count) files with SHA-256 Authenticode signature."
