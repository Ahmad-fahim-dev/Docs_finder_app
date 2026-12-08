from datetime import date

from fastapi.testclient import TestClient

from mobile.mobile_api import _date_range, app

client = TestClient(app)


def test_health_uses_bundled_flutter_embedding_model():
    response = client.get("/health")

    assert response.status_code == 200
    assert response.json()["status"] == "ok"
    assert response.json()["llm_configured"] is False
    assert response.json()["embeddings_ready"] is True


def test_parse_extracts_keywords_file_types_and_last_month():
    response = client.post(
        "/search/parse",
        json={"query": "find my electricity bill csv last month", "today": "2026-12-02"},
    )

    assert response.status_code == 200
    assert response.json() == {
        "keywords": ["electricity", "bill"],
        "file_types": ["csv"],
        "date_from": "2026-11-01",
        "date_to": "2026-11-30",
        "llm_used": False,
    }


def test_parse_rejects_bad_query_or_date():
    empty_query = client.post(
        "/search/parse",
        json={"query": " ", "today": "2026-12-02"},
    )
    invalid_date = client.post(
        "/search/parse",
        json={"query": "invoice", "today": "not-a-date"},
    )

    assert empty_query.status_code == 422
    assert invalid_date.status_code == 422


def test_rerank_scores_candidate_text_without_external_services():
    response = client.post(
        "/search/rerank",
        json={
            "query": "electricity bill",
            "candidates": [
                {"id": 1, "name": "notes.txt", "snippet": "meeting notes"},
                {"id": 2, "name": "bill.pdf", "snippet": "electricity payment"},
            ],
        },
    )

    assert response.status_code == 200
    result = response.json()
    assert result["llm_used"] is False
    assert [item["id"] for item in result["results"]] == [2, 1]


def test_last_week_range_uses_monday_through_sunday():
    assert _date_range("last week", date(2026, 12, 2)) == (
        date(2026, 11, 23),
        date(2026, 11, 29),
    )
