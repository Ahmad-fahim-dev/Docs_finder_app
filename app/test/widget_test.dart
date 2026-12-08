import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:docfinder/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const documentChannel = MethodChannel('com.example.docfinder/documents');

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'documind_onboarding_completed': true,
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(documentChannel, (call) async {
          if (call.method == 'hasFolder') return false;
          if (call.method == 'pickFolder') return false;
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(documentChannel, null);
  });

  testWidgets('first run asks the user to choose a folder', (tester) async {
    await tester.pumpWidget(const DocuMindApp());
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('Choose a folder to search'), findsOneWidget);
    expect(find.text('Choose Folder & Scan'), findsOneWidget);
    expect(find.text('Storage Permission Required'), findsNothing);
  });

  testWidgets('offers all-storage access and keeps folder-picker fallback', (
    tester,
  ) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(documentChannel, (call) async {
          switch (call.method) {
            case 'hasFolder':
            case 'hasAllFilesAccess':
              return false;
            case 'supportsAllFilesAccess':
              return true;
            default:
              return null;
          }
        });

    await tester.pumpWidget(const DocuMindApp());
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('Search your shared storage'), findsOneWidget);
    expect(find.text('Allow Access & Scan All Storage'), findsOneWidget);
    expect(find.text('Choose a Folder Instead'), findsOneWidget);
  });
}
