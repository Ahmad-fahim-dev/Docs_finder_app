"""FastAPI application with DocFinder API endpoints."""
import logging
import time
from collections.abc import Awaitable, Callable
from contextlib import asynccontextmanager
from typing import Any
from uuid import uuid4

from fastapi import FastAPI, Request, Response
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from app.config import get_settings
from schemas import (
    EmbedRequest,
    EmbedResponse,
    ParseRequest,
    ParseResponse,
    RerankRequest,
    RerankResponse,
)

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s - %(name)s - %(levelname)s - %(message)s",
)
logger = logging.getLogger(__name__)

# Global embedding model (loaded at startup)
_embedding_model: Any = None
_groq_client: Any = None


def _get_embedding_model() -> Any:
    """Lazy load the fastembed model."""
    global _embedding_model
    if _embedding_model is None:
        try:
            from fastembed import TextEmbedding

            _embedding_model = TextEmbedding(model_name="BAAI/bge-small-en-v1.5")
            logger.info("Loaded embedding model: BAAI/bge-small-en-v1.5")
        except Exception as e:
            logger.error(f"Failed to load embedding model: {e}")
            raise
    return _embedding_model


def _get_groq_client() -> Any:
    """Lazy load the Groq client."""
    global _groq_client
    if _groq_client is None:
        try:
            from langchain_groq import ChatGroq
            from app.config import get_settings

            settings = get_settings()
            if settings.groq_api_key:
                _groq_client = ChatGroq(
                    groq_api_key=settings.groq_api_key,
                    model_name=settings.groq_fast_model,
                    temperature=0,
                    max_tokens=1024,
                )
                logger.info(f"Loaded Groq model: {settings.groq_fast_model}")
            else:
                logger.warning("GROQ_API_KEY not set, LLM features disabled")
        except Exception as e:
            logger.error(f"Failed to load Groq client: {e}")
    return _groq_client


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Application lifespan handler."""
    # Startup
    logger.info("Starting DocFinder API...")
    try:
        _get_embedding_model()
        _get_groq_client()
        logger.info("Startup complete")
    except Exception as e:
        logger.error(f"Startup failed: {e}")
    yield
    # Shutdown
    logger.info("Shutting down DocFinder API...")


def create_app() -> FastAPI:
    """Create the API application."""

    application = FastAPI(
        title="DocFinder API",
        version="0.1.0",
        lifespan=lifespan,
        docs_url="/docs",
        redoc_url="/redoc",
    )

    # CORS for Flutter app
    application.add_middleware(
        CORSMiddleware,
        allow_origins=["*"],
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    # Request ID middleware
    @application.middleware("http")
    async def add_request_id(
        request: Request, call_next: Callable[[Request], Awaitable[Response]]
    ) -> Response:
        request_id = request.headers.get("X-Request-ID", str(uuid4())[:8])
        start_time = time.time()
        response = await call_next(request)
        process_time = time.time() - start_time
        response.headers["X-Request-ID"] = request_id
        response.headers["X-Process-Time"] = f"{process_time:.4f}"
        logger.info(
            f"{request.method} {request.url.path} - {response.status_code} - {process_time:.4f}s - req_id={request_id}"
        )
        return response

    # Global exception handler
    @application.exception_handler(Exception)
    async def global_exception_handler(request: Request, exc: Exception):
        request_id = request.headers.get("X-Request-ID", "unknown")
        logger.exception(f"Unhandled error: {exc} - req_id={request_id}")
        return JSONResponse(
            status_code=500,
            content={"detail": "Internal server error", "request_id": request_id},
        )

    @application.get("/health", tags=["health"])
    def health() -> dict[str, Any]:
        """Report that the API process is responsive with feature status."""
        settings = get_settings()
        llm_configured = bool(settings.groq_api_key)
        embedding_model = "BAAI/bge-small-en-v1.5"

        return {
            "status": "ok",
            "llm_configured": llm_configured,
            "embedding_model": embedding_model,
            "embeddings_ready": True,
            "version": "0.1.0",
        }

    @application.post("/embed", response_model=EmbedResponse, tags=["embeddings"])
    async def embed(request: EmbedRequest) -> EmbedResponse:
        """Embed texts using fastembed."""
        try:
            model = _get_embedding_model()
            vectors = list(model.embed(request.texts))
            # Ensure vectors are unit length (fastembed returns normalized)
            dim = len(vectors[0]) if vectors else 384

            return EmbedResponse(
                model="BAAI/bge-small-en-v1.5",
                dim=dim,
                vectors=vectors,
            )
        except Exception as e:
            logger.error(f"Embedding failed: {e}")
            return JSONResponse(
                status_code=500,
                content={"detail": f"Embedding failed: {str(e)}"},
            )

    @application.post("/search/parse", response_model=ParseResponse, tags=["search"])
    async def parse_query(request: ParseRequest) -> ParseResponse:
        """Parse natural language query into structured search parameters."""
        settings = get_settings()
        groq_client = _get_groq_client()
        llm_used = False
        keywords = []
        file_types = []
        date_from = None
        date_to = None

        if groq_client and settings.groq_api_key:
            try:
                from langchain_core.messages import HumanMessage, SystemMessage

                system_prompt = """Extract search parameters from the user's query. Return JSON with:
