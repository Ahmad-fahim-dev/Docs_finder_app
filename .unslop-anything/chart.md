# Chart

Stack: Flutter (Material 3, Dart SDK constraint `^3.14.0`), local `StatefulWidget` state and imperative `Navigator`.
Platforms: Android API 29+ only.
Visits: on

## Top tasks
1. Choose a folder through Android's system picker and import supported documents.
2. Search extracted text offline and open the indexed private copy.
3. Manage the selected folder and local index.

## Users and context
DocFinder is a private, local-first document finder. Users explicitly choose a folder; the app copies supported files into app-private storage and indexes extracted text on-device. It does not crawl shared storage, require an account, or send documents to a service.

## Brand
- Color: `DocuMindColors` in `lib/core/theme/docufinder_colors.dart`; primary purple `0xFF4F38CE` and the established purple hero palette.
- Type: Material text theme defined in `lib/core/app/docufinder_app.dart`; no custom font is configured.
- Keep: The existing color scheme, typography, spacing, radii, elevation, icon style, layout, and light-mode setup are locked by the user.

## Accepted
- `slop-gradient`: Existing purple gradients are part of the established DocuMind visual design and are protected by the user's theme lock.
- `glow-shadow`: Existing palette-tinted shadows are part of the established visual design and are protected by the user's theme/elevation lock.

## Off limits
- Theme and visual tokens: Do not alter the established palette, typography, spacing, radii, elevation, icon style, or light-mode setup.
- Navigation and visual identity: Keep the established primary navigation and DocuMind look.
- Data access: Use only the user-selected Android folder and app-private copies. Do not add broad storage access, accounts, Supabase, or automatic document upload.
