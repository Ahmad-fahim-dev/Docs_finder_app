# Frontend audit (M0)

Audit date: 2026-11-27
Scope: existing Flutter app before backend integration. No Dart UI was changed.

## Existing app

- Flutter package: `docfinder`; Android application id and Kotlin package are
  `com.example.docfinder`.
- The app currently presents a local demo branded **DocuMind**. It does not
  connect to an account, request storage access, read files, or call a backend.
- Screens in `app/lib/main.dart`: startup splash/error/recovery, three-page
  onboarding, search home, scan progress, document preview, storage onboarding,
  profile, and folder/index settings. Search results and scan data are samples.
- Existing cross-cutting pieces include a connectivity banner, shared motion
  primitives, persisted onboarding completion, and a theme. Navigation uses
  Flutter routes and page transitions.
- Existing widget tests cover search, settings, preview, storage/scan demo,
  onboarding, offline status, recovery, and large text scaling.
- `app/pubspec.yaml` uses compatible version ranges for dependencies and
  `pubspec.lock` records resolved versions. `material_ui` was unconstrained
  (`any`); it is now pinned to the audited lockfile version `1.11.1`. The Dart
  SDK constraint is `^3.13.2`.

## Integration map

| PRD capability | Existing UI to reuse | Integration gap |
|---|---|---|
| Sign-in and session state | Onboarding and profile entry points | Auth screens and Supabase session handling are absent |
| Search and filters | Search home, result cards, empty state | All content is sample data; no local or server search |
| Indexing | Storage onboarding and scan progress | No permission request, scanner, extractor, or persisted queue |
| Document open | Document preview | Preview currently renders a sample; no local file opener |
| Sources and privacy controls | Folder/index settings | No source selection, exclusions, cloud deletion, or sync settings |
| Offline state | Connectivity banner | Network state is shown, but searches are not connected to local storage |

## Android baseline

- Package id is `com.example.docfinder` and matches the PRD default.
- The main manifest currently declares only the launcher activity and text
  processing query. It has no storage or foreground-service permissions; add
  only the permissions required when implementing those capabilities.
- Flutter SDK: 3.50.1 stable. Gradle uses Flutter's compile/target SDK
  defaults, Android Gradle Plugin 9.3.1, Gradle 9.5.0, and Kotlin 2.4.21.
  Android Studio supplies JDK 25 on this machine; AGP's documented minimum is
  JDK 17. No foreground service exists yet; verify the Android service type
  and permission rules at M8 before adding one.

## M0 validation

`dart format --output=none --set-exit-if-changed lib test` passed on 2026-11-27
(4 files checked, 0 changed), and `flutter test --no-pub` passed all 15 widget
tests. GitHub Actions' format/analyze/widget tests and the Gitleaks full-history
scan passed. Flutter analyze did not return a local result. The first Android
debug build found an outdated AGP pin; after updating AGP/Gradle/Kotlin, local
APK builds still fail while SDK Manager prepares NDK `28.2.13676358` due disk
space/license prerequisites. No APK or emulator/device launch has been verified.

## M6–M8 integration guardrails

Reuse the existing theme, routes, screens, and widgets. Replace sample data at
their data boundaries and add only missing auth, permission, search, and sync
flows. Keep user-facing strings in ARB files when adding UI. Do not redesign the
existing app as part of backend milestones.
