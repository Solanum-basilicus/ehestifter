"""Check the current schema baseline's narrow history index."""

from pathlib import Path


BASELINE = (
    Path(__file__).resolve().parents[3]
    / "infrastucture"
    / "database"
    / "baseline"
    / "04_application_history.sql"
)


def test_history_index_keeps_actor_timestamp_key_and_excludes_payload():
    sql = BASELINE.read_text(encoding="utf-8")
    index = sql.split("CREATE NONCLUSTERED INDEX [IX_JobOfferingHistory_Actor_Timestamp]", 1)[1].split(";", 1)[0]
    assert "ON [dbo].[JobOfferingHistory] ([ActorId] ASC, [Timestamp] ASC)" in index
    assert "INCLUDE ([JobOfferingId], [ActorType], [Action])" in index
    assert "[Details]" not in index
