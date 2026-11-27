"""Supabase access-token verification for protected API routes."""

from functools import lru_cache
from typing import Annotated, Any

import jwt
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from jwt import PyJWKClient, PyJWKClientError

from app.config import Settings, get_settings

_bearer = HTTPBearer(auto_error=False)


@lru_cache(maxsize=16)
def _jwks_client(url: str, cache_ttl_seconds: int) -> PyJWKClient:
    """Share a cached JWKS client per endpoint and cache lifetime."""

    return PyJWKClient(
        url,
        cache_jwk_set=True,
        lifespan=cache_ttl_seconds,
        timeout=5,
    )


def _jwks_url(settings: Settings) -> str:
    if settings.supabase_jwks_url:
        return settings.supabase_jwks_url
    if settings.supabase_url:
        return f"{settings.supabase_url.rstrip('/')}/auth/v1/.well-known/jwks.json"
    raise ValueError("Supabase JWKS URL is not configured")


def _decode_token(token: str, settings: Settings) -> dict[str, Any]:
    mode = settings.supabase_jwt_mode.lower()
    if mode == "jwks":
        key = _jwks_client(
            _jwks_url(settings), settings.supabase_jwks_cache_ttl_seconds
        ).get_signing_key_from_jwt(token)
        claims = jwt.decode(
            token,
            key.key,
            algorithms=["ES256"],
            audience="authenticated",
            options={"require": ["exp", "sub", "aud"]},
        )
    elif mode == "hs256":
        if not settings.supabase_jwt_secret:
            raise ValueError("Supabase JWT secret is not configured")
        if len(settings.supabase_jwt_secret.encode("utf-8")) < 32:
            raise ValueError("Supabase JWT secret must contain at least 32 bytes")
        claims = jwt.decode(
            token,
            settings.supabase_jwt_secret,
            algorithms=["HS256"],
            audience="authenticated",
            options={"require": ["exp", "sub", "aud"]},
        )
    else:
        raise ValueError("Unsupported Supabase JWT mode")
    if not isinstance(claims.get("sub"), str) or not claims["sub"]:
        raise jwt.InvalidTokenError("Missing subject")
    return claims


def get_current_user(
    credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(_bearer)],
    settings: Annotated[Settings, Depends(get_settings)],
) -> str:
    """Return the verified Supabase subject or reject the request with 401."""

    if credentials is None or credentials.scheme.lower() != "bearer":
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Not authenticated",
            headers={"WWW-Authenticate": "Bearer"},
        )
    try:
        return str(_decode_token(credentials.credentials, settings)["sub"])
    except (jwt.PyJWTError, PyJWKClientError, ValueError):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid authentication credentials",
            headers={"WWW-Authenticate": "Bearer"},
        ) from None
