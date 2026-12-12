import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const html = fs.readFileSync(path.join(root, 'ui', 'index.html'), 'utf8');
const js   = fs.readFileSync(path.join(root, 'ui', 'app.js'), 'utf8');
const sov  = fs.readFileSync(path.join(root, 'lib', 'SovereignEngine.ps1'), 'utf8');
const apps = fs.readFileSync(path.join(root, 'lib', 'AppsAndStartup.ps1'), 'utf8');
const twk  = fs.readFileSync(path.join(root, 'lib', 'TweaksCatalog.ps1'), 'utf8');
const wrk  = fs.readFileSync(path.join(root, 'core', 'WinPulseWorker.ps1'), 'utf8');

function sliceSection(id) {
  const start = html.indexOf(`<section id="${id}"`);
  assert.ok(start !== -1, `Missing section ${id}`);
  const end = html.indexOf('</section>', start);
  assert.ok(end !== -1, `Missing closing </section> for ${id}`);
  return html.slice(start, end + 10);
}

const perfHtml = sliceSection('hub-performance');
const storHtml = sliceSection('hub-storage');

test('Part 2 has all 7 subtabs (3 performance + 4 storage)', () => {
  for (const sub of ['perf-cpu', 'perf-ram', 'perf-boot', 'stor-smart', 'stor-clean', 'stor-space', 'stor-repair']) {
    assert.ok(html.includes(`id="${sub}"`), `Missing subtab ${sub}`);
    assert.ok(html.includes(`data-subtab="${sub}"`), `Missing subtab button ${sub}`);
  }
});

test('Every data-action in hub-performance & hub-storage is handled in app.js', () => {
  const actions = new Set([
    ...Array.from(perfHtml.matchAll(/data-action="([^"]+)"/g), (m) => m[1]),
    ...Array.from(storHtml.matchAll(/data-action="([^"]+)"/g), (m) => m[1])
  ]);
  assert.ok(actions.size >= 16, `Expected >=16 Part 2 actions, got ${actions.size}`);
  for (const a of actions) {
    assert.ok(js.includes(`case '${a}':`), `Missing app.js handler for data-action="${a}"`);
  }
});

test('Every data-qa quick action in Part 2 exists in TweaksCatalog.ps1', () => {
  const qas = new Set([
    ...Array.from(perfHtml.matchAll(/data-qa="([^"]+)"/g), (m) => m[1]),
    ...Array.from(storHtml.matchAll(/data-qa="([^"]+)"/g), (m) => m[1])
  ]);
  assert.ok(qas.size >= 12, `Expected >=12 Part 2 quick actions, got ${qas.size}`);
  for (const q of qas) {
    assert.ok(twk.includes(`'${q}'`) || twk.includes(`"${q}"`), `Missing quick action '${q}' in TweaksCatalog.ps1`);
  }
});

test('Pagefile UI enforces safe minimum (>= 1024 MB) and provides Auto-Calc', () => {
  assert.ok(perfHtml.includes('id="pf-min"') && perfHtml.includes('min="1024"'), 'pf-min must enforce >= 1024 MB');
  assert.ok(perfHtml.includes('id="pf-max"') && perfHtml.includes('min="1024"'), 'pf-max must enforce >= 1024 MB');
  assert.ok(perfHtml.includes('data-action="calc-pagefile"'), 'calc-pagefile button missing');
});

test('WinSxS cleanup strictly forbids /ResetBase (Win11 24H2/25H2 LCU safety)', () => {
  assert.ok(!/dism\.exe[^\r\n]*\/ResetBase/i.test(sov), 'SovereignEngine.ps1 must NEVER execute /ResetBase');
  assert.ok(!/dism\.exe[^\r\n]*\/ResetBase/i.test(apps), 'AppsAndStartup.ps1 must NEVER execute /ResetBase');
  assert.ok(sov.includes('/AnalyzeComponentStore'), 'SovereignEngine.ps1 must support AnalyzeComponentStore');
  assert.ok(sov.includes('/StartComponentCleanup'), 'SovereignEngine.ps1 must support StartComponentCleanup');
});

test('Invoke-WPWinSxSAction enforces DFIR Forensic Lock on mutating actions', () => {
  const fnStart = sov.indexOf('function Invoke-WPWinSxSAction');
  assert.ok(fnStart !== -1, 'Invoke-WPWinSxSAction missing');
  const fnBody = sov.slice(fnStart, fnStart + 800);
  assert.ok(fnBody.includes('Test-WPDFIRForensicLock'), 'Invoke-WPWinSxSAction must check Test-WPDFIRForensicLock');
});

test('Maintenance tools include DISM CheckHealth, ScanHealth, RestoreHealth, SFC, CHKDSK', () => {
  for (const t of ['sfc', 'dism_check', 'dism_scan', 'dism', 'chkdsk']) {
    assert.ok(storHtml.includes(`data-tool="${t}"`), `Missing maint-tool button for ${t}`);
    assert.ok(apps.includes(`'${t}'`), `Missing tool '${t}' in AppsAndStartup.ps1`);
  }
});

