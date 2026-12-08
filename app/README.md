# DocFinder

DocFinder searches supported documents on-device. There is no account,
authentication, Supabase project, or network service to configure.

## Run on Android

Requirements: Flutter 3.50 or later and Dart 3.14 or later.

```powershell
flutter pub get
flutter run
```

On first launch, choose either a folder with Android's system folder picker or
whole shared-storage scanning on Android 11+. Whole-storage scanning requires
you to explicitly enable **Allow access to manage all files** in Android
Settings. It indexes supported files in place; selected-folder scans copy files
to app-private storage. Both modes index extracted text in SQLite FTS5.
Supported formats include PDF, legacy and Open XML Word/Excel/PowerPoint,
OpenDocument text/sheets/presentations, TXT, Markdown, CSV/TSV, RTF, HTML, XML,
JSON/JSONL, YAML, email, SQL, and common configuration/log files. Text is
extracted from readable formats; legacy binary Office files are indexed by
filename and metadata. If a readable document has damaged or unsupported
contents, it remains indexed by filename and the scan reports a text-extraction
warning.

Whole-storage scans include readable shared-storage volumes and are
cancellable. They do not have overall file-count, entry-count, or total-byte
caps, but retain the 20 MiB per-file and 20-level depth limits. Android still
restricts other apps' private data and `Android/data`/`Android/obb`. Search
content stays local. For Google Play release, on-device file search is a
potentially permitted use, subject to the Permissions Declaration Form and
approval; approval is not guaranteed. See [Android's all-files access
guide](https://developer.android.com/training/data-storage/manage-all-files)
and [Google Play's permission
policy](https://support.google.com/googleplay/android-developer/answer/10467955).

On Android, semantic search uses the bundled BGE Small English model and runs
entirely on the device. A small FastAPI service from `backend/mobile/` is
packaged with the app using an embedded Python runtime; it runs on a
loopback-only port and parses search filters locally. It needs no server
deployment, model download, account, or network connection. Document text stays
local. The bundled FastAPI service reuses the Flutter BGE model and does not
include the Python `fastembed` duplicate. Optional Groq features remain off:
they require internet access and a server-held API key, which must not be
embedded in the app. The embedded Python runtime currently targets ARM64
Android devices.

Each scan adds to the local index. A failed or cancelled scan does not remove
earlier indexed documents. Clearing the index removes app-private imports,
never original shared-storage files.

## Tests and APK

```powershell
flutter test
flutter build apk --debug
```

The debug APK is written to
`build/app/outputs/flutter-apk/app-debug.apk`.
On Windows, running Flutter tests also requires Visual Studio's C++ build
tools for the PDFium native test hook; this is separate from the Android APK
build.
