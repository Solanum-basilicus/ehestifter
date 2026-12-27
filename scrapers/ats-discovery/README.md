# ATS Discovery

ATS Discovery is Ehestifter's local, run-to-completion vacancy discovery component. It scans supported applicant-tracking systems once per shared target plan, applies bounded profile-derived filters, asks the Jobs domain for canonical identity, imports missing shared jobs, and requests compatibility for matched users without creating application status.

This README is the canonical component guide. `README-PHASE*.md` files are retained as implementation records, not current architecture sources.

## Ownership and boundaries

ATS Discovery owns:

- scanner CLI and run lifecycle;
- provider adapters and provider-native acquisition diagnostics;
- machine-managed tenant catalogs and operator discovery policy;
- target planning, cadence, health, cooldowns, circuit breakers, and canaries;
- cheap multi-user matching;
- Jobs preflight, bounded detail enrichment, location normalization, and guarded import orchestration;
- compatibility request orchestration for matched users;
- local scanner state, run artifacts, scheduler state, backups, locking, and retention.

ATS Discovery does not own:

- canonical job identity or shared job persistence — Jobs owns both;
- user/CV source data — Users owns it;
- compatibility run/projection lifecycle — Enrichment Core owns it;
- application status — users set status manually;
- direct SQL writes in any product domain.

## Providers and catalogs

Accepted provider paths:

- Greenhouse;
- Lever;
- Ashby;
- Workday;
- BambooHR;
- iCIMS;
- Paylocity;
- Personio;
- SmartRecruiters;
- Softgarden;
- SuccessFactors RMK;
- SuccessFactors CSB.

Machine-managed catalogs currently exist for:

- Ashby;
- Greenhouse;
- Lever;
- Workday;
- Personio;
- SmartRecruiters;
- Softgarden;
- SuccessFactors;
- BambooHR;
- iCIMS;
- Paylocity.

Catalog data and operator policy remain separate. Catalog synchronizers record source provenance, fetch time, item count, rejection count, and SHA-256 and use atomic replacement so a failed refresh does not destroy the previous valid catalog. Ashby, Greenhouse, Lever, Workday, BambooHR, iCIMS, and Paylocity use the `Feashliaa/job-board-aggregator` JSON inventories. The curated datasets in that repository are CC BY-NC 4.0 and are therefore limited to the current non-commercial use unless separate permission is obtained. Personio, SmartRecruiters, Softgarden, and SuccessFactors use the MIT-licensed `kalil0321/ats-scrapers` CSV inventories under `ats-companies/`.

The catalog ingestion boundary is strict. CSV headers must be exactly `name,slug,url`, malformed input fails the refresh, provider-specific URL/tenant mismatches are rejected, and newer sources have a minimum plausible row count plus a minimum normalization acceptance ratio. These limits reject large upstream truncation or schema drift. They are not completeness claims.

Softgarden source rows can use a short tenant slug with a `*.career.softgarden.de` URL or a full `*.softgarden.io` hostname as the slug with its matching URL. Both formats give the same canonical tenant label and `https://<tenant>.softgarden.io/` portal URL. The catalog retains the first valid record for each tenant. `aliasDuplicateItemCount` is the part of `duplicateItemCount` that represents one validated pair of these two formats per tenant. The minimum row count and acceptance ratio use `sourceItemCount - aliasDuplicateItemCount` as the effective source count. Other duplicates and rejected records still reduce the acceptance ratio. Older catalog files without the alias count remain valid. Quality check errors include item counts and rejection counts by reason, without source record content.

BambooHR catalog slugs become `<slug>.bamboohr.com` portal URLs while the slug remains the provider tenant. The iCIMS source contains short values that the upstream scraper maps to `careers-<slug>.icims.com`; ATS Discovery stores that full host because the iCIMS provider tenant contract is host-based. Full `*.icims.com` hosts are still accepted in operator overrides. Paylocity source records use the board `guid`, which is stored as the provider tenant and rendered as `/Recruiting/Jobs/All/{board-uuid}`. Upstream `jobs` counts are not part of the local catalog schema.

SuccessFactors is intentionally URL-identified. Its upstream `slug` values are not unique across branded career domains. Rows whose identity depends on query parameters such as legacy `?company=...` RMK URLs are rejected because the current provider canonicalizer deliberately strips query parameters; importing them would merge distinct companies. The accepted catalog therefore has fewer rows than the upstream CSV until that legacy URL shape is supported explicitly.

BambooHR uses the public tenant `careers/list` JSON endpoint. The list does not
provide a complete description, so the shared detail stage requests the same
tenant's `/careers/{id}/detail` endpoint after Jobs reports that the job is new.
BambooHR location extraction prefers the primary `location` object and uses
`atsLocation` when the primary object is empty. `locationType` supplies explicit
On-Site, Remote, or Hybrid evidence; legacy `isRemote: true` remains a fallback.

Personio normally uses the description from its XML list feed. If a new job has
no usable list description, the detail stage can request that job's same-origin
public `/job/{id}` page. The page URL must match the configured Personio source
origin and provider-native job ID. The scanner first uses JobPosting JSON-LD and
then uses bounded server-rendered `<main>` HTML as a fallback.

Ashby's public job-board API already carries `descriptionPlain` and
`descriptionHtml`. ATS Discovery keeps that list description, native job ID, and
apply URL on the candidate. Normal Ashby candidates therefore do not need a
second board request only to obtain description text; the existing detail
fetcher remains available for older/incomplete candidate records and diagnostics.

Softgarden first reads the public vacancies page. Table rows have separate
location values. The adapter also reads complete list items and articles. The
legacy widget reads complete job elements with a `data-job-id` marker.
When one element contains links to different job IDs, the adapter rejects that
element. If no safe job block was parsed, both paths can recover job IDs, titles,
and URLs from visible same-origin links. These recovered jobs have an empty
listing location. The adapter does not assign locations from nearby jobs or
unverified page text. When markup contains job-like links but no valid job
can be parsed, the adapter reports a schema error, not a healthy empty board. Provider telemetry reports `vacancies-page` or
`legacy-widget` for the normal paths, and `vacancies-page-anchors` or
`legacy-widget-anchors` when anchor-only recovery is used. There is no location
count limit or Softgarden tenant blocklist in this adapter.

iCIMS has two acquisition modes. Classic `*.icims.com` portals keep the full
portal host as the provider tenant because numeric job IDs are tenant-local. If
AWS WAF returns its Human Verification CAPTCHA page, ATS Discovery reports
`waf_captcha` instead of treating the response as an ordinary 405.

Jibe/iCIMS Career Sites use an explicit `icims_variant: jibe` entry and the
branded site's same-origin `/api/jobs` JSON endpoint. The list response carries
title, location, posting date, and full description sections. Each accepted row
must also carry an `apply_url` on `*.icims.com` whose numeric ID matches the Jibe
requisition ID. That URL proves the Jobs identity while the branded Jibe URL
remains the public job URL. The public path uses Jibe `client_code` when the API
provides it. Jibe health is isolated under `icims:jibe`; classic
iCIMS keeps the existing `icims` health/state key.

