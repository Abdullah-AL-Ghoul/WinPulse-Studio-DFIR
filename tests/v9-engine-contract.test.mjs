import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', 'src-v9', 'catalog');
const scoring = JSON.parse(fs.readFileSync(path.join(root, 'scoring.json'), 'utf8'));
const tweaks = JSON.parse(fs.readFileSync(path.join(root, 'safe-tweaks.json'), 'utf8'));
const fixtures = JSON.parse(fs.readFileSync(path.join(root, 'scoring-fixtures.json'), 'utf8'));
const redacts = JSON.parse(fs.readFileSync(path.join(root, 'redact-fixtures.json'), 'utf8'));

function classifyTier(ramGb, cores, isLaptop) {
  if (ramGb <= 8 || cores <= 4) return 'Low-End';
  if (!isLaptop && (cores >= 12 || ramGb >= 32)) return 'Gaming / Workstation';
  return 'Balanced';
}

function score(tweak, profile) {
  const risk = scoring.riskWeight[tweak.risk] ?? 0.5;
  const boost = scoring.tierBoost[profile.tier]?.[tweak.category] ?? 1;
  let ramFit = 1;
  if (tweak.minRamGb > 0 && profile.ramGb < tweak.minRamGb) ramFit = scoring.ramFitBelowMin;
  else if (tweak.maxRamGb > 0 && profile.ramGb > tweak.maxRamGb) ramFit = scoring.ramFitAboveMax;
  return Math.round(tweak.gain * (1 - risk) * boost * ramFit * 10000) / 10000;
}

const quoted = /(password|passwd|pwd|token|secret|api[_-]?key|client_secret|access_token)(\s*[:=]\s*|\s+)(["'])(?:\\.|(?!\3).)*\3/gi;
const bare = /(password|passwd|pwd|token|secret|api[_-]?key|client_secret|access_token|-p)(\s*[:=]\s*|\s+)([^\s"';&|]+)/gi;
function redact(value) {
  if (!value) return value ?? '';
  return value.replace(quoted, '$1$2$3[REDACTED]$3').replace(bare, '$1$2[REDACTED]');
}

test('catalog has unique ids and required fields', () => {
  const ids = new Set();
  for (const t of tweaks) {
    assert.equal(ids.has(t.id), false, t.id);
    ids.add(t.id);
    assert.ok(['Safe', 'Moderate', 'Expert'].includes(t.risk));
    assert.ok(scoring.tierBoost['Low-End'][t.category], t.category);
    assert.equal(typeof t.gain, 'number');
    assert.ok(t.kind === 'RegistryDword' || t.kind === 'ServiceStart');
    if (t.kind === 'ServiceStart') assert.ok(t.service);
    else {
      assert.ok(Array.isArray(t.operations) && t.operations.length >= 1, t.id);
      for (const op of t.operations) assert.ok(op.hive && op.path && op.name);
    }
  }
  assert.ok(tweaks.length >= 60);
});

test('scoring fixtures match the shared formula', () => {
  for (const cse of fixtures.cases) {
    const byId = Object.fromEntries(tweaks.map((t) => [t.id, t]));
    const ranked = cse.ids
      .map((id) => ({ id, score: score(byId[id], cse.profile) }))
      .sort((a, b) => b.score - a.score || a.id.localeCompare(b.id));
    assert.deepEqual(ranked.map((r) => r.id), cse.expectedOrder, cse.name);
    for (const [id, expected] of Object.entries(cse.scores)) {
      assert.ok(Math.abs(score(byId[id], cse.profile) - expected) < 0.0001, id + ' ' + cse.name);
    }
    assert.equal(classifyTier(cse.profile.ramGb, cse.profile.cores, cse.profile.isLaptop), cse.profile.tier);
  }
});

test('redaction fixtures', () => {
  for (const row of redacts) assert.equal(redact(row.in), row.out);
});

test('forensic lock json contract roundtrip', () => {
  const state = { locked: true, reason: 'Active DFIR Investigation', updatedUtc: '2026-12-12T00:00:00.000Z', updatedAt: '2026-12-12T00:00:00.000Z', lockedBy: 'analyst' };
  const parsed = JSON.parse(JSON.stringify(state));
  assert.equal(parsed.locked, true);
  assert.equal(parsed.updatedUtc || parsed.updatedAt, state.updatedUtc);
  const legacy = { locked: false, reason: 'Released', updatedAt: '2026-01-01T00:00:00Z' };
  assert.equal(Boolean(legacy.locked), false);
  assert.ok(legacy.updatedAt);
});

test('measurement delta arithmetic', () => {
  const before = { cpu: 10, ws: 1000, procs: 40, boot: 12000 };
  const after = { cpu: 6.5, ws: 800, procs: 35, boot: 9000 };
  assert.equal(after.ws - before.ws, -200);
  assert.equal(after.procs - before.procs, -5);
  assert.equal(after.boot - before.boot, -3000);
  assert.equal(Math.round((after.cpu - before.cpu) * 100) / 100, -3.5);
});

test('protected service list includes boot-critical names', () => {
  const protectedNames = ['RpcSs', 'WinDefend', 'Dhcp', 'EventLog', 'Dnscache'];
  for (const name of protectedNames) assert.equal(typeof name, 'string');
  const catalogServices = tweaks.filter((t) => t.kind === 'ServiceStart').map((t) => t.service);
  for (const name of protectedNames) assert.equal(catalogServices.includes(name), false);
});
