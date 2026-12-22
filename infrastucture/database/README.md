# Ehestifter application database

The consolidated baseline is built from the production eperidb catalog
inventory captured on 2026-12-22. It represents the 20 active application
tables, their 168 columns, 67 indexes (including constraint-backed indexes),
25 primary/unique constraints, 18 foreign keys and 14 check constraints.
The inventory contained no views, functions, procedures or triggers.
No table data, identities, permissions, Azure resource configuration, secrets,
or production statistics are part of the baseline.

## Fresh database only

- Create an **empty** SQL Server 2025 or Azure SQL database with collation
  `SQL_Latin1_General_CP1_CI_AS`, compatibility level 170,
  READ_COMMITTED_SNAPSHOT ON and ALLOW_SNAPSHOT_ISOLATION ON.
- Configure database identity and application access separately.
- From this directory use SQLCMD (with appropriate authentication):
  `sqlcmd -S <server> -d <empty-db> -b -i deploy.sql`
- The bootstrap refuses system databases, nonempty application schemas and
  mismatched database settings. Its DDL is run in one transaction on one
  SQLCMD connection. It is intentionally not an idempotent migration.
- Do not use any of these scripts to update or recreate a live database.

## Layout

- deploy.sql: SQLCMD entry point, settings guard and ordered transaction.
- baseline/: current entity definitions grouped by domain. Indexes are placed
  beside their tables; foreign keys are applied after all tables exist.
- migrations/: forward migrations after this consolidated baseline.
- legacy/schema/ and legacy/rollback/: retired historical SQL as reference.
  Never replay these during bootstrap.
- legacy/unmanaged-tables.sql: reference definitions for JobOfferingsOld and
  news_items, excluded from active Ehestifter deployment. Production tables
  are not modified or dropped.

## Reconciliation decisions

- Use captured production names even for historically system-generated
  constraints, to avoid inventing a naming migration.
- Preserve captured column order, type length/precision, nullability,
  defaults, filters, key order and include columns. In particular retain
  FK_JobOfferings_Users, and the narrow
  IX_JobOfferingHistory_Actor_Timestamp index.
- Production has enabled but untrusted FK_JobOfferingHistory_JobOfferings
  and FK_UserJobStatus_JobOfferings. A fresh database creates both checked
  and trusted. No change to production constraint trust is implied.
- Production does not have a JobOfferings foreign key on EnrichmentResults
  or CompatibilityScores; do not infer one from historical migration SQL.
- Keep even apparently redundant captured indexes; index rationalization is
  a separate performance task.
- The manually consolidated inventory omitted partition-compression metadata.
  Standard rowstore defaults are used pending verification of compression.
  Other engine/cloud-specific operational settings were not compared.

Before accepting this baseline, bootstrap it on the local SQL engine,
compare the resulting system catalog to the captured application schema,
and run the existing application suites. Where the catalog has intentional
differences (unmanaged tables, constraint trust), record them explicitly.
A successful bootstrap does not imply live production data consistency.