Paylocity uses the public `/Recruiting/Jobs/All/{board-uuid}` page and parses its
`window.pageData` JSON object without JavaScript evaluation. Public detail URLs
contain the job ID but not the board UUID. The scanner therefore uses the Jobs
explicit identity lookup with `(paylocity, board UUID, job ID)` before detail or
import. Some Paylocity detail pages omit `JobPosting` JSON-LD while still
rendering the complete job description on the server. Detail enrichment keeps
JSON-LD as the primary source and, when it is absent, parses the same validated
HTML response only after it finds one Description section and an apply link for
the expected native job ID. The fallback does not make an additional request.
Jobs remains the authority for canonical job identity and persistence.

Lever list acquisition uses the public Postings API `skip`/`limit` pagination
instead of increasing the shared JSON response-size ceiling. Pages for one
tenant are fetched sequentially and respect the configured Lever minimum request
interval. A failed page is retried once after the same interval. If a later page
still fails, ATS Discovery keeps jobs from completed pages, reports the tenant as
a provider error with `listing_partial` telemetry, and records the failed page.
Health-only targets stop after the first page; explicit probes can also bound
pages through the existing `maxPages` context.

SuccessFactors has independent health partitions:

```text
successfactors:rmk
successfactors:csb
```

A CSB authentication/schema failure must not open the RMK breaker. Provider canaries are health-only: they bypass user filters, never call Jobs, and never enter import candidates.

Workday listing acquisition preserves the CXS `externalPath` as provider-native
identity. When a Jobs-missing candidate requires a description, the detail stage
derives a same-origin CXS detail endpoint from the validated Workday host, career
site, and `externalPath`; it does not reconstruct that request from an arbitrary
job URL. Workday detail GETs use the scanner's existing timeout and 5 MB response
ceiling and are serialized per Workday origin. Different Workday origins can
still use the configured global detail concurrency.

When Workday returns `jobPostingInfo.jobRequisitionLocation`, the detail stage
keeps its country descriptor and ISO alpha-2 code as provider location evidence.
This evidence can qualify a city-only listing value such as `Berlin` without a
generic city-to-country guess.

A Workday detail `404`, `410`, or `canApply: false` result is recorded as
`detail.status = "unavailable"`. Changed response shapes, unsafe identity,
timeouts, and transport failures remain `detail.status = "error"`. The same
explicit unavailable status is used for the recognized SuccessFactors withdrawn
page. Provider canaries exclude unavailable samples from parser-error counts and
report detail as inconclusive when every sampled posting disappeared.

SuccessFactors detail enrichment keeps JSON-LD first, then accepts bounded
server-rendered HTML. The HTML fallback recognizes schema.org microdata
`itemprop="description"` before the existing SuccessFactors class/id and heading
patterns. This covers RMK pages that expose the complete description without
JSON-LD.

When no usable description is present, a SuccessFactors page with the text
"Click here to see the full Job Preview" or
"Bitte hier klicken, um die Stelle anzeigen zu lassen" has
`detail.status = "unavailable"`,
`detail.reason = "successfactors_external_preview_missing"`, and
`detail.evidence = "external_preview_phrase"`. The check uses visible text after
HTML entity decoding. It does not follow the preview link. A page that reports
that the job is no longer available has the separate reason
`successfactors_job_unavailable`. Unknown HTML stays a parser error. Complete
JSON-LD or HTML descriptions still take priority. The importer keeps the reason
in `import.reason` when it skips an unavailable job. No Jobs write takes place.

## Shared multi-user scan

The scanner requests bounded discovery profiles from:

```text
GET /users/internal/discovery-eligible
```

The Users response supplies discovery preferences, profile metadata, and an authoritative `discoveryEligibility` state. CV text and blob paths do not cross this API boundary. Users checks the current CV plaintext and positive title rules. ATS Discovery enables matching only when Users reports the profile as ready. It still validates the preference document and fails closed if the document cannot produce a positive title matcher.

For a retained candidate:

1. Scan the ATS target once and match eligible user profiles by title.
2. Normalize listing geography and reject only definite mismatches for all matched users.
3. Check Jobs for canonical identity and fetch missing details. Detail requests use provider pacing, concurrency, retries, and 429 backoff. They have no global count cap.
4. Normalize Locations v2 with full detail evidence and apply each user's geography rules.
5. Import missing jobs using per-user sponsorship slots and the shared stretch pool.
6. Request compatibility for every distinct eligible job-user pair. Enrichment Core controls its queue.
7. Never create or change application status.

`imports.maxCreatesPerUserPerRun` defaults to 64. Each enabled user can sponsor
up to this number of *new-job create attempts* per run. A shared job uses one
sponsor's slot, is created once, and remains eligible for compatibility for all
matched users. Existing jobs do not use slots. After ordinary slots are used,
`imports.sharedCreatesPerRun` (default 64) can admit additional new jobs that
match at least two enabled users. The shared pool is disabled when fewer than
two users are enabled. Import selection uses round-robin user queues and FIFO
candidate order. Failed create attempts still consume slots; invalid payloads,
missing details, and existing jobs do not.

The scanner has no active title-candidate cap, final-candidate cap, description
fetch count cap, or compatibility pair/request count cap. Provider acquisition
limits and request pacing remain in `discovery-policy.yml`. Jobs preflight and
compatibility HTTP submissions retain configured concurrency and retry behavior.
The scanner waits for submissions, not for compatibility execution to finish.
An unsuccessful submission remains an error in run artifacts and requires
safe replay. Check the expected downstream load before enabling the new policy.

`summary.json` includes preliminary geography counts, import slot use by user,
shared-slot use, quota skips, and resource samples (RSS, peak RSS in KiB on Linux,
and elapsed time). Only a bounded sample of preliminary location records is
written. The full rejection journal remains available for failures.

The v2-only create contract applies only to the Jobs write payload. Provider
and detail observations can still use the internal `locations` field. ATS keeps
these observations, raw text, and normalization diagnostics in run artifacts.
`workTimeConstraintsV2` remains independent from geography.

Run diagnostics keep readiness blockers separate. `summary.json` reports
`discoveryUsersDisabledNoUsableCv`, `discoveryUsersDisabledNoPositiveTitle`,
and `discoveryUsersDisabledInvalidPreferences`. One user can contribute to more
than one blocker count, but contributes only once to
`discoveryUsersFailingClosed`.

## Product identity and attribution

The component/product identity is:

```text
ats-discovery
```

New imported jobs use:

```text
foundOn = "ats-discovery"
atsVendor = <source ATS provider>
```

