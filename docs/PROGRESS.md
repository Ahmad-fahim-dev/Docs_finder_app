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
- [ ] No secrets in git history (verified)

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
  with HTTP 200 under Python 3.14.7; this does not replace the required Python
  3.12 validation.
  Dart format check passed (4 files, no changes), and all 15 existing Flutter
  widget tests passed. Flutter analyze did not return a result. Android debug
  build first found an outdated AGP pin; AGP/Gradle/Kotlin pins were updated from
  current tool guidance. The next build reached NDK installation but could not
  complete until its Android SDK license is accepted (OWNER-TASK-7); no APK or
  device launch has been verified. Ruff reported no code violations but emitted
  an access-denied warning. Mypy and the Python 3.12 health test remain pending
  because dependency installation into the local venv could not finish. Docker
  Desktop was attempted before D-015 and failed to start; that instance was
  stopped after the owner's no-Docker/no-WSL instruction. No Docker/WSL use has
  occurred since. CI and full-history secret scan have not run.
- Known gaps: run the backend checks with Python 3.12, get Flutter
  analyze/Android build and launch validation, run CI, and verify the repository
  history with Gitleaks. D-015 replaces the PRD's Docker health check with a
  native Uvicorn smoke check. M1 is not started because M0 acceptance is not
  yet met.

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
