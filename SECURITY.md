# Security Policy & Threat Model — WinPulse Studio

## Scope & Honest Boundaries
WinPulse Studio is a **Windows Optimization & Endpoint Forensic Triage** platform. It is designed for rapid live endpoint triage (volatile state, persistence, event log gaps, execution artifacts) and safe system optimization—not as a full-disk forensic imager or full RAM dump replacement for `KAPE` or `Velociraptor`.

## Implemented Security Controls
- **Local HTTP Isolation**: Binds strictly to `127.0.0.1` with `Host` header verification (DNS Rebinding protection) and `Origin` checks.
- **Authentication & Sessions**: 192-bit one-time launch `Nonce` exchanged for an `HttpOnly`, `SameSite=Strict` session cookie.
- **Zero-XSS Frontend**: Strict Content-Security-Policy (`script-src 'self'`), zero inline `<script>` tags, zero inline `on*=` handlers (verified by `tests/Audit-Integrity.js`).
- **Forensic Lock (`Test-WPDFIRForensicLock`)**: Read-only investigation guard enforced across junk cleanup, shader cache cleaning, tweak presets, and weekly SSD `ReTrim` maintenance.
- **Chain-of-Custody Manifest**: Per-artifact `SHA-256` hashing inside `artifact-hashes.json` when exporting case bundles.
