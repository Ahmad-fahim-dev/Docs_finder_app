"""Small FastAPI service embedded in the Android app."""

import re
import socket
import threading
import time
from datetime import date, datetime, timedelta
from typing import Any

import uvicorn
from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse

app = FastAPI(title="DocFinder on-device API", version="1.0.0", docs_url=None)

_lock = threading.Lock()
_server: uvicorn.Server | None = None
_server_thread: threading.Thread | None = None
_server_socket: socket.socket | None = None
_server_port: int | None = None

_stop_words = {
    "a", "an", "the", "my", "me", "of", "from", "in", "on", "for", "to",
    "and", "or", "with", "about", "show", "find", "get", "give", "all",
    "any", "last", "this", "that", "next", "month", "week", "year", "today",
    "yesterday", "file", "files", "document", "documents", "doc", "docs",
    "pdf", "word", "excel", "sheet", "spreadsheet", "powerpoint", "slides",
}

_file_type_terms = {
    "pdf": {"pdf"},
    "docx": {"word", "doc", "docx"},
    "xlsx": {"excel", "spreadsheet", "sheet", "xlsx"},
    "csv": {"csv", "spreadsheet", "sheet"},
    "pptx": {"powerpoint", "presentation", "slide", "slides", "ppt", "pptx"},
    "txt": {"txt", "text"},
    "md": {"markdown", "md"},
}


@app.get("/health")
async def health() -> dict[str, Any]:
    return {
        "status": "ok",
        "llm_configured": False,
        "embedding_model": "local BGE from Flutter",
        "embeddings_ready": True,
    }


@app.post("/search/parse")
async def parse_query(request: Request) -> JSONResponse:
    try:
        body = await request.json()
        query = body.get("query")
        today = date.fromisoformat(body.get("today", ""))
    except (AttributeError, TypeError, ValueError):
        return JSONResponse(
            status_code=422,
            content={"detail": "Expected a query and ISO-format local date."},
        )

    if not isinstance(query, str) or not query.strip() or len(query) > 300:
        return JSONResponse(
            status_code=422,
            content={"detail": "Query must contain 1 to 300 characters."},
        )

    words = re.findall(r"\w+", query.lower())
    format_words = set().union(*_file_type_terms.values())
    keywords: list[str] = []
    for word in words:
        if (
            len(word) >= 2
            and word not in _stop_words
            and word not in format_words
            and word not in keywords
        ):
            keywords.append(word)

    query_words = set(words)
    file_types = [
        extension
        for extension, terms in _file_type_terms.items()
        if query_words.intersection(terms)
    ]
    date_from, date_to = _date_range(query.lower(), today)

    return JSONResponse(
        content={
            "keywords": keywords[:12],
            "file_types": file_types,
            "date_from": date_from.isoformat() if date_from else None,
            "date_to": date_to.isoformat() if date_to else None,
            "llm_used": False,
        }
    )


@app.post("/search/rerank")
async def rerank(request: Request) -> JSONResponse:
    try:
        body = await request.json()
        query = body.get("query")
        candidates = body.get("candidates")
    except (AttributeError, TypeError, ValueError):
        return JSONResponse(status_code=422, content={"detail": "Invalid request."})

    if (
        not isinstance(query, str)
        or not query.strip()
        or not isinstance(candidates, list)
        or not 1 <= len(candidates) <= 20
    ):
        return JSONResponse(
            status_code=422,
            content={"detail": "Expected a query and 1 to 20 candidates."},
        )

    query_terms = {
        word for word in re.findall(r"\w+", query.lower()) if word not in _stop_words
    }
    ranked = []
    for candidate in candidates:
        if not isinstance(candidate, dict) or not isinstance(candidate.get("id"), int):
            return JSONResponse(
                status_code=422,
                content={"detail": "Each candidate must have an integer id."},
            )
        text = f"{candidate.get('name', '')} {candidate.get('snippet', '')}".lower()
        matches = sum(term in text for term in query_terms)
        ranked.append(
            {
                "id": candidate["id"],
                "relevance": min(10, matches * 3),
                "reason": "Matches the query text" if matches else None,
            }
        )
    ranked.sort(key=lambda result: -result["relevance"])
    return JSONResponse(content={"results": ranked, "llm_used": False})


def _date_range(query: str, today: date) -> tuple[date | None, date | None]:
    if "yesterday" in query:
        yesterday = today - timedelta(days=1)
        return yesterday, yesterday
    if re.search(r"\btoday\b", query):
        return today, today
    if "last week" in query:
        this_monday = today - timedelta(days=today.weekday())
        last_sunday = this_monday - timedelta(days=1)
        return last_sunday - timedelta(days=6), last_sunday
    if "this week" in query:
        return today - timedelta(days=today.weekday()), today
    if "last month" in query:
        first_this_month = today.replace(day=1)
        last_day_previous = first_this_month - timedelta(days=1)
        return last_day_previous.replace(day=1), last_day_previous
    if "this month" in query:
        return today.replace(day=1), today
    if "last year" in query:
        return date(today.year - 1, 1, 1), date(today.year - 1, 12, 31)

    match = re.search(r"\b(20\d{2}-\d{2}-\d{2})\b", query)
    if match:
        try:
            selected = datetime.strptime(match.group(1), "%Y-%m-%d").date()
        except ValueError:
            return None, None
        return selected, selected
    return None, None


def start_server() -> int:
    """Start Uvicorn on an ephemeral loopback-only port and return its port."""
    global _server, _server_thread, _server_socket, _server_port

    with _lock:
        if (
            _server_thread is not None
            and _server_thread.is_alive()
            and _server is not None
            and _server_socket is not None
            and _server_port is not None
        ):
            server = _server
            thread = _server_thread
            server_socket = _server_socket
            port = _server_port
        else:
            server_socket = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
            server_socket.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            server_socket.bind(("127.0.0.1", 0))
            server_socket.listen(socket.SOMAXCONN)
            server_socket.setblocking(False)

            server = uvicorn.Server(
                uvicorn.Config(
                    app,
                    host="127.0.0.1",
                    port=server_socket.getsockname()[1],
                    log_level="error",
                    access_log=False,
                )
            )
            thread = threading.Thread(
                target=server.run,
                kwargs={"sockets": [server_socket]},
                name="docfinder-fastapi",
                daemon=True,
            )
            _server = server
            _server_thread = thread
            _server_socket = server_socket
            _server_port = server_socket.getsockname()[1]
            port = _server_port
            thread.start()

    deadline = time.monotonic() + 10
    while time.monotonic() < deadline:
        if server.started:
            return port
        if not thread.is_alive():
            break
        time.sleep(0.05)

    stop_server()
    raise RuntimeError("The embedded FastAPI service did not start.")


def stop_server() -> None:
    global _server, _server_thread, _server_socket, _server_port

    with _lock:
        server = _server
        thread = _server_thread
        server_socket = _server_socket
        if server is None:
            return
        server.should_exit = True

    if thread is not None:
        thread.join(timeout=3)
    if thread is not None and thread.is_alive():
        raise RuntimeError("The embedded FastAPI service did not stop.")
    if server_socket is not None:
        server_socket.close()

    with _lock:
        _server = None
        _server_thread = None
        _server_socket = None
        _server_port = None
