# DocuMind

A frontend-only Flutter demo of an on-device document search assistant. The app reproduces the supplied DocuMind designs with five connected screens:

- Search home with sample answers and matching files
- Scanning progress
- Document preview with cited passages
- Storage-access onboarding
- Folder and index settings
- First-run, three-page onboarding with a remembered completion choice
- Startup splash/retry and a recoverable no-results state

Reusable motion components provide subtle entrance, stagger, press, counter, and skeleton animations. Motion honors the system reduce-animations preference. The existing theme and local demo interactions are preserved.

Navigation, folder selection, settings, and scan controls use local demo state. No storage permissions are requested, no files are read or changed, and AI search is not connected.

## Run

```sh
flutter run
```

## Test

```sh
flutter test
```
