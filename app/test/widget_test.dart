import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:docfinder/main.dart';

void main() {
  testWidgets('offline connectivity shows a persistent non-blocking banner', (
    tester,
  ) async {
    const connectivityChannel = MethodChannel(
      'dev.fluttercommunity.plus/connectivity',
    );
    const statusChannel = EventChannel(
      'dev.fluttercommunity.plus/connectivity_status',
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      connectivityChannel,
      (call) async => ['none'],
    );
    tester.binding.defaultBinaryMessenger.setMockStreamHandler(
      statusChannel,
      MockStreamHandler.inline(
        onListen: (_, events) => events.success(['none']),
      ),
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        connectivityChannel,
        null,
      );
      tester.binding.defaultBinaryMessenger.setMockStreamHandler(
        statusChannel,
        null,
      );
    });
    SharedPreferences.setMockInitialValues({
      'documind_onboarding_completed': true,
    });
    await tester.pumpWidget(const DocuMindApp());
    await tester.pumpAndSettle();

    expect(
      find.text('No network connection. Your local files remain available.'),
      findsOneWidget,
    );
    expect(find.text('Search a document'), findsOneWidget);
  });

  testWidgets('search home shows the DocuMind sample content', (tester) async {
    SharedPreferences.setMockInitialValues({
      'documind_onboarding_completed': true,
    });
    await tester.pumpWidget(const DocuMindApp());
    await tester.pumpAndSettle();

    expect(find.text('Search a document'), findsOneWidget);
    expect(find.text('Matches'), findsOneWidget);
    expect(find.text('Sample answer'), findsOneWidget);
    expect(find.text('Sample index · 1,284 files'), findsOneWidget);
    expect(find.text('Sample matches'), findsOneWidget);
    expect(find.text('3 files'), findsOneWidget);
  });

  testWidgets('settings and document preview are reachable from home', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'documind_onboarding_completed': true,
    });
    await tester.pumpWidget(const DocuMindApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('settingsButton')));
    await tester.pumpAndSettle();
    expect(find.text('Folders & Index'), findsOneWidget);
    expect(find.text('AI & OCR preferences'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    final resultTile = find.byKey(const ValueKey('rentalLeaseResult'));
    await tester.ensureVisible(resultTile);
    await tester.pumpAndSettle();
    await tester.tap(resultTile);
    await tester.pumpAndSettle();

    expect(find.text('OAKRIDGE RESIDENTIAL LEASE'), findsOneWidget);
    expect(find.text('8A. Security Deposit'), findsOneWidget);
  });

  testWidgets('profile opens local workspace and settings actions', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'documind_onboarding_completed': true,
    });
    await tester.pumpWidget(const DocuMindApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    expect(find.text('Your local workspace'), findsOneWidget);
    expect(
      find.text('No account or file access is connected in this demo.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Folders & Index').last);
    await tester.pumpAndSettle();
    expect(find.text('AI & OCR preferences'), findsOneWidget);
  });

  testWidgets('storage onboarding opens the mock scan progress screen', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'documind_onboarding_completed': true,
    });
    await tester.pumpWidget(const DocuMindApp());
    await tester.pumpAndSettle();

    final storageCard = find.byKey(const ValueKey('storageAccessCard'));
    await tester.ensureVisible(storageCard);
    await tester.pumpAndSettle();
    await tester.tap(storageCard);
    await tester.pumpAndSettle();

    expect(find.text('Preview storage access'), findsOneWidget);
    final allowButton = find.byKey(const ValueKey('allowStorageButton'));
    await tester.scrollUntilVisible(
      allowButton,
      350,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(allowButton);
    await tester.pumpAndSettle();
    expect(find.text('874 of 1,284 sample files'), findsOneWidget);
    expect(find.text('Sample folders'), findsOneWidget);
    expect(find.text('Sample totals'), findsOneWidget);

    final pauseButton = find.byKey(const ValueKey('pauseScanButton'));
    await tester.scrollUntilVisible(
      pauseButton,
      350,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(pauseButton);
    await tester.pumpAndSettle();
    expect(find.text('Resume'), findsOneWidget);
  });

  testWidgets('first launch completes onboarding and remembers the choice', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const DocuMindApp());
    await tester.pump(const Duration(milliseconds: 1000));

    expect(find.text('Find the right file, faster.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('onboardingPrimaryAction')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('See exactly where it came from.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('onboardingPrimaryAction')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('See the folder setup.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('onboardingPrimaryAction')));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('Search a document'), findsOneWidget);

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('documind_onboarding_completed'), isTrue);
  });

  testWidgets('onboarding remains scrollable at 200 percent text scaling', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: const DocuMindApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1000));

    expect(tester.takeException(), isNull);
    expect(find.text('Find the right file, faster.'), findsOneWidget);
    final continueButton = find.byKey(
      const ValueKey('onboardingPrimaryAction'),
    );
    await tester.ensureVisible(continueButton);
    await tester.tap(continueButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    expect(find.text('See exactly where it came from.'), findsOneWidget);
  });

  testWidgets('reduced motion keeps onboarding navigation immediate', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: const DocuMindApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1000));

    expect(find.text('Find the right file, faster.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('onboardingPrimaryAction')));
    await tester.pump();
    expect(find.text('See exactly where it came from.'), findsOneWidget);
  });

  testWidgets('search home has no overflow at 200 percent text scaling', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      'documind_onboarding_completed': true,
    });
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: const DocuMindApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Search a document'), findsOneWidget);
  });

  testWidgets('folder settings has no overflow at 200 percent text scaling', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      'documind_onboarding_completed': true,
    });
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: const DocuMindApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settingsButton')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Folders & Index'), findsOneWidget);
  });

  testWidgets('document preview has no overflow at 200 percent text scaling', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      'documind_onboarding_completed': true,
    });
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: const DocuMindApp(),
      ),
    );
    await tester.pumpAndSettle();
    final resultTile = find.byKey(const ValueKey('rentalLeaseResult'));
    await tester.ensureVisible(resultTile);
    await tester.pumpAndSettle();
    await tester.tap(resultTile);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('OAKRIDGE RESIDENTIAL LEASE'), findsOneWidget);
  });

  testWidgets('storage and scan screens have no overflow at 200 percent', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      'documind_onboarding_completed': true,
    });
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: const DocuMindApp(),
      ),
    );
    await tester.pumpAndSettle();
    final storageCard = find.byKey(const ValueKey('storageAccessCard'));
    await tester.ensureVisible(storageCard);
    await tester.pumpAndSettle();
    await tester.tap(storageCard);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final allowButton = find.byKey(const ValueKey('allowStorageButton'));
    await tester.scrollUntilVisible(
      allowButton,
      350,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(allowButton);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('874 of 1,284 sample files'), findsOneWidget);
  });

  testWidgets('settings can replay onboarding without losing its preference', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'documind_onboarding_completed': true,
    });
    await tester.pumpWidget(const DocuMindApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settingsButton')));
    await tester.pumpAndSettle();

    final replay = find.text('Replay');
    await tester.scrollUntilVisible(
      replay,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(replay);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.text('Find the right file, faster.'), findsOneWidget);

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Folders & Index'), findsOneWidget);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('documind_onboarding_completed'), isTrue);
  });

  testWidgets('unknown named routes show a branded recovery screen', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'documind_onboarding_completed': true,
    });
    await tester.pumpWidget(const DocuMindApp());
    await tester.pumpAndSettle();
    tester.state<NavigatorState>(find.byType(Navigator)).pushNamed('/missing');
    await tester.pumpAndSettle();

    expect(find.text('That page isn’t here.'), findsOneWidget);
    await tester.tap(find.text('Back to search'));
    await tester.pumpAndSettle();
    expect(find.text('Search a document'), findsOneWidget);
  });

  testWidgets('unknown query shows a recoverable empty state', (tester) async {
    SharedPreferences.setMockInitialValues({
      'documind_onboarding_completed': true,
    });
    await tester.pumpWidget(const DocuMindApp());
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('searchInput')),
      'unlisted project notes',
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(find.text('No sample matches yet'), findsOneWidget);
    final trySampleButton = find.text('Try a sample search');
    await tester.ensureVisible(trySampleButton);
    await tester.tap(trySampleButton);
    await tester.pumpAndSettle();
    expect(find.text('No sample matches yet'), findsNothing);
    expect(find.byKey(const ValueKey('rentalLeaseResult')), findsOneWidget);
  });
}
