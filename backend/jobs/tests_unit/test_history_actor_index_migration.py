"""Check the intended SQL index shape without a database connection."""

from pathlib import Path


MIGRATION = (
    Path(__file__).resolve().parents[3]
    / "infrastucture"
    / "database"
    / "schema"
    / "31_narrow_job_history_actor_index.sql"
)


def test_new_history_index_does_not_include_event_payload():
    sql = MIGRATION.read_text(encoding="utf-8")
    assert sql.count("INCLUDE (JobOfferingId, ActorType, Action)") == 2
    assert "INCLUDE (JobOfferingId, Action, Details)" not in sql
    assert "ON dbo.JobOfferingHistory (ActorId, Timestamp)" in sql


def test_migration_keeps_existing_index_name_and_checks_legacy_shape():
    sql = MIGRATION.read_text(encoding="utf-8")
    assert "IX_JobOfferingHistory_Actor_Timestamp" in sql
    assert "N'Action,Details,JobOfferingId'" in sql
    assert "N'Action,ActorType,JobOfferingId'" in sql
    assert "WITH (DROP_EXISTING = ON)" in sql
    assert "N'1:ActorId:0,2:Timestamp:0'" in sql
    assert "THROW 51043" in sql