Career-Ops remains the attributed upstream for selected provider code and design ideas, including the BambooHR and iCIMS adapters. job-board-aggregator remains the attributed source/reference for the Ashby/Greenhouse/Lever/Workday/BambooHR/iCIMS/Paylocity catalogs and selected resilience ideas. `kalil0321/ats-scrapers` is the attributed source for the Paylocity adapter and for Personio/SmartRecruiters/Softgarden/SuccessFactors tenant inventories. Product renaming must not remove source repository, recorded ref, license, or Ehestifter-change notices.

The script `scripts/copy-upstream-providers.sh` is bootstrap/reproducibility tooling only. It can overwrite locally adapted provider files and must not be used as an unattended update mechanism. Review upstream changes, apply selectively, and rerun provider fixtures/canaries.

## Operator guide

Run all commands in this section from:

```bash
cd scrapers/ats-discovery
```

Start by checking the current operational state:

```bash
./ops/scheduler/ats-ops validate-config
./ops/scheduler/ats-ops status
systemctl list-timers 'ehestifter-ats-*'
```

### Where to make common changes

| Goal | Edit | What the file controls |
|---|---|---|
| Add or remove a directly tracked company | `config/portals.yml` | `tracked_companies` entries and provider URLs |
| Change broad title/location matching | `config/portals.yml` | `title_filter`, `location_scope_filter`, `location_filter`, and `max_posting_age_days` |
| Prioritize or disable a catalog tenant | `config/company-overrides.yml` | Operator-owned `priority` and `disabled` provider identities |
| Change scan cadence, lookback, catalog shard sizes, pacing, or breakers | `config/discovery-policy.yml` | Provider planning and health policy |
| Change API endpoints, import ceilings, live-catalog gates, or multi-user/compatibility behavior | `config/scanner.local.json` | Scanner runtime integration settings |
| Move the daily/weekly times, change scheduled scanner arguments, activation grace, retries, or retention | `config/scheduler.local.json` | Host scheduler policy and the values rendered into systemd units |

The `*.example.*` files are committed templates. The active files without
`.example` are operator-owned local configuration and should not contain secrets
that are committed to Git.

For scheduled import, remove `--max-create` from
`dailyDiscovery.scannerArgs` in `scheduler.local.json`. Set import quotas only
in `scanner.local.json` under `imports`. The retired candidate, detail-count,
compatibility-count, and global create-count keys cause validation errors.
Migrate those keys before the next run. The sample configurations show the
new fields and defaults.

### After changing scanner or discovery configuration

The current Compose service bind-mounts `./config` as `/config`. Therefore a new
run reads changes to `portals.yml`, `company-overrides.yml`,
`discovery-policy.yml`, and `scanner.local.json` immediately. **Do not rebuild
the image for a config-only edit.** A currently running scan keeps the
configuration it loaded at startup; validate with a new bounded run.

Use the global-lock wrapper after scheduled operation is installed:

```bash
./ops/scheduler/ats-ops scanner \
  --label config-check \
  -- scan tracked --offline
```

Rebuild the image after changing scanner code, dependencies, or the Dockerfile:

```bash
docker compose build ats-discovery
```

This includes changes under `src/`, `package.json`, `package-lock.json`, or
`Dockerfile`. A rebuild is also required when running an image without the
current `/config` bind mount.

### After changing scheduler configuration

Operator rule: after **any** `config/scheduler.local.json` edit, validate and
rerun the systemd installer. This avoids having to remember which values are
read at runtime and which are copied into the installed units. Schedule,
timezone, weekday, and retry values are definitely rendered into systemd.

```bash
./ops/scheduler/ats-ops validate-config

sudo -E python3 ops/systemd/install_systemd.py install \
  --scanner-root "$PWD"

systemctl list-timers 'ehestifter-ats-*'
systemctl status ehestifter-ats-discovery.timer
systemctl status ehestifter-ats-catalog-refresh.timer
./ops/scheduler/ats-ops status
```

The installer overwrites the four ATS units, verifies them, runs
`systemctl daemon-reload`, and enables/starts both timers. It does not delete
scanner configuration, catalogs, scheduler state, tenant state, or run
artifacts.

Both `render` and `install` select the first executable system Python 3 from
`/usr/bin/python3`, `/usr/local/bin/python3`, and `/bin/python3`, in that order.
They do not use the installer's `PATH` or virtual environment to select this
executable. The units retain the selected path without resolving its symbolic
link to a version-specific executable. A system Python package upgrade can then
change the link target without changing the units. If no system Python 3 is
available at these paths, the installer stops before writing units.

If previously installed units contain a version-specific Python executable,
rerun the installer once after this change. Check the installed command with
`systemctl show -p ExecStart ehestifter-ats-discovery.service ehestifter-ats-catalog-refresh.service`.
No scanner image rebuild is necessary for an installer-only change.

### Repair an already imported Lever description

Lever's public API splits a posting across the combined opening/body,
structured lists, and optional closing content. New scans compose those fields
automatically. Existing Jobs rows are not overwritten by normal discovery, so
repair a known row explicitly.

Rebuild after applying the code change:

```bash
docker compose build ats-discovery
```

First run the read-only dry-run. It fetches the Lever posting, resolves the
existing Jobs identity, reads the stored job, and prints the before/after
description lengths without issuing a PUT:

```bash
docker compose run --rm ats-discovery \
  repair lever-description \
  https://jobs.lever.co/360learning/7c97a721-9d46-4568-a803-a11a7f669a5b
```

Apply only after reviewing that output:

```bash
docker compose run --rm ats-discovery \
  repair lever-description \
  https://jobs.lever.co/360learning/7c97a721-9d46-4568-a803-a11a7f669a5b \
  --apply
```

The apply path updates only the Jobs `description` field. It refuses missing
Jobs rows and provider, tenant, or external-id identity mismatches.

### Add a tracked company

1. Add an enabled item under `tracked_companies` in `config/portals.yml`:

   ```yaml
   tracked_companies:
     - name: Example Company
       careers_url: https://job-boards.greenhouse.io/example
       enabled: true
   ```

2. Run an offline scan under the host lock:

   ```bash
   ./ops/scheduler/ats-ops scanner \
     --label add-example-company \
     -- scan tracked --offline
   ```

3. Inspect the newest run's `target-plan.json`, `provider-results.json`,
   `rejected.json`, and `summary.json` before trying preflight or import.

The URL must be a provider URL recognized by an accepted adapter. Do not invent
provider/tenant canonical identity for Jobs; Jobs preflight remains
authoritative.

### Change match keywords

Edit the global filters near the top of `config/portals.yml`:

```yaml
title_filter:
  positive:
    - "Product Manager"
    - "Engineering Manager"
  negative:
    - "Junior"
    - "Intern"

location_scope_filter:
  enabled: true
  allow:
    - "Germany"
    - "Europe"
  block:
    - "United States"

max_posting_age_days: 30
```

These are broad scanner-level gates. When multi-user discovery is enabled, the
Users-domain saved discovery profiles can further narrow which users match a
retained candidate. Validate keyword changes in `--offline` mode first and
inspect rejection reasons; only then use `--preflight` or `--import`.

