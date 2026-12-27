import test from 'node:test';
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';

import {
  buildProviderCatalogEnvelope,
  catalogItemToPortalEntry,
  validateCatalogSourceQuality,
  validateProviderCatalogEnvelope,
} from '../src/catalogs/provider-catalog.mjs';
import { catalogSyncSummary, syncProviderCatalog } from '../src/catalogs/sync-provider-catalog.mjs';
import softgarden from '../src/providers/softgarden.mjs';

const legacy = (slug, name = slug) => `${name},${slug},https://${slug}.career.softgarden.de/`;
const hostname = (slug, name = slug) => `${name},${slug}.softgarden.io,https://${slug}.softgarden.io/`;
const csv = (rows) => Buffer.from(['name,slug,url', ...rows].join('\n'));
const catalogFor = (rows) => buildProviderCatalogEnvelope('softgarden', csv(rows));
const strictQuality = { minimumSourceItems: 1, minimumAcceptanceRatio: 0.98 };

test('Softgarden source formats give the same canonical tenant and portal URL', () => {
  const catalog = catalogFor([legacy('Acme', 'Old name'), hostname('acme', 'New name'), hostname('new')]);
  assert.deepEqual(catalog.items, [
    { tenant: 'acme', careersUrl: 'https://acme.softgarden.io/', name: 'Old name' },
    { tenant: 'new', careersUrl: 'https://new.softgarden.io/', name: 'new' },
  ]);
  assert.equal(catalog.sourceItemCount, 3);
  assert.equal(catalog.acceptedItemCount, 2);
  assert.equal(catalog.rejectedItemCount, 0);
  assert.equal(catalog.duplicateItemCount, 1);
  assert.equal(catalog.aliasDuplicateItemCount, 1);
  assert.equal(validateCatalogSourceQuality('softgarden', catalog, strictQuality), catalog);
  for (const item of catalog.items) {
    const entry = catalogItemToPortalEntry('softgarden', item);
    assert.equal(softgarden.tenant(entry), item.tenant);
    assert.equal(entry.careers_url, item.careersUrl);
  }
});

test('Softgarden rejects unsafe hostname slugs and incorrect source URLs', () => {
  const catalog = catalogFor([
    legacy('acme'),
    'Wrong suffix,acme.softgarden.io.evil.example,https://acme.softgarden.io/',
    'Extra label,sub.acme.softgarden.io,https://acme.softgarden.io/',
    'Unsafe label,acme-.softgarden.io,https://acme-.softgarden.io/',
    `Long label,${'a'.repeat(64)}.softgarden.io,https://${'a'.repeat(64)}.softgarden.io/`,
    'Mismatch,acme.softgarden.io,https://other.softgarden.io/',
    'Wrong host,acme.softgarden.io,https://acme.career.softgarden.de/',
    'Missing URL,acme.softgarden.io,',
    'Unsafe protocol,acme.softgarden.io,http://acme.softgarden.io/',
    'Credentials,acme.softgarden.io,https://user@acme.softgarden.io/',
    'Port,acme.softgarden.io,https://acme.softgarden.io:8080/',
    'Path,acme.softgarden.io,https://acme.softgarden.io/jobs/',
    'Query,acme.softgarden.io,https://acme.softgarden.io/?jobs=1',
    'Fragment,acme.softgarden.io,https://acme.softgarden.io/#jobs',
    'Legacy fragment,acme,https://acme.career.softgarden.de/#jobs',
    'External site,acme.softgarden.io,https://evil.example/',
  ]);
  assert.equal(catalog.acceptedItemCount, 1);
  assert.equal(catalog.duplicateItemCount, 0);
  assert.equal(catalog.aliasDuplicateItemCount, 0);
  assert.deepEqual(catalog.rejections.map((item) => item.reason), [
    'tenant_unsafe', 'tenant_unsafe', 'tenant_unsafe', 'tenant_too_long',
    'tenant_url_mismatch', 'tenant_url_mismatch', 'url_missing', 'url_invalid',
    'url_credentials', 'url_port', 'softgarden_url_shape', 'softgarden_url_shape',
    'softgarden_url_shape', 'softgarden_url_shape', 'softgarden_host',
  ]);
});

test('Softgarden excludes only one alias duplicate per tenant in any record order', () => {
  const rows = [legacy('acme'), hostname('acme'), legacy('acme'), hostname('acme')];
  for (const ordered of [rows, [...rows].reverse(), [rows[0], rows[2], rows[1], rows[3]]]) {
    const catalog = catalogFor(ordered);
    assert.equal(catalog.acceptedItemCount, 1);
    assert.equal(catalog.duplicateItemCount, 3);
    assert.equal(catalog.aliasDuplicateItemCount, 1);
    assert.throws(
      () => validateCatalogSourceQuality('softgarden', catalog, strictQuality),
      /acceptance ratio 0\.3333 is below minimum 0\.9800/,
    );
  }
});

test('Softgarden does not exclude repetitions in only one source format', () => {
  for (const row of [legacy('acme'), hostname('acme'), 'Acme,acme,https://acme.softgarden.io/']) {
    const catalog = catalogFor(Array(100).fill(row));
    assert.equal(catalog.duplicateItemCount, 99);
    assert.equal(catalog.aliasDuplicateItemCount, 0);
    assert.throws(() => validateCatalogSourceQuality('softgarden', catalog), /acceptance ratio 0\.0100/);
  }
  // A bare slug without a legacy URL is valid, but not a legacy alias.
  for (const row of ['Acme,acme,https://acme.softgarden.io/', 'Acme,acme,']) {
    const mixed = catalogFor([row, hostname('acme')]);
    assert.equal(mixed.duplicateItemCount, 1);
    assert.equal(mixed.aliasDuplicateItemCount, 0);
  }
});

