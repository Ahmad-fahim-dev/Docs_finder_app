import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:docfinder/main.dart';

void main() {
  testWidgets('search home shows the DocuMind sample content', (tester) async {
    SharedPreferences.setMockInitialValues({
      'documind_onboarding_completed': true,
    });
    await tester.pumpWidget(const DocuMindApp());
    await tester.pumpAndSettle();

    expect(find.text('Hello, Maya!'), findsOneWidget);
    expect(find.text('Matches'), findsOneWidget);
    expect(find.text('AI answer'), findsOneWidget);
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

    expect(find.text('Allow storage access'), findsOneWidget);
    final allowButton = find.byKey(const ValueKey('allowStorageButton'));
    await tester.scrollUntilVisible(
      allowButton,
      350,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(allowButton);
    await tester.pumpAndSettle();
    expect(find.text('874 of 1,284 documents'), findsOneWidget);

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
    await tester.pumpAndSettle();

    expect(find.text('Find the right file, faster.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('onboardingPrimaryAction')));
    await tester.pumpAndSettle();
    expect(find.text('See exactly where it came from.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('onboardingPrimaryAction')));
    await tester.pumpAndSettle();
    expect(find.text('Your documents stay yours.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('onboardingPrimaryAction')));
    await tester.pumpAndSettle();
    expect(find.text('Hello, Maya!'), findsOneWidget);

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('documind_onboarding_completed'), isTrue);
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
