"""JWT verification tests; no Supabase or network access is used."""

import json
from datetime import UTC, datetime, timedelta
from typing import Any

import jwt
import pytest
from cryptography.hazmat.primitives.asymmetric import ec
from fastapi import Depends, FastAPI
from fastapi.testclient import TestClient
from jwt import PyJWK, PyJWKClientError

from app.config import Settings, get_settings
from app.security import _jwks_client, get_current_user

HS_SECRET = "test-only-secret-with-sufficient-length"


def _claims(**overrides: Any) -> dict[str, Any]:
    claims: dict[str, Any] = {
        "sub": "user-123",
        "aud": "authenticated",
        "iat": datetime.now(UTC),
        "exp": datetime.now(UTC) + timedelta(minutes=5),
    }
    claims.update(overrides)
    return claims


def _settings(**values: Any) -> Settings:
    """Keep unit tests isolated from backend/.env and user-specific values."""

    return Settings.model_validate(values)


def _public_jwk(private_key: Any, kid: str = "test-key") -> PyJWK:
    jwk_data = json.loads(jwt.algorithms.ECAlgorithm.to_jwk(private_key.public_key()))
    return PyJWK.from_dict({**jwk_data, "kid": kid})


def _jwks_test_client(monkeypatch: pytest.MonkeyPatch, key: PyJWK | Exception) -> None:
    class FakeClient:
        def get_signing_key_from_jwt(self, token: str) -> PyJWK:
            if isinstance(key, Exception):
                raise key
            return key

    monkeypatch.setattr("app.security._jwks_client", lambda _url, _ttl: FakeClient())


def _app_client(settings: Settings) -> TestClient:
    app = FastAPI()
    app.dependency_overrides[get_settings] = lambda: settings

    @app.get("/protected")
    def protected(user_id: str = Depends(get_current_user)) -> dict[str, str]:
        return {"user_id": user_id}

    return TestClient(app)


def test_jwks_valid_es256_token_returns_subject(monkeypatch: pytest.MonkeyPatch) -> None:
    private_key = ec.generate_private_key(ec.SECP256R1())
    public_jwk = _public_jwk(private_key)
    token = jwt.encode(_claims(), private_key, algorithm="ES256", headers={"kid": "test-key"})
    _jwks_test_client(monkeypatch, public_jwk)
    response = _app_client(_settings(supabase_jwks_url="https://example.test/jwks")).get(
        "/protected", headers={"Authorization": f"Bearer {token}"}
    )
    assert response.status_code == 200
    assert response.json() == {"user_id": "user-123"}


@pytest.mark.parametrize(
    "claims",
    [
        _claims(exp=datetime.now(UTC) - timedelta(minutes=1)),
        _claims(aud="other"),
        _claims(sub=""),
    ],
)
def test_jwks_rejects_invalid_claims(
    monkeypatch: pytest.MonkeyPatch, claims: dict[str, Any]
) -> None:
    private_key = ec.generate_private_key(ec.SECP256R1())
    token = jwt.encode(claims, private_key, algorithm="ES256", headers={"kid": "test-key"})
    _jwks_test_client(monkeypatch, _public_jwk(private_key))
    response = _app_client(_settings(supabase_jwks_url="https://example.test/jwks")).get(
        "/protected", headers={"Authorization": f"Bearer {token}"}
    )
    assert response.status_code == 401


def test_jwks_rejects_tampered_signature(monkeypatch: pytest.MonkeyPatch) -> None:
    private_key = ec.generate_private_key(ec.SECP256R1())
    token = jwt.encode(_claims(), private_key, algorithm="ES256", headers={"kid": "test-key"})
    parts = token.split(".")
    parts[2] = ("A" if parts[2][0] != "A" else "B") + parts[2][1:]
    _jwks_test_client(monkeypatch, _public_jwk(private_key))
    response = _app_client(_settings(supabase_jwks_url="https://example.test/jwks")).get(
        "/protected", headers={"Authorization": f"Bearer {'.'.join(parts)}"}
    )
    assert response.status_code == 401


def test_jwks_rejects_unknown_kid(monkeypatch: pytest.MonkeyPatch) -> None:
    _jwks_test_client(monkeypatch, PyJWKClientError("unknown key id"))
    response = _app_client(_settings(supabase_jwks_url="https://example.test/jwks")).get(
        "/protected", headers={"Authorization": "Bearer header.payload.signature"}
    )
    assert response.status_code == 401


def test_hs256_legacy_mode_verifies_token() -> None:
    token = jwt.encode(_claims(), HS_SECRET, algorithm="HS256")
    response = _app_client(
        _settings(supabase_jwt_mode="hs256", supabase_jwt_secret=HS_SECRET)
    ).get("/protected", headers={"Authorization": f"Bearer {token}"})
    assert response.status_code == 200
    assert response.json()["user_id"] == "user-123"


def test_hs256_mode_rejects_wrong_secret() -> None:
    token = jwt.encode(_claims(), HS_SECRET, algorithm="HS256")
    response = _app_client(
        _settings(supabase_jwt_mode="hs256", supabase_jwt_secret="x" * 32)
    ).get("/protected", headers={"Authorization": f"Bearer {token}"})
    assert response.status_code == 401


def test_hs256_mode_rejects_short_secret() -> None:
    token = jwt.encode(_claims(), HS_SECRET, algorithm="HS256")
    response = _app_client(
        _settings(supabase_jwt_mode="hs256", supabase_jwt_secret="short")
    ).get("/protected", headers={"Authorization": f"Bearer {token}"})
    assert response.status_code == 401


@pytest.mark.parametrize("authorization", [None, "Basic abc"])
def test_protected_endpoint_requires_bearer_token(authorization: str | None) -> None:
    headers = {} if authorization is None else {"Authorization": authorization}
    response = _app_client(_settings()).get("/protected", headers=headers)
    assert response.status_code == 401


def test_jwks_client_caches_and_uses_configured_ttl(monkeypatch: pytest.MonkeyPatch) -> None:
    calls: list[tuple[str, dict[str, Any]]] = []

    class StubPyJWKClient:
        def __init__(self, url: str, **kwargs: Any) -> None:
            calls.append((url, kwargs))

    monkeypatch.setattr("app.security.PyJWKClient", StubPyJWKClient)
    _jwks_client.cache_clear()
    _jwks_client("https://example.test/jwks", 120)
    _jwks_client("https://example.test/jwks", 120)
    assert len(calls) == 1
    assert calls[0][1]["lifespan"] == 120
    _jwks_client.cache_clear()
