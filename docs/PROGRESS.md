# DocFinder — Progress

Milestone-by-milestone progress per PRD Section 20. Tick tasks as they complete.
One report is appended per milestone: what was built, test results, deviations,
known gaps.

## M0 — Repository, tooling, frontend audit

Tasks:
- [x] Monorepo layout: backend/, app/, supabase/, docs/, .github/workflows/
- [x] Secret handoff: PRD is redacted, root .gitignore excludes backend/.env, and the local env file is ignored
- [x] Backend skeleton: app factory, /health, pydantic-settings, Ruff + mypy + pytest configuration, Dockerfile
- [x] Frontend audit written to docs/FRONTEND_AUDIT.md
- [x] CI workflows for backend + app + secret scan
- [x] Docs scaffold: DECISIONS.md, PROGRESS.md, OWNER_TASKS.md, README.md
- [x] Native Uvicorn `/health` smoke test
- [x] App web build and launch validation (Flutter web-server returned HTTP 200; opened in Chrome)
- [x] No secrets in git history (verified by Gitleaks)

Acceptance (with D-015 override): CI green; native Uvicorn serves `/health`;
existing app launches; no secrets in git history.

### M0 report (in progress)

- Added the FastAPI app factory, public `/health`, pydantic-settings config,
  pinned backend dependencies, Dockerfile, and one health smoke test.
- Added GitHub Actions workflows for backend checks, Flutter checks, and a
  full-history Gitleaks scan.
- Added the frontend audit. Existing UI remains sample-driven and has not been
  changed; the audit identifies the screens to reuse during integration.
- Validation: native Uvicorn served `{"status":"ok"}` at `/health` with HTTP
  200. GitHub Actions passed backend Ruff, mypy, pytest, and native health with
  Python 3.12; Flutter format, analyze, widget tests, and `flutter build apk
  --debug` all passed; Gitleaks passed its full-history scan. Local Dart format
  check passed (4 files, no changes), and all 15 widget tests passed. Android
  APK build is verified in CI; a local Android device launch is not verified
  because the machine needs NDK `28.2.13676358` and available disk space. The
  existing app was built and served through Flutter web-server at
  `http://127.0.0.1:8765` (HTTP 200) and opened in Chrome. The browser debug
  protocol could not attach, so the web-server target was used. Docker Desktop
  was attempted before D-015 and failed to start; it was stopped after the
  owner's no-Docker/no-WSL instruction. No Docker/WSL use has occurred since.
- Acceptance: met with D-015's native health-check override. CI is green, the
  native `/health` smoke passes, the existing Flutter app launches in web, and
  Gitleaks passes. Local APK/device launch remains an environment limitation;
  the APK build itself passes in CI.

## M1 — Supabase, MCP, and auth (email + Google + GitHub)

Tasks:
- [ ] MCP configured per Section 5 (project-scoped); JWT mode confirmed and recorded
- [ ] Migrations 0001 + 0002 applied locally; two-user fixtures; RLS tests
- [x] Backend JWT dependency (jwks ES256 default + hs256 legacy) with mocked test matrix
- [ ] Owner tasks issued for Google/GitHub; local config.toml ready
- [ ] Existing auth screens wired: email + Google native + GitHub deep link; guards; logout
- [ ] Dio auth interceptor; protected GET /v1/stats returns zeros

M1 work started after M0 acceptance. `backend/app/security.py` now verifies
Supabase JWTs using ES256/JWKS by default or HS256 when explicitly configured;
the mocked test matrix passes (13 backend tests total), and Ruff and strict
mypy pass. Tests generate local ES256 keys, mock the JWKS lookup, avoid network,
and isolate settings from the local env file. GitHub Actions backend checks
(Ruff, mypy, pytest, native health) and the full-history Gitleaks scan passed
for commit `c71bfea`. Supabase MCP, migrations, RLS, stats, and auth UI
integration remain pending. Do not use a local Supabase stack because it
requires Docker; hosted project-scoped access depends on OWNER-TASK-1. See
D-016 for dependency and caching choices.

### M1 report

_(appended when M1 is done)_

## M2 — Embeddings and /v1/index

### M2 report

_(appended when M2 is done)_

## M3 — Hybrid search (no LLM)

### M3 report

_(appended when M3 is done)_

## M4 — LLM query parsing and rerank

### M4 report

_(appended when M4 is done)_

## M5 — Backend hardening and deployment

### M5 report

_(appended when M5 is done)_

## M6 — App local pipeline

### M6 report

_(appended when M6 is done)_

## M7 — Sync and search wiring

### M7 report

_(appended when M7 is done)_

## M8 — Background and incremental updates

### M8 report

_(appended when M8 is done)_

## M9 — PPTX/XLSX, polish, release prep

### M9 report

_(appended when M9 is done)_
