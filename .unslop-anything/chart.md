# Chart

Stack: Flutter (Material 3, Dart SDK constraint `^3.13.2`), local `StatefulWidget` state and imperative `Navigator`.
Platforms: Android, iOS, and Flutter Web.
Visits: on

## Top tasks
1. Search the sample document set from the home screen.
2. Open a cited sample file and inspect its matching passage.
3. Preview folder and indexing controls.

## Users and context
The intended audience and usage context are not specified. This repository is a frontend-only document-search demo; its sample content is not connected to device files or a backend.

## Brand
- Color: `DocuMindColors` in `lib/main.dart`; primary purple `0xFF4F38CE` and the established purple hero palette.
- Type: Material text theme defined in `DocuMindApp`; no custom font is configured.
- Keep: The existing color scheme, typography, spacing, radii, elevation, icon style, layout, and light-mode setup are locked by the user.

## Accepted
- `slop-gradient`: Existing purple gradients are part of the established DocuMind visual design and are protected by the user's theme lock.
- `glow-shadow`: Existing palette-tinted shadows are part of the established visual design and are protected by the user's theme/elevation lock.
- `invented-stat`: Fixed values are sample UI data, now explicitly labeled as sample/demo content; they are not live document or scan counts.

## Off limits
- Theme and visual tokens: Do not alter the established palette, typography, spacing, radii, elevation, icon style, or light-mode setup.
- App logic and navigation: Keep the local demo interactions, data flow, and routes unchanged; do not add real file access or backend behavior.
