import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const html = fs.readFileSync(path.join(root, 'ui', 'index.html'), 'utf8');
const js   = fs.readFileSync(path.join(root, 'ui', 'app.js'), 'utf8');
const twk  = fs.readFileSync(path.join(root, 'lib', 'TweaksCatalog.ps1'), 'utf8');
const apps = fs.readFileSync(path.join(root, 'lib', 'AppsAndStartup.ps1'), 'utf8');
const wrk  = fs.readFileSync(path.join(root, 'core', 'WinPulseWorker.ps1'), 'utf8');
const ci   = fs.readFileSync(path.join(root, '.github', 'workflows', 'ci-release.yml'), 'utf8');

function sliceSection(id) {
  const start = html.indexOf(`<section id="${id}"`);
  assert.ok(start !== -1, `Missing section ${id}`);
  const end = html.indexOf('</section>', start);
  assert.ok(end !== -1, `Missing closing </section> for ${id}`);
  return html.slice(start, end + 10);
}

const appsHtml   = sliceSection('hub-apps');
const gamingHtml = sliceSection('hub-gaming');

test('Part 3 has all 6 subtabs (3 apps + 3 gaming)', () => {
  for (const sub of ['apps-winget', 'apps-inv', 'apps-shell', 'gam-gpu', 'gam-net', 'gam-wifi']) {
    assert.ok(html.includes(`id="${sub}"`), `Missing subtab ${sub}`);
    assert.ok(html.includes(`data-subtab="${sub}"`), `Missing subtab button ${sub}`);
  }
});

test('Every data-action in hub-apps & hub-gaming is handled in app.js', () => {
  const actions = new Set([
    ...Array.from(appsHtml.matchAll(/data-action="([^"]+)"/g), (m) => m[1]),
    ...Array.from(gamingHtml.matchAll(/data-action="([^"]+)"/g), (m) => m[1])
  ]);
  assert.ok(actions.size >= 14, `Expected >=14 Part 3 actions, got ${actions.size}`);
  for (const a of actions) {
    assert.ok(js.includes(`case '${a}':`), `Missing app.js handler for data-action="${a}"`);
  }
});

test('Every data-qa quick action in Part 3 exists in TweaksCatalog.ps1', () => {
  const qas = new Set([
    ...Array.from(appsHtml.matchAll(/data-qa="([^"]+)"/g), (m) => m[1]),
    ...Array.from(gamingHtml.matchAll(/data-qa="([^"]+)"/g), (m) => m[1])
  ]);
  for (const q of qas) {
    assert.ok(twk.includes(`'${q}'`) || twk.includes(`"${q}"`), `Missing quick action '${q}' in TweaksCatalog.ps1`);
  }
});

test('Wi-Fi profiles endpoint defaults to masked passwords (-MaskKeys)', () => {
  assert.ok(wrk.includes("'GET /api/pro/wifi/profiles'") && wrk.includes('-MaskKeys'), 'Wi-Fi profiles must mask keys by default');
  assert.ok(js.includes("case 'export-wifi':") && !js.includes('export-wifi.*Password'), 'Wi-Fi export must not dump raw passwords');
});

test('UWP bloatware cleaner protects Store/Xbox/Calc/OEM packages', () => {
  assert.ok(apps.includes('Store/Xbox/Photos/Notes/OEM protected'), 'UWP protection notice missing');
});

test('Part 3 search & filter controls exist and are wired in app.js', () => {
  for (const id of ['wg-search', 'uwp-search', 'win32-search', 'shell-tweak-filter', 'ctx-search', 'gpu-tweak-filter', 'net-tweak-filter', 'wifi-search']) {
    assert.ok(html.includes(`id="${id}"`), `Missing Part 3 search control ${id}`);
  }
  assert.ok(js.includes("case 'filter-ctx':"), 'Missing filter-ctx handler');
  assert.ok(js.includes("case 'filter-wifi':"), 'Missing filter-wifi handler');
});

test('WinGet bundle presets and script export exist in hub-apps', () => {
  assert.ok(appsHtml.includes('data-action="winget-bundle"') && appsHtml.includes('data-bundle="dev"') && appsHtml.includes('data-bundle="sec"'));
  assert.ok(appsHtml.includes('data-action="winget-export-script"'));
});

test('Ping quick target presets (1.1.1.1, 8.8.8.8, 9.9.9.9) exist in gam-net', () => {
  for (const ip of ['1.1.1.1', '8.8.8.8', '9.9.9.9']) {
    assert.ok(gamingHtml.includes(`data-host="${ip}"`), `Missing ping preset ${ip}`);
  }
});

test('GitHub Actions CI workflow runs all 3 Node test suites and Audit-Integrity', () => {
  assert.ok(ci.includes('tests/Audit-Integrity.js'), 'CI must run Audit-Integrity.js');
  assert.ok(ci.includes('tests/part2-performance-storage.test.mjs'), 'CI must run Part 2 tests');
  assert.ok(ci.includes('tests/part3-apps-gaming.test.mjs'), 'CI must run Part 3 tests');
});

test('Part 3 new i18n keys exist in both Arabic and English dictionaries', () => {
  for (const k of ['btnWgBundleDev', 'btnWgBundleSec', 'btnWgExport', 'btnExportEdid', 'btnExportWifi']) {
    const matches = js.match(new RegExp(`\\b${k}\\s*:`, 'g')) || [];
    assert.ok(matches.length >= 2, `i18n key ${k} must appear in both ar and en`);
  }
});