test('Softgarden minimum row count also excludes recognized aliases', () => {
  const pairs = (count) => Array.from({ length: count }, (_, i) => [legacy(`t${i}`), hostname(`t${i}`)]).flat();
  const small = catalogFor(pairs(50));
  assert.equal(small.sourceItemCount, 100);
  assert.throws(() => validateCatalogSourceQuality('softgarden', small), /50 effective rows is below minimum 100/);
  const enough = catalogFor(pairs(100));
  assert.equal(enough.aliasDuplicateItemCount, 100);
  assert.equal(validateCatalogSourceQuality('softgarden', enough), enough);
});

test('Softgarden quality failure reports item counts and rejection reasons without record content', () => {
  const catalog = catalogFor([
    legacy('acme'), hostname('acme'),
    'Invalid company,acme.softgarden.io,https://other.softgarden.io/',
    'Invalid company,acme.softgarden.io,https://other.softgarden.io/',
    'Unsafe,other.example,https://other.example/',
  ]);
  assert.throws(() => validateCatalogSourceQuality('softgarden', catalog, strictQuality), (error) => {
    assert.match(error.message, /acceptance ratio 0\.2500 is below minimum 0\.9800/);
    assert.match(error.message, /source=5, accepted=1, rejected=3, duplicates=1, aliasDuplicates=1/);
    assert.match(error.message, /rejectionReasons=\{"tenant_url_mismatch":2,"tenant_unsafe":1\}/);
    assert.doesNotMatch(error.message, /Invalid company|other\.softgarden\.io/);
    return true;
  });
});

test('A source without any valid records reports rejection reasons', () => {
  assert.throws(() => catalogFor(['Bad name,acme.softgarden.io,https://other.softgarden.io/']), (error) => {
    assert.match(error.message, /contains no valid items/);
    assert.match(error.message, /source=1, accepted=0, rejected=1, duplicates=0, aliasDuplicates=0/);
    assert.match(error.message, /rejectionReasons=\{"tenant_url_mismatch":1\}/);
    assert.doesNotMatch(error.message, /Bad name|other\.softgarden\.io/);
    return true;
  });
});

test('Alias counts cannot exempt duplicates for other providers', () => {
  const catalog = buildProviderCatalogEnvelope('personio', csv([
    'Acme,acme,https://acme.jobs.personio.com',
    'Acme,acme,https://acme.jobs.personio.com',
  ]));
  assert.throws(
    () => validateCatalogSourceQuality('personio', { ...catalog, aliasDuplicateItemCount: 1 }, strictQuality),
    /acceptance ratio 0\.5000/,
  );
});

test('Softgarden catalogs without alias counts remain valid and new counts have bounds', () => {
  const catalog = catalogFor([legacy('acme'), hostname('acme'), hostname('acme')]);
  assert.equal(validateProviderCatalogEnvelope('softgarden', catalog), catalog);
  const { aliasDuplicateItemCount, ...oldCatalog } = catalog;
  assert.equal(validateProviderCatalogEnvelope('softgarden', oldCatalog), oldCatalog);
  assert.equal(validateCatalogSourceQuality('softgarden', oldCatalog, { ...strictQuality, minimumAcceptanceRatio: 1 / 3 }), oldCatalog);
  for (const count of [-1, 0.5, '1', null, 2, 3]) {
    const invalid = { ...catalog, aliasDuplicateItemCount: count };
    assert.throws(() => validateProviderCatalogEnvelope('softgarden', invalid), /aliasDuplicateItemCount is invalid/);
    assert.throws(() => validateCatalogSourceQuality('softgarden', invalid, strictQuality), /aliasDuplicateItemCount is invalid/);
  }
  const noDuplicate = catalogFor([legacy('acme')]);
  assert.throws(() => validateProviderCatalogEnvelope('softgarden', { ...noDuplicate, aliasDuplicateItemCount: 1 }), /aliasDuplicateItemCount is invalid/);
  assert.throws(() => validateProviderCatalogEnvelope('softgarden', {
    ...catalog, items: [{ ...catalog.items[0], tenant: 'acme.softgarden.io' }],
  }), /invalid item/);
});

test('Softgarden synchronization retains the raw source hash and reports alias counts', async () => {
  const rows = Array.from({ length: 100 }, (_, i) => [legacy(`t${i}`), hostname(`t${i}`)]).flat();
  const bytes = csv(rows);
  let written = null;
  const catalog = await syncProviderCatalog('softgarden', {
    outputPath: '/unused/softgarden.json',
    fetchImpl: async () => new Response(bytes),
    writeCatalog: async (_path, value) => { written = JSON.parse(JSON.stringify(value)); },
  });
  assert.deepEqual(written, catalog);
  assert.equal(validateProviderCatalogEnvelope('softgarden', written), written);
  const summary = catalogSyncSummary(catalog);
  assert.equal(summary.rawSha256, createHash('sha256').update(bytes).digest('hex'));
  assert.equal(summary.sourceItemCount, 200);
  assert.equal(summary.duplicateItemCount, 100);
  assert.equal(summary.aliasDuplicateItemCount, 100);
  assert.equal(summary.acceptedItemCount, 100);
});
