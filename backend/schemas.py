"""Request and response models for the DocFinder API."""
from datetime import date
from typing import Literal

from pydantic import BaseModel, Field, field_validator, model_validator

ALLOWED_TYPES = {"pdf", "docx", "txt", "md", "csv", "pptx", "xlsx"}


# ---------- /search/parse ----------
class ParseRequest(BaseModel):
    query: str = Field(min_length=1, max_length=300)
    today: date  # the phone's local date, e.g. "2026-11-28"


class ParsedQuery(BaseModel):
    """What the app needs to run its local SQLite search."""

    keywords: list[str] = Field(default_factory=list)
    file_types: list[str] = Field(default_factory=list)
    date_from: date | None = None
    date_to: date | None = None

    @field_validator("keywords", mode="before")
    @classmethod
    def _clean_keywords(cls, value):
        seen: list[str] = []
        for word in value or []:
            word = str(word).strip().lower()
            if len(word) >= 2 and word not in seen:
                seen.append(word)
        return seen[:12]

    @field_validator("file_types", mode="before")
    @classmethod
    def _clean_types(cls, value):
        types: list[str] = []
        for item in value or []:
            ext = str(item).strip().lower().lstrip(".")
            if ext in ALLOWED_TYPES and ext not in types:
                types.append(ext)
        return types

    @model_validator(mode="after")
    def _order_dates(self):
        if self.date_from and self.date_to and self.date_from > self.date_to:
            self.date_from, self.date_to = self.date_to, self.date_from
        return self


class ParseResponse(ParsedQuery):
    llm_used: bool


# ---------- /search/rerank ----------
class Candidate(BaseModel):
    id: int
    name: str = Field(max_length=300)
    ext: str = Field(default="", max_length=10)
    snippet: str = Field(default="", max_length=600)


class RerankRequest(BaseModel):
    query: str = Field(min_length=1, max_length=300)
    candidates: list[Candidate] = Field(min_length=1, max_length=20)


class RankedItem(BaseModel):
    id: int
    relevance: int = 5  # 0 = unrelated, 10 = exactly what was asked
    reason: str | None = None

    @field_validator("relevance", mode="before")
    @classmethod
    def _clamp(cls, value):
        try:
            return max(0, min(10, int(value)))
        except (TypeError, ValueError):
            return 0


class RerankOutput(BaseModel):
    """Shape the LLM must return."""

    results: list[RankedItem] = Field(default_factory=list)


class RerankResponse(BaseModel):
    results: list[RankedItem]
    llm_used: bool


# ---------- /embed ----------
class EmbedRequest(BaseModel):
    texts: list[str] = Field(min_length=1, max_length=32)
    kind: Literal["passage", "query"] = "passage"  # documents = passage, the user's search = query

    @field_validator("texts")
    @classmethod
    def _cut_long_texts(cls, value):
        return [text[:2000] for text in value]  # the model only reads the start anyway


class EmbedResponse(BaseModel):
    model: str
    dim: int
    vectors: list[list[float]]  # unit length, so "similarity" = dot product
