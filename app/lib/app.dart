import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/motion/app_motion.dart';
import 'core/services/search_service.dart';
import 'core/services/file_index_service.dart';
import 'core/services/storage_permission_service.dart';
import 'core/services/document_scanner_service.dart';
import 'features/documents/domain/document_model.dart';

part 'core/app/docufinder_app.dart';
part 'core/theme/docufinder_colors.dart';
part 'core/widgets/app_navigation.dart';
part 'core/app/startup_gate.dart';
part 'features/onboarding/presentation/onboarding_screen.dart';
part 'features/search/presentation/search_home_screen.dart';
part 'features/documents/presentation/document_preview_screen.dart';
part 'features/settings/presentation/folder_settings_screen.dart';
part 'core/widgets/app_shared_widgets.dart';

Future<void> launchDocFinder() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DocuMindApp());
}
