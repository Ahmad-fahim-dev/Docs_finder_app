# DocFinder — Decision Log

Every notable decision and every deviation from docs/PRD.md is recorded here.
Rule: where the PRD is silent, choose the simplest option and record it.

## M0 decisions

- **D-001 Monorepo root = session workspace root.** The existing Flutter repo
  (`docfinder/`, remote `github.com/Ahmad-fahim-dev/Docs_finder_app`) was promoted
  to the workspace root `C:\Users\Ahmad\Desktop\DocFinder` and its Flutter sources
  moved into `app/` via `git mv` so history and remote are preserved. Layout now
  matches PRD Section 20 M0: `app/`, `backend/`, `supabase/`, `docs/`,
  `.github/workflows/`.
- **D-002 Android package id `com.example.docfinder`** matches the existing app's
  `MainActivity` package (PRD default confirmed; nothing to change).
- **D-003 Python 3.12 not preinstalled** — the machine had Python 3.14 only.
  Python 3.12 was installed per-user via winget (`Python.Python.3.12`) because the
  PRD pins Python 3.12 for the backend. Docker runtime stays `python:3.12-slim`.
- **D-004 Supabase CLI 3.4.0** installed via npm global; invoked as
  `supabase.cmd` on Windows (PowerShell execution policy blocks the `.ps1` shim).
- **D-005 JWT mode:** assumed `jwks` (ES256) per PRD Section 4/10.1. To be
  confirmed against the owner's hosted project at M1 (Dashboard → Auth → JWT Keys).
  Local Supabase CLI also defaults to ES256.
- **D-006 `.unslop-anything/` kept at repo root.** It is pre-existing owner
  tooling content from an earlier session (UI review skill); it is unrelated to
  DocFinder's pipeline and was not deleted to preserve owner content.
- **D-007 The existing app swapped `package:flutter/material.dart` imports for
  `package:material_ui/material_ui.dart`** (uncommitted at audit time; committed as
  `chore(app)` before restructuring). Audit M0 verifies this still builds.
- **D-008 Supabase MCP usage:** deferred until the owner provides
  `SUPABASE_PROJECT_REF` (see docs/OWNER_TASKS.md). Until then all DB work uses
  local Supabase via the CLI (`http://127.0.0.1:54321/mcp`), per PRD Section 5.1.
- **D-009 Session approval policy is "never ask the user for approval":** no
  blocking questions are asked; all human-only steps are queued in
  docs/OWNER_TASKS.md instead (PRD Section 0 "Do not block on questions").
- **D-010 CI cannot be observed green locally** (GitHub Actions runs only after
  push). The owner must push to GitHub (OWNER-TASK-3); workflows are validated
  locally by running the identical commands.
- **D-011 Backend dependency pins:** no backend package versions existed in the
  project docs or source. M0 pins FastAPI, pydantic-settings, Uvicorn, pytest,
  Ruff, mypy, and httpx in `backend/pyproject.toml`; these pins are a reproducible
  baseline and should be upgraded deliberately with CI verification.
- **D-012 Python executable selection:** the shell's default `python` is 3.14.7,
  while the Python launcher confirms the D-003 Python 3.12 installation is
  available at an explicit path. The backend's supported range remains the
  PRD's Python 3.12. M0's smoke test ran under the shell's preinstalled Python
  3.14; acceptance still requires Python 3.12/Docker validation.
- **D-013 Android build toolchain:** the first debug build showed Flutter 3.50
  rejects AGP 9.1.0. Updated to AGP 9.3.1 + Gradle 9.5.0, matching the Flutter
  3.50 Android 17 templates and Android's AGP compatibility table. Existing
  legacy Kotlin plugin settings remain disabled for built-in Kotlin via
  `android.builtInKotlin=false` and `android.newDsl=false`.
- **D-014 Kotlin tooling:** Flutter 3.50.1 warned that Kotlin 2.4.10 will soon
  fall below its supported floor of 2.4.20. Pinned Kotlin Gradle Plugin 2.4.21,
  the latest stable release at audit time, using Kotlin's release documentation.
  APK validation remains pending Android SDK NDK license acceptance.
- **D-015 No Docker or WSL:** on 2026-11-27 the owner directed the agent not to
  use Docker or WSL. Docker Desktop had been attempted to satisfy the original
  M0 check; its process was stopped after this instruction, and no Docker/WSL
  command has been run since. Keep the PRD-required Dockerfile as a deployment
  artifact, but do not run Docker/WSL locally or in CI. Replace the local
  `docker run` health check with native Uvicorn and remove `supabase start` from
  quick-start docs; use the project-scoped hosted Supabase MCP after
  OWNER-TASK-1. This supersedes the Docker and local Supabase workflow in PRD
  Sections 5.1, 16, and 20 while preserving the backend/API requirements.

## M1 decisions

- **D-016 JWT implementation pins:** use `PyJWT[crypto]==2.12.1` and
  `cryptography==50.0.2`; JWKS cache lifetime defaults to 300 seconds and an
  unknown `kid` uses PyJWKClient's single-refresh behavior. Keep ES256 as the
  default and enable HS256 only when explicitly configured with a secret of at
  least 32 bytes. The owner still needs to confirm the hosted project's signing
  mode (OWNER-TASK-1).
- Local JWT tests generate ES256 keys and fake the JWKS client; they make no
  network calls and do not read `backend/.env`. No project-scoped Supabase MCP
  connection is available in this workspace yet. Migrations and RLS still need
  a hosted project or a permitted non-Docker test database.

## M2 decisions

_(to be filled)_

## M3 decisions

_(to be filled)_

## M4 decisions

_(to be filled)_

## M5 decisions

_(to be filled)_

## M6–M9 decisions

_(to be filled)_