### Move the scheduled times

Edit `dailyDiscovery.schedule` and/or `catalogRefresh.weekday` plus
`catalogRefresh.schedule` in `config/scheduler.local.json`. Times use 24-hour
`HH:MM` in the configured IANA timezone, normally `Europe/Berlin`.

Example:

```json
{
  "timezone": "Europe/Berlin",
  "dailyDiscovery": {
    "schedule": "03:30"
  },
  "catalogRefresh": {
    "weekday": "Sunday",
    "schedule": "02:30"
  }
}
```

Keep all other required keys in the real file. Then follow **After changing
scheduler configuration** above. `systemctl list-timers` is the final check that
systemd received the new slots.

## Configuration reference

Operator-owned active files are intentionally excluded from phase archives and
normal commits:

```text
config/scanner.local.json
config/scheduler.local.json
config/portals.yml
config/company-overrides.yml
config/discovery-policy.yml
compose.yaml                 when locally customized
secrets/
data/
```

Committed templates are:

```text
config/scanner.example.json
config/scheduler.example.json
config/portals.example.yml
config/company-overrides.example.yml
config/discovery-policy.example.yml
```

Configuration schemas are independent contracts; their version numbers are not
a global release number. The current operator-owned scanner files use
`scanner.local.json` `schemaVersion: 1`, `company-overrides.yml`
`schema_version: 1`, and `discovery-policy.yml` `schema_version: 1`. Machine
catalog envelopes currently use `schemaVersion: 2`. Do not copy a catalog's
version into an operator configuration file. Missing provider arrays in
`company-overrides.yml` mean no overrides for that provider, so adding a new
catalog provider does not require bumping that file's schema version. If a scan
reports a company-overrides schema mismatch, inspect the active path configured
by `scanner.local.json`; the key is exactly `schema_version` and the value is the
numeric YAML value `1`, not `schemaVersion`, `"1"`, or the catalog version.

Review active configuration before live traffic, especially:

- provider enablement and request bounds;
- priority/disabled overrides;
- catalog target budgets and live-traffic caps;
- posting lookback/overlap;
- import mode and create caps;
- selected discovery users and matching defaults;
- scheduler timezone, slots, retry policy, retention, and Compose service.

Tenant listing-volume history is used only to guard an explicit zero result from
a historically non-empty tenant. Any nonzero listing result is accepted as the
current provider observation, even when it is much smaller than earlier runs.
An individual historical-zero observation is a normal self-healing event: the
tenant is made eligible for its short re-probe and the provider summary records
a notice. Provider health becomes degraded from historical-zero observations only
when both `monitoring.listing_empty_degraded_minimum_attempts` and
`monitoring.listing_empty_degraded_ratio` are reached. The committed defaults
are 50 attempted targets and 50%. Provider canaries may still enforce their own
explicit minimum-job thresholds.

Rate recommendations distinguish provider throttling from generic reliability
failures. A rate-limit observation or rate-limit breaker can recommend slower
pacing; a transient/network breaker by itself does not. A sufficiently high
health-significant transient-error ratio can still independently recommend a
decrease. Maintenance cohorts (`recovery`, `dead_reprobe`, and `long_empty`)
remain visible in request/error totals, but their non-rate-limit results do not
consume provider breaker samples or rate-tuning samples. HTTP 429 remains a
provider-wide signal in every cohort. `rate-observations.json` keeps the total
`transientErrors` count and also reports `healthRequestsAttempted`,
`healthSuccesses`, `healthTransientErrors`, and `healthLatencyMs` for the sample
used by recommendations. Healthy-provider increase recommendations also compare
the configured request interval with the throughput implied by concurrency and
observed average latency. The scanner does not recommend more concurrency when
the minimum request interval is already the limiting control.

Provider execution is ready-driven across health partitions. Waiting for one
provider's configured request interval does not reserve a global worker when a
different provider is ready. Per-provider concurrency, request spacing, and the
priority-before-normal barrier remain enforced.

Detail acquisition uses the same provider execution pacing limits but keeps
separate detail scheduler state. A detail HTTP 429 pauses and retries only that
provider's detail queue, so another ready provider can continue. Detail retries
do not open or change the listing provider breaker. `detail-telemetry.json` and
`summary.json` report per-provider attempts, retries, rate limits, and outcomes.

An active persisted provider cooldown is reported as a notice. It does not make
a new run degraded by itself. If every configured canary in that health
partition is healthy, the scanner clears the persisted cooldown for the next
run. It does not add targets that were already skipped from the current plan. A
circuit opened during the current run and other current health warnings still
make the run degraded. A rate-limit provider breaker uses
`scheduling.rate_limit_cooldown_minutes`; another provider breaker uses
`scheduling.transient_failure_cooldown_minutes`. The legacy
`execution.breaker.cooldown_minutes` key is accepted so old local policy files
still load, but it no longer controls persisted provider cooldown state.

Workday has instance-specific health partitions such as `workday:wd1` and
`workday:wd5`. Each instance uses the Workday policy but has an independent
breaker and persisted cooldown. Existing tenant history is reused on the first
attempt with the new partition. Workday CXS redirects are never followed or
retried. `provider-results.json` records `errorClass: http_redirect`, HTTP 3xx
status, and a bounded redirect destination without its query or fragment.
This identifies moved endpoints without turning redirects into new requests.

BambooHR, Paylocity, and Personio keep redirect following disabled. If a tenant
listing endpoint redirects away from its expected provider origin/feed, that
observation is durable tenant-local evidence instead of a provider-wide network
failure. This prevents moved or retired customer tenants from opening a provider
circuit. The scanner still does not follow the redirect.

Network and timeout provider results retain bounded, sanitized cause diagnostics.
These include error name, message, code, errno, syscall, hostname, and timeout
class. URL query/fragment data and common secret assignments are removed before
persistence. This makes generic `fetch failed` results diagnosable without
storing unbounded exception text.

Each `summary.json` provider-variant entry also aggregates failed requests into
`errorClasses`, `httpStatuses`, and `networkCodes`. These bounded counters make
a breaker such as `transient_error_ratio` diagnosable without scanning every
provider-result row: operators can distinguish 5xx responses, timeouts, network
resets, 429 responses, and durable tenant-local failures.

Secrets are mounted/read by the existing scanner configuration path. Do not
print function keys, tokens, cookies, CSRF values, CV data, or full user
profiles into run artifacts.

## Scanner run modes

The scanner requires exactly one mode for `scan tracked`:

```bash
docker compose run --rm ats-discovery --help
```

### `--offline` — source and filter validation

```bash
./ops/scheduler/ats-ops scanner -- scan tracked --offline
```

What it does:

- builds the due target plan;
- calls ATS providers and health canaries;
- applies scanner-wide and enabled user-profile cheap filters;
- writes run evidence and updates applicable tenant health/cadence state.

