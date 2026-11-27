"""Application settings loaded from environment variables."""

from functools import lru_cache

from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """Runtime configuration; secrets are never logged."""

    app_env: str = "development"
    supabase_url: str = ""
    supabase_jwks_url: str = ""
    supabase_anon_key: str = ""
    supabase_service_role_key: str = ""
    supabase_jwt_mode: str = "jwks"
    supabase_jwks_cache_ttl_seconds: int = Field(default=300, ge=1)
    supabase_jwt_secret: str = ""
    groq_api_key: str = ""
    groq_fast_model: str = "openai/gpt-oss-20b"
    groq_strong_model: str = "openai/gpt-oss-120b"

    model_config = SettingsConfigDict(env_file=".env", extra="ignore")


@lru_cache
def get_settings() -> Settings:
    """Return one cached settings instance per process."""

    return Settings()
