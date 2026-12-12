
## v9.1 native engines

`src-v9/WinPulse.Engine` now owns Vault, Forensic Lock, verified tweaks with journal undo, measurement deltas, hardware tiers, recommendation scoring, and DFIR case export. The catalog is `src-v9/catalog/`. Run `dotnet run --project src-v9/WinPulse.Engine -- --self-test` on Windows. The contract suite is `node --test tests/v9-engine-contract.test.mjs`.

# WinPulse Studio v9.0.0 — Windows Optimization & Endpoint Forensic Triage Platform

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

## v9.0 NextGen Architecture (`src-v9/`)
- **`WinPulse.Shell` (.NET 8 WPF + WebView2)**: Medium-Integrity desktop host mapping `ui/` via `https://winpulse.local/` and communicating over `WebView2 HostObject` (`winpulseBridge`) without exposing HTTP tokens in HTML.
- **`WinPulse.Engine` (.NET 8 Native Core)**: Elevated worker communicating over ACL-protected `NamedPipeServerStream` (`WinPulseStudio_v9_IPC`), implementing `TweakEngine`, `MeasurementEngine` (Event ID `100` boot duration + RAM), `HardwareProfileEngine`, and `VaultEngine`.
- **Dual-Build GitHub Actions**: Automatically compiles both the Zero-SDK portable `WinPulseStudio.exe` and the `.NET 8 Self-Contained` WPF + WebView2 package in the cloud.
