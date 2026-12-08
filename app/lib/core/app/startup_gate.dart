part of '../../app.dart';

class _StartupGate extends StatefulWidget {
  const _StartupGate();

  @override
  State<_StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<_StartupGate> {
  late Future<bool> _startupFuture;
  bool? _onboardingCompleted;

  @override
  void initState() {
    super.initState();
    _startupFuture = _readStartupState();
  }

  Future<bool> _readStartupState() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(_onboardingPreferenceKey) ?? false;
  }

  Future<void> _completeOnboarding() async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setBool(_onboardingPreferenceKey, true);
    if (!saved) {
      throw StateError('The onboarding preference could not be saved.');
    }
    if (mounted) setState(() => _onboardingCompleted = true);
  }

  void _retryStartup() {
    setState(() {
      _onboardingCompleted = null;
      _startupFuture = _readStartupState();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _startupFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _StartupErrorScreen(onRetry: _retryStartup);
        }
        if (!snapshot.hasData) return const _SplashScreen();
        _onboardingCompleted ??= snapshot.data;
        final child = _onboardingCompleted!
            ? const SearchHomeScreen(key: ValueKey('mainApp'))
            : OnboardingScreen(
                key: const ValueKey('onboarding'),
                onComplete: _completeOnboarding,
              );
        return AnimatedSwitcher(
          duration: MotionPrefs.duration(context, AppDurations.page),
          switchInCurve: AppCurves.emphasized,
          switchOutCurve: AppCurves.easeInOutCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position:
                  Tween<Offset>(
                    begin: const Offset(0, .025),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(
                      parent: animation,
                      curve: AppCurves.easeOutCubic,
                    ),
                  ),
              child: child,
            ),
          ),
          child: child,
        );
      },
    );
  }
}

const _onboardingPreferenceKey = 'documind_onboarding_completed';

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DocuMindColors.canvas,
      body: Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: 1),
          duration: MotionPrefs.duration(context, AppDurations.slow),
          curve: AppCurves.easeOutCubic,
          builder: (context, progress, child) => Opacity(
            opacity: progress,
            child: Transform.scale(scale: .94 + progress * .06, child: child),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: DocuMindColors.primary,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Icon(
                  Icons.document_scanner_rounded,
                  color: Colors.white,
                  size: 36,
                ),
              ),
              const SizedBox(height: 16),
              Text('DocFinder', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 5),
              Text(
                'Search documents stored on this device.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StartupErrorScreen extends StatelessWidget {
  const _StartupErrorScreen({
    required this.onRetry,
    this.message = 'Your files are untouched. Try opening DocFinder again.',
  });

  final VoidCallback onRetry;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DocuMindColors.canvas,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.settings_backup_restore_rounded,
                color: DocuMindColors.primary,
                size: 44,
              ),
              const SizedBox(height: 18),
              Text(
                'Couldn’t load your app settings',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UnknownRouteScreen extends StatelessWidget {
  const _UnknownRouteScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.description_outlined,
                size: 44,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 18),
              Text(
                'That page isn’t here.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                'Return to your document search.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () =>
                    Navigator.of(context).popUntil((route) => route.isFirst),
                child: const Text('Back to search'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
