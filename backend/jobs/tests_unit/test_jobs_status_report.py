import json
from datetime import datetime, timedelta
from types import SimpleNamespace
from uuid import UUID

import azure.functions as func
import pytest

from routes import jobs_status_report

USER = str(UUID(int=100))
OTHER_USER = str(UUID(int=101))
START = datetime(2026, 1, 10)
END = START + timedelta(minutes=10)


def history(job, minute, action, details='', actor='user', user=USER):
    job_id = str(UUID(int=job))
    row = (job_id, f'fixture-{job}', '', '', '', START + timedelta(minutes=minute), action, details)
    return actor, user, row


def report(monkeypatch, events, aggregate):
    class Cursor:
        def execute(self, query, params):
            sql = ' '.join(query.split())
            for clause in (
                "h.ActorType = N'user'", 'h.ActorId = ?',
                'h.Timestamp >= ?', 'h.Timestamp <= ?',
                "h.Action = N'status_changed'", "h.Action LIKE N'status:%'",
                'ORDER BY h.Timestamp ASC',
            ):
                assert clause in sql
            assert params == (USER, START, END)
            user_id, start, end = params
            self.rows = sorted(
                (row for actor, user, row in events
                 if actor == 'user' and user == user_id and start <= row[5] <= end
                 and (row[6] == 'status_changed' or row[6].startswith('status:'))),
                key=lambda row: row[5],
            )

        def fetchall(self):
            return self.rows

    monkeypatch.setattr(jobs_status_report, 'get_connection', lambda: SimpleNamespace(cursor=Cursor))
    app = func.FunctionApp()
    jobs_status_report.register(app)
    handler = app.get_functions()[0].get_user_function()
    response = handler(func.HttpRequest(
        method='GET', url='/api/jobs/reports/status', headers={'X-User-Id': USER},
        params={'start': START.isoformat(), 'end': END.isoformat(), 'aggregate': str(aggregate)},
        body=b'',
    ))
    assert response.status_code == 200, response.get_body()
    payload = json.loads(response.get_body())
    assert payload == {
        'userId': USER, 'start': START.isoformat(), 'end': END.isoformat(),
        'aggregate': aggregate, 'items': payload['items'],
    }
    return payload['items']


def test_report_filters_destination_before_grouping(monkeypatch):
    events = [
        history(1, 1, 'status:Ignored'),
        history(2, 0, 'status:Applied'),
        history(2, 2, 'status_changed', '{"to":"  iGnOrEd  ","status":"Applied"}'),
        history(3, 1, 'status_changed', '{"status":"Applied"}'),
        history(3, 5, 'status_changed', '{"to":"Rejected with Unfortunately"}'),
        history(4, 2, 'status_changed', '{"data":{"status":" IGNored "}}'),
        history(4, 6, 'status_changed', '{"data":{"from":"Ignored","to":"Applied"}}'),
        history(5, 3, 'status_changed', '{"data":{"to":"Ignored"}}'),
        history(5, -1, 'status:Applied'),
        history(5, 11, 'status:Applied'),
        history(6, 7, 'status:Ignored by recruiter'),
        history(6, 10, 'status:Accepted Offer'),
        history(7, 8, 'status_changed', 'malformed JSON'),
        history(2, 4, 'status:Got Offer', user=OTHER_USER),
        history(8, 4, 'status:Applied', actor='system'),
    ]
    flat = report(monkeypatch, events, False)
    blocks = report(monkeypatch, events, True)
    expected = [(2, 0, 'Applied'), (3, 1, 'Applied'), (3, 5, 'Rejected with Unfortunately'),
                (4, 6, 'Applied'), (6, 7, 'Ignored by recruiter'), (7, 8, ''),
                (6, 10, 'Accepted Offer')]
    assert [(row['jobId'], row['timestamp'], row['status']) for row in flat] == [
        (str(UUID(int=job)), (START + timedelta(minutes=minute)).isoformat(), status)
        for job, minute, status in expected
    ]
    by_job = {}
    for row in flat:
        by_job.setdefault(row['jobId'], []).append({'status': row['status'], 'timestamp': row['timestamp']})
    assert [(block['jobId'], block['statuses']) for block in blocks] == list(by_job.items())


@pytest.mark.parametrize('aggregate', [False, True])
def test_ignored_only_returns_successful_empty_report(monkeypatch, aggregate):
    assert report(monkeypatch, [history(1, 5, 'status:\tIgNoReD ')], aggregate) == []