- keywords: list of search terms (max 12, min 2 chars each)
- file_types: list of file extensions from [pdf, docx, txt, md, csv, pptx, xlsx]
- date_from: ISO date string (YYYY-MM-DD) or null
- date_to: ISO date string (YYYY-MM-DD) or null

Today is {today}. Interpret relative dates like "last week", "this month", "yesterday".
Only return valid JSON, no extra text."""

                messages = [
                    SystemMessage(content=system_prompt.format(today=request.today)),
                    HumanMessage(content=request.query),
                ]

                response = await groq_client.ainvoke(messages)
                import json

                parsed = json.loads(response.content)
                keywords = parsed.get("keywords", [])
                file_types = parsed.get("file_types", [])
                date_from = parsed.get("date_from")
                date_to = parsed.get("date_to")
                llm_used = True
            except Exception as e:
                logger.warning(f"LLM parse failed, using fallback: {e}")

        # Fallback: simple keyword extraction
        if not keywords:
            import re

            words = re.findall(r"\b\w{2,}\b", request.query.lower())
            stopwords = {
                "the",
                "a",
                "an",
                "and",
                "or",
                "but",
                "in",
                "on",
                "at",
                "to",
                "for",
                "of",
                "with",
                "by",
                "from",
                "my",
                "your",
                "our",
                "their",
                "this",
                "that",
                "these",
                "those",
                "is",
                "are",
                "was",
                "were",
                "be",
                "been",
                "being",
                "have",
                "has",
                "had",
                "do",
                "does",
                "did",
                "will",
                "would",
                "could",
                "should",
                "may",
                "might",
                "must",
                "can",
                "find",
                "search",
                "look",
                "show",
                "get",
            }
            keywords = [w for w in words if w not in stopwords][:12]

        return ParseResponse(
            keywords=keywords,
            file_types=file_types,
            date_from=date_from,
            date_to=date_to,
            llm_used=llm_used,
        )

    @application.post("/search/rerank", response_model=RerankResponse, tags=["search"])
    async def rerank(request: RerankRequest) -> RerankResponse:
        """Rerank candidates using LLM."""
        settings = get_settings()
        groq_client = _get_groq_client()
        llm_used = False
        results = []

        if groq_client and settings.groq_api_key and request.candidates:
            try:
                from langchain_core.messages import HumanMessage, SystemMessage

                candidate_list = "\n".join(
                    [
                        f"{c.id}: {c.name} ({c.ext}) - {c.snippet[:200]}"
                        for c in request.candidates
                    ]
                )

                system_prompt = """Rank the candidates by relevance to the query.
Return JSON with: results: [{id: int, relevance: 0-10, reason: string}]
relevance: 0=unrelated, 10=exactly what was asked.
Only return valid JSON, no extra text."""

                messages = [
                    SystemMessage(content=system_prompt),
                    HumanMessage(
                        content=f"Query: {request.query}\n\nCandidates:\n{candidate_list}"
                    ),
                ]

                response = await groq_client.ainvoke(messages)
                import json

                parsed = json.loads(response.content)
                raw_results = parsed.get("results", [])

                for r in raw_results:
                    results.append(
                        {
                            "id": r.get("id", 0),
                            "relevance": max(0, min(10, int(r.get("relevance", 5)))),
                            "reason": r.get("reason"),
                        }
                    )
                llm_used = True
            except Exception as e:
                logger.warning(f"LLM rerank failed, using default ranking: {e}")

        # Fallback: default ranking
        if not results:
            for i, c in enumerate(request.candidates):
                results.append(
                    {"id": c.id, "relevance": max(0, 10 - i), "reason": "Default ranking"}
                )

        return RerankResponse(
            results=[{"id": r["id"], "relevance": r["relevance"], "reason": r["reason"]} for r in results],
            llm_used=llm_used,
        )

    return application


app = create_app()