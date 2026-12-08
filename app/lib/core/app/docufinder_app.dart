part of '../../app.dart';

class DocuMindApp extends StatelessWidget {
  const DocuMindApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DocFinder',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: DocuMindColors.canvas,
        colorScheme: ColorScheme.fromSeed(
          seedColor: DocuMindColors.primary,
          primary: DocuMindColors.primary,
          surface: DocuMindColors.canvas,
        ),
        textTheme: const TextTheme(
          headlineSmall: TextStyle(
            color: DocuMindColors.ink,
            fontSize: 24,
            fontWeight: FontWeight.w700,
            height: 1.25,
          ),
          titleLarge: TextStyle(
            color: DocuMindColors.ink,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
          titleMedium: TextStyle(
            color: DocuMindColors.ink,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
          bodyLarge: TextStyle(
            color: DocuMindColors.ink,
            fontSize: 15,
            height: 1.5,
          ),
          bodyMedium: TextStyle(
            color: DocuMindColors.muted,
            fontSize: 13,
            height: 1.45,
          ),
          labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      home: const _StartupGate(),
      onUnknownRoute: (settings) => MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => const _UnknownRouteScreen(),
      ),
      builder: (context, child) => MotionScope(
        reduceMotion: MediaQuery.disableAnimationsOf(context),
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}