What it does **not** do:

- no Jobs identity preflight;
- no Jobs create/import;
- no compatibility request.

When multi-user discovery is enabled, offline mode may still call the Users API
to obtain bounded discovery profiles and readiness state. Offline normal-catalog target counts come
from `discovery-policy.yml`; `--catalog-targets` is intentionally invalid here.

Use this first after adding a company or changing filters/provider policy.

### `--preflight` — check identity and import readiness without creating

```bash
./ops/scheduler/ats-ops scanner -- \
  scan tracked --preflight
```

What it adds on top of the provider scan:

- calls Jobs `/jobs/exists` for canonical identity and duplicate status, using
  URL identity by default or explicit provider identity when the adapter marks
  it as authoritative; Greenhouse uses its board tenant and native job ID;
- normalizes listing geography before Jobs preflight; a resolved, single-branch
  On-Site/Hybrid mismatch with no unresolved evidence can be rejected before
  detail, while Remote, multi-location, conflicting, and unknown cases continue;
- ranks remaining bounded missing-detail work so likely geography matches run
  first, unknown geography runs next, and apparent mismatches run last;
- fetches bounded missing details for new candidates and for existing Jobs when
  listing geography is still unknown or mismatched and detail can clarify it;
- canonicalizes provider and description-derived locations against the Web Core
  geography snapshot;
- evaluates final location eligibility after detail enrichment;
- writes preflight/detail/location artifacts.

The preliminary geography pass rejects only a narrow deterministic case:
non-Remote, one canonical location branch, no unresolved/conflicting evidence,
and every matched user fails that branch. All other candidates reach final
location eligibility after detail acquisition, so description evidence can
recover Remote, multi-location, unknown, or otherwise incomplete listings.

It does **not** create jobs and does not request compatibility.

`detail-results.json` separates an unavailable posting from acquisition or
parser failure. Workday and BambooHR stale-detail 404/410 responses are
unavailable observations. An unavailable result is a safe listing/detail race:
it remains visible for diagnosis but does not count as a detail parser error.

`detail-telemetry.json` records provider-level detail attempts and outcomes,
including HTTP 429 observations and retries. This is separate from listing
provider health because a detail endpoint can throttle while listing acquisition
remains healthy.

Description evidence is secondary. It may refine `Germany` to a confidently
resolved city such as `Garching`, clarify an unqualified `Remote` scope, or mark
a provider/description conflict. It never silently erases the provider
observation. Canonical location resolution uses the committed Locations v2
catalog: exact canonical/alternate names plus country/admin hierarchy and syntax
win first. Fuzzy country-name matching is not used. A standalone city can resolve
by population dominance only after the input is already a location candidate;
that result is marked tentative and cannot by itself trigger preliminary
geography rejection. ISO alpha-2/alpha-3 and subdivision codes are resolved from
the catalog, while collisions such as `CA` and `DE` remain unresolved without
context. Opaque digit-bearing standalone administrative codes stay unresolved.
GeoNames alternate names are imported during Locations v2 reference-data builds,
so local-language names can be learned from source data instead of a new
hand-maintained famous-city alias list. EU and EEA scopes expand to their country
members rather than all of geographic Europe. Only decisive incompatible evidence
blocks import; unresolved, unsupported, and inconclusive conflicts are retained
in artifacts and propagate to Jobs.

High-confidence candidate geography in a description is extracted independently
of the active user's geography filter. Examples include an explicit candidate
residence scope or a country-specific work-authorization requirement. User
preferences decide eligibility after extraction; they do not control which job
facts can be discovered. Country mentions about customers, partners, or company
operations are not candidate geography.

Description-derived broad regions require explicit statements about this role or
candidate eligibility. Remote-working benefits, customer regions, and other
teams do not add job locations. Short uppercase country/admin codes in a comma
list are not recovered as unrelated foreign cities. For each v2 claim, ATS
artifacts keep the source field, bounded matched text, normalization rule, and
evidence type in `locationNormalization.claimEvidence`. These diagnostics are
scanner-owned; they do not change the Jobs location contract.

`summary.json.locationAnomalies` reports unusually large location sets and
near-duplicate sets from the same provider tenant. It is diagnostic only: no
location claim is removed based on list size or overlap. The scan's
`metadata.json` includes the Locations v2 catalog version and reference year.

Scanner text normalization converts Unicode no-break spaces to ordinary spaces
before a description reaches the Jobs create payload. Web Core also applies
defensive wrapping to job descriptions so historical or external long tokens do
not widen the job page beyond the viewport.

Location parsing treats `Anywhere` as unknown geography unless the source also
contains an explicit geographic scope. For example, `Anywhere in the United
States` and `Anywhere, USA` normalize to the United States, while bare
`Anywhere` does not mean Worldwide. Explicit `Worldwide`, `Global Remote`, and
equivalent scope evidence can still produce the World Locations v2 region.

Common fully-qualified provider forms such as `San Francisco, CA, United
States` and city-state forms such as `Singapore, Singapore` are parsed before
ambiguous comma-list heuristics. If provider-structured data supplies a reliable
country but puts a non-canonical campus/site label in the city field, the
scanner keeps the original legacy text for diagnostics and can emit that
canonical country as the v2 fallback. Unqualified bare cities remain unresolved
unless an existing narrow rule can disambiguate them; the scanner does not
generally guess a country from a city name.

Work-arrangement composites such as `Remote in the US` retain the explicit
country scope. A structured location list can use one unambiguous structured
country to resolve sibling city-only entries from the same provider payload.
This is used for provider lists such as one German city with additional German
cities; it is not a general bare-city country guess. High-confidence French
candidate declarations such as `basé à Montpellier` or `basée à Montpellier`
are also recognized as description location evidence.

The scanner also owns a small administrative-region dictionary separate from
Web Core geography. It currently covers US states/DC and aliases, German
federal states, and explicit German district forms such as `Landkreis ...` or
`Kreis ...`. This lets deterministic parsing retain region evidence such as
`Austin, TX`, `local to Maryland`, and German district names during normalization
and diagnostics without changing the Web UI geography source. Canonical v2
output uses the resolved city or administrative-region identity when available.

Explicit job-location and candidate hiring-area statements can refine
provider metadata. Examples include `Location: Austin, TX` and a remote job
open only to candidates in named US states. Citizenship and work authorization
statements stay in eligibility evidence. Employer headquarters and `401(k)`
benefits no longer disambiguate provider cities in the active policy. The
former policy remains available for bounded shadow diagnostics only.

Explicit work-hours/timezone requirements are recorded in each normalized
candidate as `workTimeConstraintsV2`. Discovery geography filters do not act on
this evidence. Import sends it to Jobs as an independent contract so a geographic
location never implies an employer work-time requirement.

The scanner packages a generated copy of Web Core's geography data. Runtime
containers do not mount or read the Web Core directory. Refresh the committed
snapshot from a full checkout through the host-side Python entry point; Node.js
runs inside the scanner image:

