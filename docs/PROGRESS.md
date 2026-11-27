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
- [ ] App build and launch validation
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
- Validation: backend pytest health smoke test passed under the machine's
  default Python 3.14.7. Native Uvicorn served `{"status":"ok"}` at `/health`
  with HTTP 200 under Python 3.14.7. GitHub Actions passed backend Ruff, mypy,
  pytest, and native health; the Flutter format/analyze/widget tests passed;
  Gitleaks passed its full-history scan. CI used Python 3.12 for the backend.
  Dart format check passed (4 files, no changes), and all 15 existing Flutter
  widget tests passed. Flutter analyze did not return a result. Android debug
  build first found an outdated AGP pin; AGP/Gradle/Kotlin pins were updated from
  current tool guidance. The local APK build still fails while SDK Manager
  prepares NDK `28.2.13676358` (disk-space/license prerequisites); no APK or
  device launch has been verified. A debug APK build was added to the Flutter
  workflow after its first green run and is pending the next CI run. Docker
  Desktop was attempted before D-015 and failed to start; that instance was
  stopped after the owner's no-Docker/no-WSL instruction. No Docker/WSL use has
  occurred since.
- Known gaps: run the backend checks with Python 3.12, get Flutter
  Android build and launch validation, rerun CI with the APK build step, and
  complete Gitleaks checks on each new commit. D-015 replaces the PRD's Docker
  health check with a native Uvicorn smoke check. M1 is not started because M0
  acceptance is not yet met.

## M1 — Supabase, MCP, and auth (email + Google + GitHub)

Tasks:
- [ ] MCP configured per Section 5 (project-scoped); JWT mode confirmed and recorded
- [ ] Migrations 0001 + 0002 applied locally; two-user fixtures; RLS tests
- [ ] Backend JWT dependency (jwks ES256 default + hs256 legacy) with full test matrix
- [ ] Owner tasks issued for Google/GitHub; local config.toml ready
- [ ] Existing auth screens wired: email + Google native + GitHub deep link; guards; logout
- [ ] Dio auth interceptor; protected GET /v1/stats returns zeros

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
