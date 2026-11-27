# DocFinder — Owner Tasks

Human-only steps. The agent cannot perform these (console/dashboard actions,
credentials only the owner has). Nothing blocks while these are pending: local
Supabase + fake-LLM tests continue (PRD Section 4).

## SECURITY-1 — Rotate the Groq API key (URGENT)

The Groq key was shared in plaintext chat and moved to `backend/.env` (gitignored).
Rotate it **after the first successful deployment** (or immediately, if you prefer):

1. Open https://console.groq.com/keys
2. Create a new API key, copy it, update `GROQ_API_KEY` in `backend/.env`.
3. Revoke the previously exposed key after the replacement is working.

## OWNER-TASK-1 — Supabase project reference + service-role key

1. Dashboard → Project Settings → General → copy **Project Reference** (`SUPABASE_PROJECT_REF`).
   The agent needs it for MCP scoping (PRD Section 5).
2. Dashboard → Project Settings → API keys → copy the **service_role** (secret!)
   key into `SUPABASE_SERVICE_ROLE_KEY` in `backend/.env` (server-only, never in
   the app, never pasted into chat/MCP prompts).
3. Dashboard → Project Settings → API keys → copy the **publishable/anon** key —
   the agent needs it for the Flutter app `--dart-define` (client-safe).
4. Dashboard → Authentication → JWT Keys: tell the agent whether the project uses
   **JWKS (ES256)** or the **legacy HS256 secret** so it can confirm `SUPABASE_JWT_MODE`
   (PRD Section 10.1; D-005).

## OWNER-TASK-2 — Google OAuth (PRD Section 12.2)

1. Google Cloud Console → create/select project → Google Auth Platform: configure
   Audience (**External**), scopes `openid`, `.../auth/userinfo.email`,
   `.../auth/userinfo.profile`, branding + privacy policy link.
2. Create a **Web application** OAuth client. Authorized redirect URI:
   `https://<SUPABASE_PROJECT_REF>.supabase.co/auth/v1/callback`.
   Save Client ID + Secret.
3. Create an **Android** OAuth client:
   - package name `com.example.docfinder`
   - SHA-1 for the debug keystore: run `./gradlew signingReport` in `app/android`
     (or use `keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android`)
   - SHA-1 for the release keystore (when created at M9).
4. Supabase Dashboard → Auth → Providers → Google: enable; paste Web Client ID +
   Secret; list **all client IDs** (web first, comma-separated). If the client does
   not pass a nonce, enable "Skip nonce check" and tell the agent.
5. Give the agent the **Web client ID** for the Flutter `--dart-define`
   `GOOGLE_WEB_CLIENT_ID` (public value, client-safe).

## OWNER-TASK-3 — GitHub OAuth (PRD Section 12.3)

1. GitHub → Settings → Developer settings → OAuth Apps → New OAuth App.
2. Homepage URL: the app's site/privacy URL.
3. Authorization callback URL:
   `https://<SUPABASE_PROJECT_REF>.supabase.co/auth/v1/callback`.
4. Copy Client ID, generate Client Secret.
5. Supabase Dashboard → Auth → Providers → GitHub: enable, paste both.
6. (The agent wires the Flutter deep-link flow and the redirect allow-list entry —
   no action needed from you beyond steps 1–5.)

## OWNER-TASK-4 — Push the repo to GitHub (for CI)

The monorepo still uses remote `github.com/Ahmad-fahim-dev/Docs_finder_app`.
After M0 is committed, push so GitHub Actions CI runs:

```
git push origin main
```

Note: the layout changed (Flutter project moved to `app/`); this push rewrites the
repo root layout but keeps all history.

## OWNER-TASK-5 — Email provider settings (M1)

Dashboard → Auth → Providers → Email: confirm email provider enabled and
confirm-email behavior (recommended: enabled, with a clear UI message).
Also Dashboard → Auth → URL Configuration: set Site URL and add
`com.example.docfinder://login-callback/` to the redirect allow list.

## OWNER-TASK-6 — Hosting target for the backend (M5)

Provide a native Python deployment target (VPS or PaaS) and its TLS proxy setup,
or confirm the agent's provider-agnostic suggestion in docs/DEPLOY.md. Docker
hosting is excluded by D-015.

## OWNER-TASK-7 — Accept Android NDK license (M0 validation)

The Android debug build requires NDK `28.2.13676358`. The Android SDK on this
machine does not have the NDK license accepted, and the install also reported
insufficient disk space during the local build.

1. Android Studio → Tools → SDK Manager → SDK Tools.
2. Install **NDK (Side by side)** version `28.2.13676358` and accept its license;
   alternatively run `flutter doctor --android-licenses` and accept the NDK
   license prompt.
3. Tell the agent when the license is accepted so it can rerun the APK build.