```bash
python3 tools/refresh_ats_geo_snapshot.py
python3 tools/validate_ats_discovery_layout.py
```

The refresh command builds `ehestifter/ats-discovery:geo-tools`, validates a
full checkout, mounts only the Web source file and scanner output directory,
and invokes the Node generator in Docker. A scanner-only
checkout or deployment can build and run from the committed snapshot, but it
cannot regenerate that snapshot without the Web Core source file. After a
refresh, rebuild the normal scanner image.

For normal catalog tenants, add an explicit live-traffic cap:

```bash
./ops/scheduler/ats-ops scanner -- \
  scan tracked --preflight --catalog-targets 5
```

`--catalog-targets N` is an operator-owned upper bound, not an exact target
count. The planner uses the smaller of that value and the sum of enabled
providers' `max_normal_targets_per_run` budgets. It may therefore be set above
the current policy capacity without failing; future enabled catalogs can consume
the unused headroom. `target-plan.json` records `catalogTargetsRequested`,
`catalogTargetsEffective`, and `combinedPolicyCapacity`. There is no separate
compiled catalog-count ceiling.

Use this after offline evidence looks correct and before the first import for a
new target or major filter change.

### `--import` — per-user bounded write mode

```bash
./ops/scheduler/ats-ops scanner -- \
  scan tracked --import --catalog-targets 23
```

New ATS imports are v2-only for geography. They send `locationsV2` even when
it is empty. They omit legacy Jobs `locations`. Thus,
`LOCATIONS_ACTIVE_MODEL=v1` is not a complete rollback for ATS jobs created
after this cutover. For full v1 ATS behavior, revert the ATS v2-only payload
change and change the Jobs active model. Do not rewrite or delete historical v1
rows for this rollback.

Import mode performs the preflight/detail/location stages and then:

- creates only Jobs-missing candidates through the Jobs API;
- creates jobs within configured user sponsorship slots and shared pool;
- does not count existing jobs against the import quota;
- reconciles ambiguous create responses;
- skips `detail.status = "unavailable"` as
  `import.status = "skipped_detail_unavailable"` before the missing-description
  gate and performs no Jobs write;
- requests compatibility for matched users only when multi-user compatibility
  is enabled;
- never creates or changes application status.

This is the third and only write mode. Inspect a bounded live run before
raising provider budgets or the per-user create quota.

### Catalog refresh is a separate command

```bash
./ops/scheduler/ats-ops scanner -- catalog sync all
```

This refreshes all eleven machine-managed provider catalogs using atomic
replacement. It does not scan vacancies, call Jobs, import jobs, or request
compatibility. Existing active discovery policy is not modified by catalog
sync. The committed policy template keeps Personio, SmartRecruiters, Softgarden,
SuccessFactors, BambooHR, iCIMS, and Paylocity catalog-disabled until the
operator enables them in `config/discovery-policy.yml`.

`--no-progress` may be added to any scan mode when machine-readable or quiet
output is preferable.

## `ats-ops` command reference

`ats-ops` is a small host launcher for `ats_scheduler.py`. It reads
`config/scheduler.local.json` by default and gives manual operations the same
host-wide `flock` used by systemd.

```text
./ops/scheduler/ats-ops [--config PATH] COMMAND ...
```

Run `./ops/scheduler/ats-ops -h` for the command overview and
`./ops/scheduler/ats-ops <command> -h` for command-specific help. In
particular, `scanner -h` lists the scanner command forms and explains the `--`
passthrough boundary; `scanner -- --help` asks the current scanner container for
its exact CLI usage. Parse errors print the relevant help instead of only a
one-line usage string.

### `validate-config`

```bash
./ops/scheduler/ats-ops validate-config
```

Parses and validates scheduler JSON, timezone, paths, task arguments, retry
ranges, and retention ranges. It does not run Docker or change systemd.

### `status [--json]`

```bash
./ops/scheduler/ats-ops status
./ops/scheduler/ats-ops status --json | jq .
```

The default view is compact and operator-oriented. It shows current task state
first (`IN PROGRESS`, `DUE`, `CURRENT`, or `DISABLED`), then the current due slot
with its attempt count and next schedule, followed by the latest finished outcome
and its run artifact when one exists. A live scheduler lock is rendered as a short
human-readable line instead of raw lock-owner JSON.

`status --json` remains the detailed machine-readable view. It exposes separate
last-attempt and last-completed run paths, the latest finished timestamp, and the
last recorded failure (`lastFailureAt`, `lastFailureOutcome`, `lastFailureError`,
and `lastFailureRunPath`). A later successful run clears the current `lastError`
but does not erase those last-failure breadcrumbs. Attempts shown for the current
due slot are zero until that slot has actually been attempted; attempts retained
for an older scheduler slot remain available in JSON state fields.

Operator-facing status timestamps use the configured scheduler timezone and local
offset. Scheduler state continues to store `*Utc` fields internally. Its exit code
is `2` when an enabled task's latest finished outcome is degraded or failed, which
is useful for monitoring but can surprise a shell running with `set -e`.

### `scanner [--label NAME] -- <scanner arguments>`

```bash
./ops/scheduler/ats-ops scanner \
  --label manual-offline \
  -- scan tracked --offline
```

Runs arbitrary scanner CLI arguments in a fresh Compose container while holding
the global lock. It prevents overlap with scheduled discovery, catalog refresh,
or another wrapped manual operation. It does not mark a scheduler logical slot
complete; the scanner can still update its normal run artifacts and tenant
state.

Prefer this over direct `docker compose run` after timers are enabled. Direct
Compose commands bypass the host lock.

### `run daily-discovery|catalog-refresh`

```bash
./ops/scheduler/ats-ops run daily-discovery
./ops/scheduler/ats-ops run catalog-refresh
```

Runs one configured scheduler task with logical-slot checks, minimum spacing,
state updates, backups, and retention. The default trigger label is `manual`;
`--trigger systemd|manual|retry` changes recorded trigger metadata. The
installed units use `systemd`; choosing `retry` does not itself schedule a
retry.

When `ats-ops run` is started from an interactive terminal, the scanner shows
its normal progress display. Scheduled systemd runs stay quiet because they do
not have a TTY. Do not put `--no-progress` in a task's `scannerArgs` unless both
manual and scheduled runs must suppress progress.

Without `--force`, an already completed current slot is skipped. Use `--force`
only for an intentional second full execution:

```bash
./ops/scheduler/ats-ops run daily-discovery --trigger manual --force
```

`--force` bypasses completed-slot and minimum-spacing checks. It does not remove
the global lock or scanner-side safety caps.

### `prune [--json]`

```bash
./ops/scheduler/ats-ops prune
```

Applies configured run/temp-directory and state-backup retention immediately.
It does not scan or refresh catalogs.

## Run artifacts and state

