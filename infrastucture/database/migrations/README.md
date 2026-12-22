# Incremental migrations after the consolidated baseline

The initial baseline is the captured application schema as of 2026-12-22.
Future changes require a numbered forward migration for existing databases
and a corresponding update to the fresh-install baseline, with verification
of both paths. Record explicitly which baseline revision each migration
expects. Do not replay the retired files in legacy/schema or legacy/rollback.

The consolidation itself is not a migration for existing installations.
