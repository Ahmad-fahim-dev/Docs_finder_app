# DocFinder

Find documents on your Android phone with natural-language search. Local FTS5
keyword search is instant; server-side hybrid (vector + keyword) search adds
semantic matching powered by a Groq LLM. **Original files never leave the device**
— only extracted text chunks and metadata are uploaded.

This repository is a monorepo. Development is backend-first, driven by the
[Product Requirements Document](docs/PRD.md). Progress is tracked in
[docs/PROGRESS.md](docs/PROGRESS.md), decisions in
[docs/DECISIONS.md](docs/DECISIONS.md), human-only steps in
[docs/OWNER_TASKS.md](docs/OWNER_TASKS.md).

## Layout

| Path | Contents |
|---|---|
| `app/` | Flutter Android app (existing UI — integration, not rebuild) |
| `backend/` | FastAPI backend: `/v1/index`, `/v1/search`, JWT auth, fastembed, LangChain + Groq |
| `supabase/` | Supabase migrations, config, seeds (pgvector + RLS + Auth) |
| `docs/` | PRD, decisions, progress, owner tasks, audits |
| `.github/workflows/` | CI: backend (ruff/mypy/pytest/native health), app (format/analyze/test), secret scan |

## Quick start

Backend:

```bash
cd backend
python -m venv .venv && .venv\Scripts\activate   # Windows
copy .env.example .env                             # then fill runtime values
pip install -e ".[dev]"
uvicorn app.main:app --reload                     # serves /health
```

App:

```bash
cd app
flutter pub get
flutter run
```

Supabase:

```bash
# Apply supabase/migrations through the project-scoped DocFinder Supabase MCP
# after OWNER-TASK-1 supplies the project reference and credentials.
```

This setup uses native Python for the backend and does not start Docker or WSL.

## Secrets

Never commit secrets. `backend/.env` (gitignored) holds runtime values;
`backend/.env.example` documents them. The Groq key handed over in the PRD must be
rotated after first deployment (see docs/OWNER_TASKS.md).