Scanner-owned local paths include:

```text
data/catalogs/                 machine-managed catalogs
data/runs/<run-id>/            immutable-ish run evidence
data/runs/<run-id>.partial/    incremental evidence for an active run
data/state/tenant-state.json   provider/tenant cadence and health
data/state/scheduler-state.json logical scheduler slots and outcomes
data/backups/                  bounded scheduler/scanner-state backups
```

During a run, ATS Discovery writes bounded-buffer NDJSON evidence under the
`.partial` directory. Provider results and scan rejections are recorded while
the scan is active. Later stages record candidate/detail, preflight, location,
import, and compatibility evidence as those stages complete. Checkpoints flush
the buffers at stage boundaries. This gives a failed container useful evidence
without keeping the complete rejection corpus in process memory. A successful
atomic run publication removes the partial directory.

`rejected.json` remains a complete diagnostic artifact, not a sampled log.
Routine title/age/duplicate rejections use a compact record with provider,
tenant, provider-native ID, URL, title, and posting date. Geography rejections
retain the fuller normalized-location/provenance diagnostics needed to inspect
false negatives. Large descriptions and catalog payloads are not duplicated in
either shape. The final writer replays the incremental rejection journal and
writes normal JSON without first rebuilding the full rejection array in memory.
`user-match-results.json` stores the exact `no_user_match` count and points to
`rejected.json` instead of duplicating one entry per rejected URL.

`summary.json` includes additive `userGeography` counters for preliminary
evaluation, candidates rejected before detail, final candidate decisions, and
user-pair decisions. The older `locationEligible`/`locationUnclear` fields remain
for compatibility with the legacy location-scope model and are not the primary
multi-user discovery metric.

A normal run can emit:

```text
metadata.json
failure.json                  failed/aborted runs when failure evidence is available
summary.json
target-plan.json
provider-results.json
provider-canary-results.json
candidates.json
rejected.json
user-match-results.json
preflight-results.json
detail-results.json
detail-telemetry.json
location-results.json
import-results.json
tenant-state-changes.json
rate-observations.json
scheduler.json
```

If required Users discovery input fails before provider execution, the scanner still publishes an atomic run directory. `failure.json` contains a bounded sanitized cause chain; provider/canary/state-change artifacts remain empty or absent because no provider health observation was made.

Other scanner failures also make a best-effort atomic publication. A partial run
contains `metadata.json` and `failure.json` plus only stage artifacts that were
complete when the error occurred. Missing files therefore mean "stage not completed",
not "empty result". A partial run may include proposed tenant-state changes for
diagnosis, but it never updates `tenant-state.json` outside the normal persistence boundary.

For a listing provider scheduler stall, inspect `failure.json`.
`error.chain[0].code` is `PROVIDER_SCHEDULER_STALLED` or
`PROVIDER_RESULT_WINDOW_STALLED`. The error message includes the group
(priority or normal), next target sequence, circuit state of that target,
result window counts, and pending target and circuit counts. Use
`nextSequence` to find the target in `target-plan.json`. These counts describe
only the current group. They are not a complete provider health report.
No new artifact is necessary.

`summary.json` reports unavailable detail observations separately through
`detailUnavailable` and reports their no-write import outcome through
`importDetailUnavailableSkipped`. For missing external previews, the final
candidate counts are `detailExternalPreviewMissing` and
`importExternalPreviewSkipped`. `detailExternalPreviewMissingTotal` includes
candidate and canary detail attempts. `detail-telemetry.json` contains
`unavailableByReason` counts in its totals, provider, and phase records.
Only fixed reason codes or `other` can occur in those metric keys. The scanner
does not store preview page content in the new fields. The existing unavailable
and parser-error totals keep their meaning.

Provider error totals are explicit. `providerErrorsTotal` counts every provider
error, `providerHealthErrors` counts errors that are provider-health signals,
`providerDurableTenantFailures` counts tenant-local durable failures, and
`providerMaintenanceFailures` counts the remaining non-health maintenance
failures. `providerErrors` remains as a compatibility alias for the total.
Likewise, `detailErrorsTotal` reports all detail-stage errors while
`finalCandidateDetailErrors` reports errors that remain in the final evaluated
candidate set; `detailErrors` remains the compatibility alias for the latter.
The same split is available for limit and unsupported outcomes through
`detailFetchLimitedTotal` / `finalCandidateDetailFetchLimited` and
`detailUnsupportedTotal` / `finalCandidateDetailUnsupported`. Location summaries
also distinguish `catalog_resolved` and `partially_resolved` final normalization
states from unresolved input syntax.

Compatibility requests use `compatibility-results.json` schema version 2.
It keeps a stable SHA-256 pair key instead of raw job and user IDs, CV version,
or candidate URL. For each HTTP submission it stores a correlation UUID and
elapsed time. Failed attempts have separate correlation UUIDs, safe error
categories, HTTP status, and bounded server timings. The new
`summary.compatibilityHttpDiagnostics` field reports final error rate, recovered
HTTP retries, and accepted requests with a server-side failure. A returned 201
can leave a run Pending after an input or dispatch failure. See
`docs/operational-telemetry.md` for the Enrichment log query. These artifacts
are still private: other scanner files can contain user or job identifiers.

Jobs preflight uses a separate `summary.preflightHttpDiagnostics` field.
It counts actual HTTP attempts, recovered retries, failed requests,
allowlisted SQLSTATEs, SQL pool actions, and p50/p95 timing values. A new
correlation ID is sent for each attempt. Normal successful requests do not
add per-attempt data to the plaintext run artifacts. Failed and recovered
preflight attempts keep only bounded safe metadata, never raw Jobs response
bodies or exception text. Jobs pool settings and log queries are described in
`backend/jobs/README.md`.

Historical runs are retained as evidence. Product renames must not rewrite existing run artifacts or historical job provenance.

## Scheduling semantics

Phase 7 supplies system-level systemd timers whose oneshot services execute as the normal repository owner.

Key behavior:

- daily discovery and weekly catalog refresh use independent timers;
- `Persistent=true` supplies a missed calendar activation, while application state proves whether a logical slot completed;
- one invocation processes only the latest due slot — missed days are not replayed one by one;
- a late boot follows normal catch-up logic with no late-night cutoff;
- systemd-triggered runs wait the larger of remaining boot grace and `activationGraceSeconds`; wrapped manual runs do not wait;
- `fcntl.flock` provides the shared scanner/catalog lock;
- lock contention and launch failures participate in bounded retry behavior;
- scanner exit `0` completes normally;
- scanner exit `2` completes the slot as degraded and remains visible;
- scanner exit `75` with a published run is `aborted_retryable`, leaves the slot due, and uses the existing bounded systemd retry policy;
- scanner exit `64` with a published run is `failed_prerequisite`, leaves the slot due, and stops the immediate systemd restart chain;
- unexpected scanner failures remain retryable exit `1`, but publish partial evidence when possible;
- malformed or timezone-mismatched scheduler state fails closed;
- discovery may continue with the previous valid catalogs when refresh fails;
- scheduler and tenant-state backups plus artifact retention are bounded.