test('Part 2 search & filter controls exist and are wired in app.js', () => {
  for (const id of ['cpu-tweak-filter', 'ram-tweak-filter', 'boot-search-input', 'stor-tweak-filter', 'space-size-filter']) {
    assert.ok(html.includes(`id="${id}"`), `Missing filter control ${id}`);
  }
  assert.ok(js.includes("case 'filter-tweak-cat':"), 'Missing filter-tweak-cat handler');
  assert.ok(js.includes("case 'filter-boot':"), 'Missing filter-boot handler');
  assert.ok(js.includes("case 'filter-space-size':"), 'Missing filter-space-size handler');
});

test('Part 2 backend API routes are present in WinPulseWorker.ps1', () => {
  const routes = [
    '/api/ram/standby-purge',
    '/api/bench/disk',
    '/api/cleanup/run',
    '/api/maintenance/launch',
    '/api/sovereign/winsxs/clean'
  ];
  for (const r of routes) {
    assert.ok(wrk.includes(r), `Missing route ${r} in WinPulseWorker.ps1`);
  }
});

test('Part 2 new i18n keys exist in both Arabic and English dictionaries', () => {
  for (const k of ['btnPfCalc', 'btnExportSmart', 'btnSelectAll', 'btnWinSxSAnalyze', 'phSearch']) {
    const matches = js.match(new RegExp(`\\b${k}\\s*:`, 'g')) || [];
    assert.ok(matches.length >= 2, `i18n key ${k} must appear in both ar and en`);
  }
});

test('Part 2 v9.4 new API routes exist in both WinPulseWorker.ps1 and app.js', () => {
  for (const route of ['/api/perf/memory-telemetry', '/api/perf/mmagent', '/api/storage/winsxs-inflight', '/api/storage/trim-now']) {
    assert.ok(wrk.includes(route), `Missing ${route} in WinPulseWorker.ps1`);
    assert.ok(js.includes(route), `Missing ${route} in ui/app.js`);
  }
});

test('Set-WPMMAgentState and Invoke-WPStorageTrimNow enforce DFIR Forensic Lock and DryRun', () => {
  for (const fn of ['Set-WPMMAgentState', 'Invoke-WPStorageTrimNow']) {
    const start = sov.indexOf(`function ${fn}`);
    assert.ok(start !== -1, `Missing ${fn} in SovereignEngine.ps1`);
    const body = sov.slice(start, start + 2500);
    assert.ok(body.includes('Test-WPDFIRForensicLock'), `${fn} must check Test-WPDFIRForensicLock`);
    assert.ok(body.includes('if ($DryRun)'), `${fn} must support -DryRun`);
  }
});

test('Invoke-WPStorageTrimNow blocks HDD drives before running Optimize-Volume', () => {
  const start = sov.indexOf('function Invoke-WPStorageTrimNow');
  assert.ok(start !== -1);
  const body = sov.slice(start, start + 1400);
  assert.ok(body.includes("MediaType -eq 'HDD'"), 'Must detect HDD MediaType');
  assert.ok(body.includes('if ($isHdd)'), 'Must block ReTrim on HDD');
  assert.ok(body.includes('Optimize-Volume -DriveLetter $dl -ReTrim'), 'Must run Optimize-Volume -ReTrim for SSD/NVMe');
});

test('Get-WPWinSxSInFlightStatus inspects Temp\\InFlight and PendingDeletes', () => {
  const start = sov.indexOf('function Get-WPWinSxSInFlightStatus');
  assert.ok(start !== -1);
  const body = sov.slice(start, start + 1000);
  assert.ok(body.includes('Temp\\InFlight'), 'Must inspect WinSxS Temp\\InFlight');
  assert.ok(body.includes('Temp\\PendingDeletes'), 'Must inspect PendingDeletes');
  assert.ok(body.includes('LeakDetected'), 'Must return LeakDetected flag');
});

test('Get-WPMemoryDeepTelemetry reads MMAgent, CommitLimit, and PageFileUsage', () => {
  const start = sov.indexOf('function Get-WPMemoryDeepTelemetry');
  assert.ok(start !== -1);
  const body = sov.slice(start, start + 2500);
  assert.ok(body.includes('Get-MMAgent'), 'Must query Get-MMAgent');
  assert.ok(body.includes('Win32_PageFileUsage'), 'Must query Win32_PageFileUsage');
  assert.ok(body.includes('CommitLimitMB'), 'Must calculate CommitLimitMB');
});

test('Part 2 v9.4 i18n keys exist in both Arabic and English dictionaries', () => {
  for (const k of ['ramDeepTitle', 'btnCheckMemDeep', 'btnToggleMc', 'btnExportBoot', 'btnTrimNow', 'btnInFlightCheck', 'btnExportCsv', 'btnCopyRepair']) {
    const matches = js.match(new RegExp(`\\b${k}\\s*:`, 'g')) || [];
    assert.ok(matches.length >= 2, `i18n key ${k} must appear in both ar and en`);
  }
});
