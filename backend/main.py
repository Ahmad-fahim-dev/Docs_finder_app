"""DocFinder API: a tiny FastAPI backend that adds AI to the phone's local search.

It stores nothing. Documents, text and vectors stay in the SQLite database on the phone.
Run:  python -m uvicorn main:app --host 0.0.0.0 --port 8000
Docs: http://127.0.0.1:8000/docs
"""
import asyncio
import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware

import embeddings
import llm
from schemas import (
    EmbedRequest,
    EmbedResponse,
    ParseRequest,
    ParseResponse,
    RerankRequest,
    RerankResponse,
)

logging.basicConfig(level=logging.INFO)
if not llm.llm_configured():
    logging.getLogger("docfinder").warning(
        "GROQ_API_KEY is not set: running in fallback mode (no LLM). Add it to .env."
    )


@asynccontextmanager
async def lifespan(_app: FastAPI):
    await asyncio.to_thread(embeddings.load)  # downloads the model on the very first start
    yield


app = FastAPI(title="DocFinder API", version="2.0.0", lifespan=lifespan)

# CORS for Flutter web
app.add_middleware(
    CORSMiddleware,
    allow_origins=["http://localhost:3000", "http://127.0.0.1:3000", "http://localhost:8080", "http://127.0.0.1:8080", "*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/health")
async def health():
    return {
        "status": "ok",
        "llm_configured": llm.llm_configured(),
        "embedding_model": embeddings.EMBED_MODEL,
        "embeddings_ready": embeddings.is_ready(),
    }


@app.post("/embed", response_model=EmbedResponse)
async def embed(req: EmbedRequest):
    """Turn up to 32 texts into vectors (AI 'meaning numbers'). Nothing is stored."""
    try:
        vectors = await asyncio.to_thread(embeddings.embed, req.texts, req.kind)
    except Exception as exc:  # noqa: BLE001
        logging.getLogger("docfinder").error("embed failed: %s", type(exc).__name__)
        raise HTTPException(status_code=503, detail="Embedding model is not available") from exc
    return EmbedResponse(model=embeddings.EMBED_MODEL, dim=len(vectors[0]), vectors=vectors)


@app.post("/search/parse", response_model=ParseResponse)
async def parse(req: ParseRequest):
    """Turn 'electricity bill pdf last month' into keywords + file types + dates."""
    parsed, used = await llm.parse_query(req.query, req.today)
    return ParseResponse(**parsed.model_dump(), llm_used=used)


@app.post("/search/rerank", response_model=RerankResponse)
async def rerank(req: RerankRequest):
    """Order up to 20 local results by relevance and say why each one matched."""
    results, used = await llm.rerank(req.query, req.candidates)
    return RerankResponse(results=results, llm_used=used)
