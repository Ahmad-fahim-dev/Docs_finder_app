"""Tests for the DocFinder backend API (no real Groq or real embedding model)."""
import numpy as np
import pytest
from fastapi.testclient import TestClient
from langchain_core.runnables import RunnableLambda

import embeddings
import llm
import main as main_module
from main import app
from schemas import ParsedQuery, RerankOutput

client = TestClient(app)


from functools import lru_cache


def _fake_model():
    class FakeModel:
        def passage_embed(self, texts):
            return np.array([[float(i + 1)] * 4 for i in range(len(texts))], dtype=np.float32)

        def query_embed(self, texts):
            return np.array([[float(i + 1)] * 4 for i in range(len(texts))], dtype=np.float32)

    return FakeModel()


@pytest.fixture(autouse=True)
def _reset(monkeypatch):
    monkeypatch.setattr(llm, "GROQ_API_KEY", "")

    @lru_cache(maxsize=1)
    def _m():
        return _fake_model()

    monkeypatch.setattr(embeddings, "_model", _m)
    yield


def test_health():
    resp = client.get("/health")
    assert resp.status_code == 200
    data = resp.json()
    assert data["status"] == "ok"
    assert data["embeddings_ready"] is False


def test_parse_no_key():
    resp = client.post("/search/parse", json={"query": "hello world", "today": "2026-11-28"})
    assert resp.status_code == 200
    data = resp.json()
    assert data["llm_used"] is False
    assert "hello" in data["keywords"] or "world" in data["keywords"]
    assert data["file_types"] == []
    assert data["date_from"] is None
    assert data["date_to"] is None


def test_parse_fake_llm(monkeypatch):
    def fake_invoke(inputs):
        return ParsedQuery(keywords=["syn"], file_types=["PDF", ".docx", "zzz"], date_from="2026-11-30", date_to="2026-11-01")

    monkeypatch.setattr(llm, "GROQ_API_KEY", "fake")
    monkeypatch.setattr(llm, "_parse_chain", lambda: RunnableLambda(lambda x: fake_invoke(x)))
    resp = client.post("/search/parse", json={"query": "electricity bill", "today": "2026-11-28"})
    assert resp.status_code == 200
    data = resp.json()
    assert data["llm_used"] is True
    # user's own words first
    assert data["keywords"][0] in ("electricity", "bill")
    assert "syn" in data["keywords"]
    # types lowercased, dots removed, unknown dropped
    assert "pdf" in data["file_types"]
    assert "docx" in data["file_types"]
    assert "zzz" not in data["file_types"]
    # dates swapped
    assert data["date_from"] == "2026-11-01"
    assert data["date_to"] == "2026-11-30"


def test_parse_fake_llm_raises(monkeypatch):
    def raising(x):
        raise RuntimeError("boom")

    monkeypatch.setattr(llm, "GROQ_API_KEY", "fake")
    monkeypatch.setattr(llm, "_parse_chain", lambda: RunnableLambda(raising))
    resp = client.post("/search/parse", json={"query": "hello", "today": "2026-11-28"})
    assert resp.status_code == 200
    assert resp.json()["llm_used"] is False


def test_parse_validation():
    r1 = client.post("/search/parse", json={"query": "", "today": "2026-11-28"})
    assert r1.status_code == 422
    r2 = client.post("/search/parse", json={"query": "x", "today": "not-a-date"})
    assert r2.status_code == 422


def test_rerank_clean(monkeypatch):
    def fake_invoke(inputs):
        return RerankOutput(results=[
            {"id": 999, "relevance": 15, "reason": "x"},
            {"id": 1, "relevance": 5, "reason": "a"},
            {"id": 1, "relevance": 3, "reason": "dup"},
        ])

    monkeypatch.setattr(llm, "GROQ_API_KEY", "fake")
    monkeypatch.setattr(llm, "_rerank_chain", lambda: RunnableLambda(fake_invoke))
    cands = [{"id": 1, "name": "a.pdf", "ext": "pdf", "snippet": "s"}, {"id": 2, "name": "b.pdf", "ext": "pdf", "snippet": "s2"}]
    resp = client.post("/search/rerank", json={"query": "q", "candidates": cands})
    assert resp.status_code == 200
    data = resp.json()
    assert data["llm_used"] is True
    ids = [r["id"] for r in data["results"]]
    # unknown id dropped, duplicate dropped, skipped appended
    assert 999 not in ids
    assert ids.count(1) == 1
    assert 2 in ids
    # relevance clamped
    r1 = next(r for r in data["results"] if r["id"] == 1)
    assert 0 <= r1["relevance"] <= 10
    # best first
    assert data["results"][0]["relevance"] >= data["results"][-1]["relevance"]


def test_rerank_raises_and_21(monkeypatch):
    def raising(x):
        raise RuntimeError("boom")

    monkeypatch.setattr(llm, "GROQ_API_KEY", "fake")
    monkeypatch.setattr(llm, "_rerank_chain", lambda: RunnableLambda(raising))
    cands = [{"id": i, "name": f"{i}.pdf", "ext": "pdf", "snippet": "s"} for i in range(1, 4)]
    resp = client.post("/search/rerank", json={"query": "q", "candidates": cands})
    assert resp.status_code == 200
    assert resp.json()["llm_used"] is False
    # 21 candidates -> 422
    cands21 = [{"id": i, "name": f"{i}.pdf", "ext": "pdf", "snippet": "s"} for i in range(1, 22)]
    resp2 = client.post("/search/rerank", json={"query": "q", "candidates": cands21})
    assert resp2.status_code == 422


def test_embed_fake():
    # monkeypatch embeddings._model already set via fixture; but ensure unit-length
    texts = ["", "a" * 9000]
    resp = client.post("/embed", json={"texts": texts, "kind": "passage"})
    assert resp.status_code == 200
    data = resp.json()
    assert data["dim"] == 4
    assert len(data["vectors"]) == 2
    # unit length
    for v in data["vectors"]:
        norm = sum(x * x for x in v) ** 0.5
        assert abs(norm - 1.0) < 1e-4
    # query path used for kind query (just status)
    resp2 = client.post("/embed", json={"texts": ["q"], "kind": "query"})
    assert resp2.status_code == 200


def test_embed_validation_and_503(monkeypatch):
    # 33 texts
    resp = client.post("/embed", json={"texts": ["x"] * 33, "kind": "passage"})
    assert resp.status_code == 422
    # empty list
    resp2 = client.post("/embed", json={"texts": [], "kind": "passage"})
    assert resp2.status_code == 422
    # unknown kind
    resp3 = client.post("/embed", json={"texts": ["x"], "kind": "foo"})
    assert resp3.status_code == 422
    # model raises -> 503
    def raising_model():
        class M:
            def passage_embed(self, texts):
                raise RuntimeError("boom")

            def query_embed(self, texts):
                raise RuntimeError("boom")

        return M()

    monkeypatch.setattr(embeddings, "_model", lambda: raising_model())
    if hasattr(embeddings._model, "cache_clear"):
        embeddings._model.cache_clear()
    resp4 = client.post("/embed", json={"texts": ["x"], "kind": "passage"})
    assert resp4.status_code == 503


def test_prompts_format():
    # braces in user text should not break formatting
    p = llm.PARSE_PROMPT.format(today="2026-11-28", weekday="Friday", query="find {braces} file")
    assert "braces" in p or "{" in p
    r = llm.RERANK_PROMPT.format(query="q {x}", candidates="c")
    assert r is not None
