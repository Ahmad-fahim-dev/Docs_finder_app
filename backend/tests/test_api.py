"""Test fixtures for DocFinder API tests."""
import os
import tempfile
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from app import main as app_module
from app.config import get_settings
from app.main import create_app


@pytest.fixture(scope="session")
def app():
    """Create test app."""
    os.environ["GROQ_API_KEY"] = ""
    get_settings.cache_clear()
    return create_app()


@pytest.fixture(autouse=True)
def isolate_optional_services(monkeypatch, app):
    """Keep tests offline and independent of credentials in backend/.env."""
    monkeypatch.setenv("GROQ_API_KEY", "")
    get_settings.cache_clear()
    monkeypatch.setattr(app_module, "_get_groq_client", lambda: None)
    monkeypatch.setattr(
        app_module,
        "_get_embedding_model",
        lambda: type(
            "FakeEmbeddingModel",
            (),
            {"embed": lambda self, texts: [[1.0] + [0.0] * 383 for _ in texts]},
        )(),
    )


@pytest.fixture(scope="session")
def client(app):
    """Create test client."""
    return TestClient(app)


@pytest.fixture
def sample_texts():
    """Sample texts for embedding tests."""
    return [
        "This is a test document about lease agreements.",
        "Another document discussing rental deposits and terms.",
        "A third document about property management.",
    ]


@pytest.fixture
def sample_candidates():
    """Sample candidates for rerank tests."""
    from schemas import Candidate

    return [
        Candidate(id=0, name="Lease_Agreement.pdf", ext="pdf", snippet="Security deposit of $2000 due at signing"),
        Candidate(id=1, name="Receipt.docx", ext="docx", snippet="Payment received for monthly rent"),
        Candidate(id=2, name="Notes.txt", ext="txt", snippet="Remember to renew lease by December"),
    ]


class TestHealth:
    """Health endpoint tests."""

    def test_health_returns_ok(self, client):
        response = client.get("/health")
        assert response.status_code == 200
        data = response.json()
        assert data["status"] == "ok"
        assert "embedding_model" in data
        assert "llm_configured" in data
        assert "embeddings_ready" in data


class TestEmbed:
    """Embedding endpoint tests."""

    def test_embed_single_text(self, client, sample_texts):
        response = client.post("/embed", json={"texts": [sample_texts[0]], "kind": "passage"})
        assert response.status_code == 200
        data = response.json()
        assert data["model"] == "BAAI/bge-small-en-v1.5"
        assert data["dim"] == 384
        assert len(data["vectors"]) == 1
        assert len(data["vectors"][0]) == 384

    def test_embed_multiple_texts(self, client, sample_texts):
        response = client.post("/embed", json={"texts": sample_texts, "kind": "passage"})
        assert response.status_code == 200
        data = response.json()
        assert len(data["vectors"]) == 3
        for vec in data["vectors"]:
            assert len(vec) == 384

    def test_embed_query_kind(self, client, sample_texts):
        response = client.post("/embed", json={"texts": sample_texts, "kind": "query"})
        assert response.status_code == 200
        data = response.json()
        assert len(data["vectors"]) == 3

    def test_embed_empty_fails(self, client):
        response = client.post("/embed", json={"texts": [], "kind": "passage"})
        assert response.status_code == 422  # Validation error

    def test_embed_too_many_texts_fails(self, client):
        response = client.post("/embed", json={"texts": ["a"] * 33, "kind": "passage"})
        assert response.status_code == 422  # Validation error (max 32)


class TestParseQuery:
    """Query parsing endpoint tests."""

    def test_parse_simple_query(self, client):
        response = client.post(
            "/search/parse",
            json={"query": "find my lease deposit", "today": "2026-11-28"},
        )
        assert response.status_code == 200
        data = response.json()
        assert "keywords" in data
        assert "file_types" in data
        assert "date_from" in data
        assert "date_to" in data
        assert "llm_used" in data
        assert isinstance(data["keywords"], list)
        assert len(data["keywords"]) > 0

    def test_parse_query_with_file_type(self, client):
        response = client.post(
            "/search/parse",
            json={"query": "find pdf lease", "today": "2026-11-28"},
        )
        assert response.status_code == 200
        data = response.json()
        assert "pdf" in data["keywords"]

    def test_parse_empty_query_fails(self, client):
        response = client.post(
            "/search/parse", json={"query": "", "today": "2026-11-28"}
        )
        assert response.status_code == 422  # Validation error

    def test_parse_long_query_fails(self, client):
        response = client.post(
            "/search/parse", json={"query": "a" * 301, "today": "2026-11-28"}
        )
        assert response.status_code == 422  # Validation error


class TestRerank:
    """Rerank endpoint tests."""

    def test_rerank_with_candidates(self, client, sample_candidates):
        response = client.post(
            "/search/rerank",
            json={
                "query": "lease deposit terms",
                "candidates": [c.model_dump() for c in sample_candidates],
            },
        )
        assert response.status_code == 200
        data = response.json()
        assert "results" in data
        assert "llm_used" in data
        assert len(data["results"]) == 3
        for r in data["results"]:
            assert "id" in r
            assert "relevance" in r
            assert 0 <= r["relevance"] <= 10

    def test_rerank_empty_candidates_fails(self, client):
        response = client.post(
            "/search/rerank", json={"query": "test", "candidates": []}
        )
        assert response.status_code == 422  # Validation error (min_length=1)

    def test_rerank_too_many_candidates_fails(self, client, sample_candidates):
        many = sample_candidates * 10  # 30 candidates
        response = client.post(
            "/search/rerank",
            json={"query": "test", "candidates": [c.model_dump() for c in many]},
        )
        assert response.status_code == 422  # Validation error (max_length=20)