Schedule/retry fields are rendered from `config/scheduler.local.json` into installed units. Reinstall units after changing them.

## Scheduler setup

Create and validate active config:

```bash
cp config/scheduler.example.json config/scheduler.local.json
chmod 600 config/scheduler.local.json
./ops/scheduler/ats-ops validate-config
./ops/scheduler/ats-ops status
```

Render without installation:

```bash
mkdir -p /tmp/ehestifter-ats-units
python3 ops/systemd/install_systemd.py render \
  /tmp/ehestifter-ats-units \
  --scanner-root "$PWD" \
  --user "$USER"
```

Install system-level units:

```bash
sudo -E python3 ops/systemd/install_systemd.py install \
  --scanner-root "$PWD"
```

Inspect:

```bash
systemctl list-timers 'ehestifter-ats-*'
systemctl status ehestifter-ats-discovery.timer
systemctl status ehestifter-ats-catalog-refresh.timer
./ops/scheduler/ats-ops status
```

Uninstall:

```bash
sudo python3 ops/systemd/install_systemd.py uninstall
```

Uninstalling units does not delete scanner configuration, catalogs, state, backups, or run artifacts.

## Validation

Run the repository layout validator from the Ehestifter root:

```bash
python3 tools/validate_ats_discovery_layout.py
```

Run scheduler tests and syntax checks:

```bash
cd scrapers/ats-discovery
python3 -m unittest discover \
  -s ops/scheduler/tests \
  -p 'test_*.py' \
  -v
python3 -m compileall -q ops/scheduler ops/systemd
```

Run the full scanner suite in Docker:

```bash
LOCAL_UID="$(id -u)" \
LOCAL_GID="$(id -g)" \
docker compose run --rm \
  --no-deps \
  --entrypoint node \
  ats-discovery \
  --test
```

Accepted pre-Phase-9 baselines supplied by the completed milestone are:

```text
scanner:   418 tests passing
scheduler: 34 tests passing
```

Phase 9 changes naming, documentation, migration, and validation surfaces; it does not intentionally change provider, matching, Jobs, import, or scheduler algorithms. Any regression in those suites blocks commit.

## Operational checks

Before trusting scheduled live operation:

1. validate config and repository layout;
2. run the scanner and scheduler suites;
3. run a bounded offline scan;
4. run a bounded preflight;
5. inspect `summary.json`, provider/variant warnings, canary outcomes, and state changes;
6. install timers only after rendered units point to `scrapers/ats-discovery` and Compose service `ats-discovery`;
7. inspect the next natural missed-slot catch-up after reboot/resume.

For a degraded or aborted run, start with `ats-ops status`, then inspect the last
attempt run's `failure.json`, available stage artifacts, and `scheduler.json`.
Use the systemd journal and owner-service telemetry only when retained artifacts do
not explain the failure. A missing owner-service request combined with host link/DNS events indicates failure before the request reached the service.

Failure visibility is local: systemd unit state, journal output, scheduler state/status, and retained run artifacts. There is no external email/chat alert channel.

## Deferred work

- Optional GCP Cloud Run Job deployment remains skipped and uncommitted.
- Catalog completeness and additional ATS ingestion remain tracked separately.
- Direct Compose commands still bypass the host lock.
- Timers catch up after resume but do not wake sleeping hardware.
- Rootless Docker requires explicit operator adaptation.

### Location normalization review (manual experiment)

ATS Discovery uses `conservative-v1` to normalize job locations. Work
authorization, citizenship, employer office addresses, and benefits do not
automatically become job work locations. An explicit hiring area can still
constrain a remote job. The user's `allowUnknownLocation` preference is
unchanged.

Preflight and import runs also write `location-shadow.json`. It compares
conservative locations with the former run1023 rules on the same candidates
and catalog. The preliminary stage selects up to 60 candidates and records only changes.
The final stage selects up to 120 candidates and records their claim differences.
Both are targeted diagnostic samples, not random samples or whole-run metrics. These records are
diagnostics and do not create extra Jobs API calls or change user matching.

`location-llm-inputs.json` contains up to 30 public job description samples,
location fields, and selected Greenhouse application question labels. It
contains no question answers or applicant information. See
`LLM-LOCATION-REVIEW.md` for manual classification instructions.

## Provider batch memory and live diagnostics

The scanner processes provider listing results in target sequence order. It holds
no more than two global-concurrency windows of completed or active target
results. It waits for a prior result when later targets finish first. This
limits the number of provider job arrays kept at the same time. It does not
limit accepted jobs, detail requests, imports, or compatibility pairs.

The window can delay some provider requests while a slow earlier target is
active. A skipped result from an open circuit also uses a slot in the window.
The scheduler drains ready results and checks open circuits again before it
reports a stall. Provider request intervals, concurrency, and circuit breakers still
apply. Large responses from one target, the global duplicate URL set, the
location catalog, and accepted candidate records still use memory. A future
change can examine these remaining sources if memory is still too high.

During a scan, `runs/<run-id>.partial/resource-progress.ndjson` records
resources every 30 seconds and at stage changes. Provider processing also
samples after every 100 batches. Synchronous final geography loops sample
and report progress after every 128 candidates, because they block the timer.
The interactive progress bar now shows geography normalization, geography
filtering, and a separate location-shadow stage after detail acquisition.

Trace records include UTC time, stage, stage-specific work counters, V8 heap
used/total, RSS, external memory, peak RSS reported by Node, cumulative CPU
user/system time in microseconds, and CPU cores used during the last sample
interval. The CPU-cores value measures process CPU time divided by wall time;
it is not a host-wide utilization percentage.

Disk fields count the logical byte size of files in this run's partial,
staging, and published directories. `runBytes` includes these directories
at the same time, to expose the extra disk use during publication.
`filesystemAvailableBytes` reports free space on the runs filesystem. The
monitor does not count other runs or unrelated files. Disk measurements are
samples; they can miss short-lived temporary-file peaks. They are not
allocated-block measurements. CPU usage and memory come from the Node process,
not the entire host or container.

The trace uses small independent synchronous writes, so samples can survive a
fatal V8 heap error. Publication copies the final trace after the other
artifacts. A successful run retains the trace at
`runs/<run-id>/resource-progress.ndjson`. In `summary.json`,
`resourceMeasurements.providerScanLive` describes provider acquisition,
`resourceMeasurements.runLive` contains sampled whole-run peaks through
publication before the summary file, and each stage records cumulative CPU
and CPU/duration deltas. These are not exact whole-run peak measurements.

The scanner waits for buffered rejection-journal writes after each 100 target
batches. This prevents a large queue of pending journal writes. The partial
trace and journal contain job and user data; keep them private. The scheduler
retention policy must handle old partial directories.
