"""The downloadable report retains the Jobs domain's stable job UUID."""
import csv
from datetime import timezone
import importlib.util
from io import StringIO
from pathlib import Path
import sys

import pytest

CORE_ROOT = Path(__file__).resolve().parents[1]
if str(CORE_ROOT) not in sys.path:
    sys.path.insert(0, str(CORE_ROOT))
SPEC = importlib.util.spec_from_file_location(
    "status_report_export_for_test", CORE_ROOT / "routes" / "ui_reports_status.py"
)
report = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(report)

JOB_ID = "11111111-2222-4333-8444-555555555555"
OTHER_ID = "22222222-3333-4444-8555-666666666666"


def payload(aggregate):
    shared = {
        "jobTitle": "Same title",
        "postingCompanyName": "",
        "hiringCompanyName": "Company",
        "url": "https://example.invalid/job",
    }
    events = [
        {"status": "Applied", "timestamp": "2026-01-01T10:00:00"},
        {"status": "Rejected with Unfortunately", "timestamp": "2026-01-02T10:00:00"},
    ]
    if aggregate:
        items = [
            dict(shared, jobId=JOB_ID, statuses=events),
            dict(shared, jobId=OTHER_ID, statuses=events[:1]),
        ]
    else:
        items = [dict(shared, jobId=JOB_ID, **event) for event in events]
        items.append(dict(shared, jobId=OTHER_ID, **events[0]))
    return {"start": "2026-01-01", "end": "2026-01-03", "aggregate": aggregate, "items": items}


@pytest.mark.parametrize("aggregate", [False, True])
def test_csv_keeps_job_ids_and_existing_columns(aggregate):
    text, name = report._to_csv(payload(aggregate), timezone.utc)
    reader = csv.DictReader(StringIO(text))
    assert reader.fieldnames == [
        "Position name", "Company", "History", "Link to job description", "Job ID"
    ]
    rows = list(reader)
    assert [row["Job ID"] for row in rows] == ([JOB_ID, OTHER_ID] if aggregate else [JOB_ID, JOB_ID, OTHER_ID])
    assert all(row["Position name"] == "Same title" for row in rows)
    assert all(row["Link to job description"] == "https://example.invalid/job" for row in rows)
    assert name.endswith(".csv")


@pytest.mark.parametrize("aggregate", [False, True])
def test_text_keeps_job_ids_in_each_job_or_event(aggregate):
    text, name = report._to_text(payload(aggregate), timezone.utc)
    assert text.count(f"Job ID: {JOB_ID}") == (1 if aggregate else 2)
    assert text.count(f"Job ID: {OTHER_ID}") == 1
    assert "Rejected with Unfortunately" in text
    assert name.endswith(".txt")


@pytest.mark.parametrize("aggregate", [False, True])
def test_empty_report_still_has_csv_header_and_empty_text(aggregate):
    data = dict(payload(aggregate), items=[])
    text, _ = report._to_csv(data, timezone.utc)
    reader = csv.DictReader(StringIO(text))
    assert reader.fieldnames[-1] == "Job ID"
    assert list(reader) == []
    text, _ = report._to_text(data, timezone.utc)
    assert text == ""
