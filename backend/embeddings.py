"""AI embeddings: turn text into vectors so the app can search by meaning.

A small model runs on the backend's CPU (fastembed). Nothing is stored here: the app saves
the vectors in its own SQLite database. The first start downloads the model (about 70 MB)
into MODEL_CACHE_DIR, so the first start needs internet.
"""
import logging
import os
from functools import lru_cache

import numpy as np

log = logging.getLogger("docfinder")

EMBED_MODEL = os.getenv("EMBED_MODEL", "BAAI/bge-small-en-v1.5")  # 384 numbers per text
MODEL_CACHE_DIR = os.getenv("MODEL_CACHE_DIR", "models")


@lru_cache(maxsize=1)
def _model():
    # Imported here so the rest of the API still starts if fastembed has a problem.
    from fastembed import TextEmbedding

    return TextEmbedding(model_name=EMBED_MODEL, cache_dir=MODEL_CACHE_DIR)


def load() -> bool:
    """Load the model now (called once at startup). Never raises."""
    try:
        _model()
        return True
    except Exception as exc:  # noqa: BLE001
        log.error("Embedding model could not be loaded (%s). /embed will return 503.", type(exc).__name__)
        return False


def is_ready() -> bool:
    return _model.cache_info().currsize == 1


def embed(texts: list[str], kind: str) -> list[list[float]]:
    """Return one unit-length vector per text. kind is 'passage' (documents) or 'query'."""
    texts = [t if t.strip() else " " for t in texts]
    model = _model()
    raw = model.query_embed(texts) if kind == "query" else model.passage_embed(texts)
    vectors = np.array(list(raw), dtype=np.float32)
    norms = np.linalg.norm(vectors, axis=1, keepdims=True)
    norms[norms == 0] = 1.0
    # float64 before rounding keeps the JSON short (0.6 instead of 0.6000000238418579)
    return np.round((vectors / norms).astype(np.float64), 5).tolist()
