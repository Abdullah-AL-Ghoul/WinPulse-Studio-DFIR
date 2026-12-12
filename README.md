# WinPulse Studio v8.2.0 — Windows Optimization & Endpoint Forensic Triage Platform

WinPulse Studio is a dual-purpose **Windows System Optimization & Endpoint Forensic Triage** platform powered by an embedded `.NET Framework` C# native core (`WinPulseCore.cs`), a `PowerShell 5.1` worker pool, and a hardened local web command center (Zero `.NET 8 SDK` required).

## Architecture & Security Controls
- **Zero-Dependency Native Core (`core/WinPulseCore.cs`)**: Compiled on Windows using built-in `csc.exe` with P/Invoke modules (`WinPulseForensics`) for raw NTFS `$UsnJrnl` reading, Alternate Data Streams (`FindFirstStreamW`), `Prefetch` MAM decompression, `MEM_PRIVATE + RWX` memory anomaly inspection, Restart Manager file lock handle probing, and ETW active trace session enumeration.
- **Hardened Local HTTP Server**: Loopback-only binding (`127.0.0.1`), `Host` header validation (DNS Rebinding protection), one-time cryptographic `Nonce`, `HttpOnly` + `SameSite=Strict` session cookies, strict Content-Security-Policy (Zero inline `<script>` / Zero `on*=` XSS), and Windows Job Objects for child process lifecycle control.
- **Forensic Lock (`Test-WPDFIRForensicLock`)**: Read-only investigation guard enforced across junk cleanup, shader cache cleaning, declarative tweak presets, and weekly SSD `ReTrim` maintenance (`Run-WeeklyMaintenance.ps1`).
- **Evidence Integrity & Triage**: Per-artifact `SHA-256` custody manifest (`artifact-hashes.json`), DPAPI quarantine vault, multi-case history diffing (`engine|title|sha256|path`), and exact service/task state rollback.

## Quick Start (Windows 10 / 11)
1. Extract the release archive and unblock scripts in an **Administrator** PowerShell terminal:
   ```powershell
   Get-ChildItem -Recurse | Unblock-File
   ```
2. Run the automated verification suite:
   ```powershell
   .\tests\WinPulse.Tests.ps1
   node .\tests\Audit-Integrity.js
   ```
3. Launch the platform:
   ```powershell
   .\Launch-WinPulse.bat
   # Or build standalone WinPulseStudio.exe:
   .\Build-WinPulseExe.ps1
   ```

## What Gets Collected in Each DFIR Profile
| Profile | Volatile (Processes, DNS, ARP, Listeners) | Persistence (Run, Tasks, WMI, COM, LNK) | Deep C# Engines (USN, ADS, Prefetch, Memory RWX) |
| :--- | :--- | :--- | :--- |
| **Quick** | Yes (Processes + Signatures + Wildcard Ports) | Run Keys + Services | No |
| **Standard** | Full RFC 3227 Volatile + Hashes | Full Persistence Matrix | On-demand / Bundle Export |
| **Deep** | Full RFC 3227 + Optional Full Command Lines | Full Persistence + Event Correlation | Full Case Bundle + Per-Artifact & ZIP SHA-256 |
