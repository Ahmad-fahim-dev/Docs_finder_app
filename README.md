# DocFinder

DocFinder indexes and searches documents locally on Android. It does not
require an account, Supabase, or a network connection for document search.

## What it does

- Offers Android's folder picker or, on Android 11+, an optional **Manage all
  files** Settings grant for scanning shared storage.
- Keeps selected-folder access across launches and copies those documents into
  app-private storage. Whole-storage scans index original paths in place to
  avoid duplicating all of the phone's files.
- Indexes extracted text in SQLite FTS5. Search and document text stay on the
  device; the optional API is not part of local search.
- Supports PDF, legacy and Open XML Word/Excel/PowerPoint, OpenDocument
  text/sheets/presentations, TXT, Markdown, CSV/TSV, RTF, HTML, XML, JSON,
  YAML, email, SQL, and common configuration/log files. Text is extracted from
  readable formats; legacy binary Office files are indexed by filename and
  metadata. If a readable document has damaged or unsupported contents, it is
  still indexed by filename and reported as a text-extraction warning.
  Whole-storage scans are cancellable and have no overall file-count,
  entry-count, or total-byte cap; they retain the 20 MiB per-file and 20-level
  depth limits.
- Excludes Android's restricted `Android/data` and `Android/obb` locations and
  other apps' private app data. Whole-storage access covers readable shared
  volumes, which can include removable storage; it is not access to literally
  every file on Android.
- Deduplicates identical content and keeps search data on the device.

All-files access is never enabled silently. Tap the scan action and approve
**Allow access to manage all files** in Android Settings. If access is denied,
the folder picker remains available. Revoke the grant in Android Settings at
any time. See [Android's all-files access
guide](https://developer.android.com/training/data-storage/manage-all-files).
For Google Play distribution, on-device file search is a potentially permitted
use, but you must submit the [Permissions Declaration
Form](https://support.google.com/googleplay/android-developer/answer/10467955)
and receive approval. Approval is not guaranteed.

## Build and run

Requirements: Flutter 3.50 or later and Dart 3.14 or later.

```powershell
cd app
flutter pub get
flutter run
```

To build a debug APK:

```powershell
flutter build apk --debug
```

The APK is written to
`app/build/app/outputs/flutter-apk/app-debug.apk`. Install it on an Android
device with `adb install -r app/build/app/outputs/flutter-apk/app-debug.apk`.

On first launch, choose either whole shared-storage access or a single folder.
Search is local and continues to work offline.

Each scan adds to the local index. Failed or cancelled scans preserve earlier
imports. Selected-folder scans copy files privately; whole-storage scans keep
the original files in place. Clearing the index removes app-private imports
but never deletes original shared-storage files. Changed documents are
refreshed when scanned again. The Android app does not send document contents
to the optional API.

The APK above is a debug build, not a Play Store release. Publishing requires
a unique application ID owned by the publisher and an owner-controlled release
signing/upload key; signing credentials must not be committed to the
repository. Google Play also requires all-files access approval for this
whole-device search feature.

## Repository

| Path | Purpose |
|---|---|
| `app/` | Flutter app and Android SAF integration |
| `backend/` | FastAPI API; a lightweight local API is bundled into Android |
| `docs/` | Index to the current product requirements and run status |

No Supabase project, user authentication, server deployment, or backend setup
is required to build and use Android. The app bundles the small
`backend/mobile/` FastAPI service and runs it on a loopback-only port. The
separate full API has no authentication and should only be run on localhost
unless you add an external access-control layer.

To run the full optional API separately, install its dependencies from
`backend/requirements.txt` and run `.\start.ps1`. The Android app uses the
bundled mobile API instead.
