from datetime import datetime, timedelta
from uuid import UUID, uuid4

import requests


def test_reports_omit_transitions_to_ignored(base_url, user_headers, system_headers, request):
    jobs_url = f"{base_url}/api/jobs"
    token = f"status-report-{uuid4().hex}"
    start = datetime.utcnow() - timedelta(minutes=5)
    fixtures = {}
    expected = {}

    def set_status(job_url, headers, status):
        response = requests.put(f"{job_url}/status", headers=headers, json={"status": status}, timeout=15)
        assert response.status_code == 200
        assert response.json()["status"] == status

    for label, writes, remaining in (
        ("ignored-only", ["Ignored"], []),
        ("applied-then-ignored", ["Applied", "Ignored"], ["Applied"]),
        ("rejected", ["Applied", "Rejected with Unfortunately"], ["Applied", "Rejected with Unfortunately"]),
        ("ignored-then-applied", ["iGnOrEd", "Applied"], ["Applied"]),
    ):
        title = f"{token}-{label}"
        url = f"https://example.com/jobs/{title}"
        response = requests.post(jobs_url, headers=user_headers, timeout=15, json={
            "url": url, "title": title, "foundOn": "integration-test",
            "hiringCompanyName": "Ehestifter Integration Test",
        })
        assert response.status_code in (200, 201)
        job_id = str(UUID(response.json()["id"]))
        job_url = f"{jobs_url}/{job_id}"

        def cleanup(job_url=job_url):
            response = requests.delete(job_url, headers=system_headers, timeout=15)
            assert response.status_code == 200

        request.addfinalizer(cleanup)
        fixtures[title] = (job_id, url)
        if remaining:
            expected[title] = remaining
        for status in writes:
            set_status(job_url, user_headers, status)

    end = datetime.utcnow() + timedelta(minutes=5)

    def fixture_items(aggregate, headers):
        response = requests.get(f"{jobs_url}/reports/status", headers=headers, timeout=15, params={
            "start": start.isoformat(), "end": end.isoformat(), "aggregate": str(aggregate),
        })
        assert response.status_code == 200
        payload = response.json()
        assert payload["aggregate"] is aggregate
        ids = {job_id for job_id, _ in fixtures.values()}
        urls = {url for _, url in fixtures.values()}
        for item in payload["items"]:
            title = item["jobTitle"]
            if title in fixtures or item["jobId"] in ids or item["url"] in urls:
                assert (item["jobId"], item["url"]) == fixtures[title]
                yield item

    flat = list(fixture_items(False, user_headers))
    timestamps = [datetime.fromisoformat(item["timestamp"]) for item in flat]
    assert timestamps == sorted(timestamps)
    assert all(start <= ts <= end for ts in timestamps)
    by_title = {}
    for item in flat:
        by_title.setdefault(item["jobTitle"], []).append({"status": item["status"], "timestamp": item["timestamp"]})
    assert {title: [event["status"] for event in events] for title, events in by_title.items()} == expected

    blocks = list(fixture_items(True, user_headers))
    assert [(block["jobTitle"], block["statuses"]) for block in blocks] == list(by_title.items())

    # The report does not require the reader to have any stored job statuses.
    # A distinct synthetic user must not see the original user's events.
    other_headers = type(user_headers)(user_headers)
    other_headers["X-User-Id"] = str(uuid4())
    assert list(fixture_items(False, other_headers)) == []
    assert list(fixture_items(True, other_headers)) == []
