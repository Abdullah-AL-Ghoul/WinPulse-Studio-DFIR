const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..');
const html = fs.readFileSync(path.join(root, 'ui', 'index.html'), 'utf8');
const js   = fs.readFileSync(path.join(root, 'ui', 'app.js'), 'utf8');
const core = fs.readFileSync(path.join(root, 'core', 'WinPulseCore.cs'), 'utf8');
const wrk  = fs.readFileSync(path.join(root, 'core', 'WinPulseWorker.ps1'), 'utf8');
const backend = core + '\n' + wrk;

// 1. Zero-XSS check: NO inline on*= event attributes in HTML or JS templates
const inlineEventRx = /\bon(?:click|change|input|submit|keydown|keyup|mouseover|load|error)\s*=/gi;
const htmlInlineEvents = html.match(inlineEventRx) || [];
const jsInlineEvents   = js.match(inlineEventRx) || [];

// 2. Zero inline <script> blocks in index.html (only external src="/app.js")
const inlineScripts = [...html.matchAll(/<script(?![^>]*\bsrc=)[^>]*>/gi)].map(m => m[0]);

// 3. Hubs & Subtabs check
const hubs = [...html.matchAll(/data-hub="([^"]+)"/g)].map(m => m[1]);
const missingHubs = [...new Set(hubs)].filter(h => !html.includes(`id="hub-${h}"`));

const subtabs = [...html.matchAll(/data-subtab="([^"]+)"/g)].map(m => m[1]);
const missingSubtabs = [...new Set(subtabs)].filter(s => !html.includes(`id="${s}"`));

// 4. Static DOM IDs referenced in app.js
const idMatches = [
  ...[...js.matchAll(/\$\('([a-zA-Z0-9_\-]+)'\)/g)].map(m => m[1]),
  ...[...js.matchAll(/(?:setText|setHtml|renderLoadingBox|renderSparkline)\('([a-zA-Z0-9_\-]+)'/g)].map(m => m[1])
];
const uniqIds = [...new Set(idMatches)];
const missingIds = uniqIds.filter(id => !html.includes(`id="${id}"`) && !js.includes(`id="${id}"`));

// 5. All data-i18n and data-i18n-placeholder keys exist in app.js I18N dictionary
const i18nKeys = [
  ...[...html.matchAll(/data-i18n="([^"]+)"/g)].map(m => m[1]),
  ...[...html.matchAll(/data-i18n-placeholder="([^"]+)"/g)].map(m => m[1])
];
const uniqI18n = [...new Set(i18nKeys)];
const missingI18n = uniqI18n.filter(k => !new RegExp(`\\b${k}\\s*:`).test(js));

// 6. All /api/* routes referenced in app.js exist in C# Core or PS Worker
const routes = [
  ...[...js.matchAll(/api(?:Get|Post)\('(\/api\/[^']+)'/g)].map(m => m[1]),
  ...[...js.matchAll(/:\s*'(\/api\/[^']+)'/g)].map(m => m[1])
];
const uniqRoutes = [...new Set(routes)];
const missingRoutes = uniqRoutes.filter(r => !backend.includes(r));

const report = {
  zeroXssHtmlInlineEvents: htmlInlineEvents.length,
  zeroXssJsInlineEvents: jsInlineEvents.length,
  zeroInlineScriptTags: inlineScripts.length,
  checkedHubs: [...new Set(hubs)].length,
  missingHubs,
  checkedSubtabs: [...new Set(subtabs)].length,
  missingSubtabs,
  checkedIds: uniqIds.length,
  missingIds,
  checkedI18nKeys: uniqI18n.length,
  missingI18n,
  checkedRoutes: uniqRoutes.length,
  missingRoutes
};

console.log(JSON.stringify(report, null, 2));
if (
  htmlInlineEvents.length || jsInlineEvents.length || inlineScripts.length ||
  missingHubs.length || missingSubtabs.length || missingIds.length ||
  missingI18n.length || missingRoutes.length
) {
  process.exit(1);
}
process.exit(0);
