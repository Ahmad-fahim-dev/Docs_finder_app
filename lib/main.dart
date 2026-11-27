import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/motion/app_motion.dart';
import 'core/widgets/connectivity_banner.dart';

void main() {
  runApp(const DocuMindApp());
}

class DocuMindApp extends StatelessWidget {
  const DocuMindApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DocuMind',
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

abstract final class DocuMindColors {
  static const primary = Color(0xFF4F38CE);
  static const heroStart = Color(0xFF6855E8);
  static const heroEnd = Color(0xFF9B8CF8);
  static const canvas = Color(0xFFFCF8FF);
  static const card = Color(0xFFFFFFFF);
  static const tint = Color(0xFFF6F1FE);
  static const tintStrong = Color(0xFFF1ECF9);
  static const ink = Color(0xFF1C1B23);
  static const muted = Color(0xFF696778);
  static const outline = Color(0xFFE7E2EF);
  static const green = Color(0xFF15803D);
  static const amber = Color(0xFFB45309);
  static const blackAction = Color(0xFF111118);
}

void _showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
}

Future<void> _replayOnboarding(BuildContext context) async {
  try {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_onboardingPreferenceKey, false);
    if (!context.mounted) return;
    _openScreen(
      context,
      OnboardingScreen(
        onComplete: () async {
          await preferences.setBool(_onboardingPreferenceKey, true);
          if (context.mounted) Navigator.of(context).maybePop();
        },
      ),
    );
  } on Object {
    if (context.mounted) {
      _showMessage(context, 'Could not open the introduction. Try again.');
    }
  }
}

void _openScreen(
  BuildContext context,
  Widget screen, {
  bool containerTransform = false,
}) {
  final reduceMotion = MotionScope.of(context);
  Navigator.of(context).push<void>(
    PageRouteBuilder<void>(
      transitionDuration: MotionPrefs.duration(
        context,
        containerTransform ? AppDurations.hero : AppDurations.page,
      ),
      reverseTransitionDuration: MotionPrefs.duration(
        context,
        containerTransform
            ? AppDurations.base
            : const Duration(milliseconds: 280),
      ),
      pageBuilder: (context, animation, secondaryAnimation) => screen,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final fade = CurvedAnimation(
          parent: animation,
          curve: AppCurves.decelerate,
          reverseCurve: AppCurves.accelerate,
        );
        if (reduceMotion) return FadeTransition(opacity: fade, child: child);
        if (containerTransform) {
          return FadeTransition(
            opacity: fade,
            child: ScaleTransition(
              alignment: Alignment.topCenter,
              scale: Tween<double>(begin: .94, end: 1).animate(fade),
              child: child,
            ),
          );
        }
        final slide = Tween<Offset>(
          begin: const Offset(.035, 0),
          end: Offset.zero,
        ).animate(fade);
        return FadeTransition(
          opacity: fade,
          child: SlideTransition(position: slide, child: child),
        );
      },
    ),
  );
}

Widget _mobileFrame(BuildContext context, Widget child) {
  return Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}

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
    await Future<void>.delayed(const Duration(milliseconds: 350));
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
              Text('DocuMind', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 5),
              Text(
                'Your documents, easier to find.',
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
  const _StartupErrorScreen({required this.onRetry});

  final VoidCallback onRetry;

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
                'Your files are untouched. Try opening DocuMind again.',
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

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onComplete});

  final Future<void> Function() onComplete;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool _isSaving = false;
  String? _saveError;
  late final List<int> _pageRevisions = List<int>.filled(_pages.length, 0);

  static const _pages = [
    _OnboardingPageData(
      eyebrow: 'SEARCH NATURALLY',
      title: 'Find the right file, faster.',
      description: 'Ask for what you remember. DocuMind finds the leases, receipts, and notes already on your phone.',
    ),
    _OnboardingPageData(
      eyebrow: 'ANSWERS WITH SOURCES',
      title: 'See exactly where it came from.',
      description: 'Get a clear answer with the matching document and cited passage right beside it.',
    ),
    _OnboardingPageData(
      eyebrow: 'PRIVATE BY DESIGN',
      title: 'Your documents stay yours.',
      description: 'Choose the folders to index. Your documents stay on your device in this local-first experience.',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onPageChanged(int page) {
    if (page != _currentPage && !MotionPrefs.reduceMotion(context)) {
      HapticFeedback.selectionClick();
    }
    setState(() {
      _pageRevisions[page]++;
      _currentPage = page;
      _saveError = null;
    });
  }

  Future<void> _next() async {
    if (_isSaving) return;
    if (!MotionPrefs.reduceMotion(context)) {
      HapticFeedback.lightImpact();
    }
    if (_currentPage < _pages.length - 1) {
      if (MotionPrefs.reduceMotion(context)) {
        _pageController.jumpToPage(_currentPage + 1);
        return;
      }
      await _pageController.nextPage(
        duration: MotionPrefs.duration(context, AppDurations.page),
        curve: AppCurves.emphasized,
      );
      return;
    }
    await _finish();
  }

  Future<void> _finish() async {
    if (_isSaving) return;
    setState(() {
      _isSaving = true;
      _saveError = null;
    });
    try {
      await widget.onComplete();
    } on Object {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _saveError = 'We couldn’t save this choice. Please try again.';
        });
      }
    }
  }

  Future<void> _skip() async {
    if (_isSaving) return;
    await _finish();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DocuMindColors.canvas,
      body: SafeArea(
        child: _mobileFrame(
          context,
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                child: Row(
                  children: [
                    const _BrandMark(size: 34),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'DocuMind',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontSize: 15),
                      ),
                    ),
                    TextButton(
                      onPressed: _isSaving ? null : _skip,
                      child: const Text('Skip'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _pages.length,
                  onPageChanged: _onPageChanged,
                  itemBuilder: (context, index) {
                    final data = _pages[index];
                    return TickerMode(
                      enabled: index == _currentPage,
                      child: _OnboardingSlide(
                        key: ValueKey(
                          'onboarding-slide-$index-${_pageRevisions[index]}',
                        ),
                        index: index,
                        pageController: _pageController,
                        data: data,
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 22),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        _pages.length,
                        (index) => _OnboardingIndicator(
                          active: index == _currentPage,
                          index: index,
                          pageController: _pageController,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (_saveError != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          _saveError!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFFBA1A1A),
                            fontSize: 12,
                          ),
                        ),
                      ),
                    _MotionActionButton(
                      key: const ValueKey('onboardingPrimaryAction'),
                      onPressed: _isSaving ? null : _next,
                      progress: (_currentPage + 1) / _pages.length,
                      child: AnimatedSwitcher(
                        duration: MotionPrefs.duration(
                          context,
                          AppDurations.fast,
                        ),
                        child: _isSaving
                            ? const SizedBox(
                                key: ValueKey('savingIndicator'),
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                _currentPage == _pages.length - 1
                                    ? 'Get started'
                                    : 'Continue',
                                key: ValueKey(
                                  _currentPage == _pages.length - 1
                                      ? 'getStarted'
                                      : 'next',
                                ),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark({this.size = 42});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: DocuMindColors.primary,
        borderRadius: BorderRadius.circular(size * .32),
      ),
      child: Icon(
        Icons.document_scanner_rounded,
        color: Colors.white,
        size: size * .52,
      ),
    );
  }
}

class _OnboardingPageData {
  const _OnboardingPageData({
    required this.eyebrow,
    required this.title,
    required this.description,
  });

  final String eyebrow;
  final String title;
  final String description;
}

class _OnboardingSlide extends StatelessWidget {
  const _OnboardingSlide({
    super.key,
    required this.index,
    required this.pageController,
    required this.data,
  });

  final int index;
  final PageController pageController;
  final _OnboardingPageData data;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FadeSlideIn(
                  delay: const Duration(milliseconds: 30),
                  child: RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: pageController,
                      builder: (context, _) => _OnboardingIllustration(
                        index: index,
                        pageController: pageController,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 26),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 80),
                  offset: const Offset(0, .02),
                  child: Text(
                    data.eyebrow,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: DocuMindColors.primary,
                      fontSize: 10,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
                const SizedBox(height: 9),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 125),
                  offset: const Offset(0, .02),
                  child: Text(
                    data.title,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontSize: 26, height: 1.2),
                  ),
                ),
                const SizedBox(height: 10),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 175),
                  offset: const Offset(0, .02),
                  child: Text(
                    data.description,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(fontSize: 14, height: 1.55),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OnboardingIllustration extends StatefulWidget {
  const _OnboardingIllustration({
    required this.index,
    required this.pageController,
  });

  final int index;
  final PageController pageController;

  @override
  State<_OnboardingIllustration> createState() =>
      _OnboardingIllustrationState();
}

class _OnboardingIllustrationState extends State<_OnboardingIllustration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: AppDurations.hero);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MotionPrefs.reduceMotion(context) ||
        !TickerMode.valuesOf(context).enabled) {
      _pulse
        ..stop()
        ..value = 0;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final page = widget.pageController.hasClients
        ? widget.pageController.page ?? widget.index.toDouble()
        : widget.index.toDouble();
    final distance = (page - widget.index).abs().clamp(0.0, 1.0).toDouble();
    final visibility = (1 - distance * .35).clamp(.65, 1.0).toDouble();
    return SizedBox(
      height: 230,
      width: double.infinity,
      child: Opacity(
        opacity: visibility,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Transform.translate(
              offset: Offset((widget.index - page) * 7.2, 0),
              child: AnimatedBuilder(
                animation: _pulse,
                builder: (context, child) => Transform.scale(
                  scale: 1 + _pulse.value * .015,
                  child: child,
                ),
                child: Container(
                  width: 210,
                  height: 210,
                  decoration: BoxDecoration(
                    color: DocuMindColors.tint,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: DocuMindColors.primary.withValues(alpha: .08),
                    ),
                  ),
                ),
              ),
            ),
            if (largeText)
              Icon(
                switch (widget.index) {
                  0 => Icons.manage_search_rounded,
                  1 => Icons.article_outlined,
                  _ => Icons.privacy_tip_outlined,
                },
                size: 96,
                color: Theme.of(context).colorScheme.primary,
              )
            else
              Transform.translate(
                offset: Offset((widget.index - page) * 14.4, 0),
                child: Transform.scale(
                  scale: .97 + visibility * .03,
                  child: switch (widget.index) {
                    0 => _SearchIllustration(),
                    1 => _CitationIllustration(),
                    _ => _PrivacyIllustration(),
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SearchIllustration extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -.045,
      child: Container(
        width: 258,
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: DocuMindColors.outline),
          boxShadow: [
            BoxShadow(
              color: DocuMindColors.primary.withValues(alpha: .09),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                color: DocuMindColors.tint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    color: DocuMindColors.primary,
                    size: 16,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Find my lease deposit',
                      style: TextStyle(
                        color: DocuMindColors.ink,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.arrow_upward_rounded,
                    color: DocuMindColors.primary,
                    size: 15,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 11),
            const _IllustrationFileRow(
              icon: Icons.picture_as_pdf_rounded,
              name: 'Rental_Lease_2026.pdf',
              detail: 'Downloads · p. 3',
            ),
            const SizedBox(height: 8),
            const _IllustrationFileRow(
              icon: Icons.description_rounded,
              name: 'Deposit_Receipt.docx',
              detail: 'Documents · 98% match',
            ),
          ],
        ),
      ),
    );
  }
}

class _IllustrationFileRow extends StatelessWidget {
  const _IllustrationFileRow({
    required this.icon,
    required this.name,
    required this.detail,
  });

  final IconData icon;
  final String name;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: DocuMindColors.tint,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 16, color: DocuMindColors.primary),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: DocuMindColors.ink,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                detail,
                style: const TextStyle(
                  color: DocuMindColors.muted,
                  fontSize: 9,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CitationIllustration extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: .035,
      child: Container(
        width: 234,
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: DocuMindColors.outline),
          boxShadow: [
            BoxShadow(
              color: DocuMindColors.primary.withValues(alpha: .09),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(
                  Icons.auto_awesome_rounded,
                  size: 16,
                  color: DocuMindColors.primary,
                ),
                SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'AI answer',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: DocuMindColors.ink,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                SizedBox(width: 6),
                _StatusPill(label: '98% match', color: DocuMindColors.green),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Your security deposit is \$2,400, returned within 21 days.',
              style: TextStyle(
                color: DocuMindColors.ink,
                fontSize: 12,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 11),
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: DocuMindColors.tint,
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.format_quote_rounded,
                    color: DocuMindColors.primary,
                    size: 16,
                  ),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Rental_Lease_2026.pdf · p. 3',
                      style: TextStyle(
                        color: DocuMindColors.ink,
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    'Cited',
                    style: TextStyle(
                      color: DocuMindColors.primary,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrivacyIllustration extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 250,
      height: 220,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 160,
            height: 160,
            decoration: BoxDecoration(
              color: DocuMindColors.tintStrong,
              shape: BoxShape.circle,
              border: Border.all(
                color: DocuMindColors.primary.withValues(alpha: .1),
              ),
            ),
          ),
          const Positioned(top: 19, right: 30, child: _MascotAvatar(size: 84)),
          Positioned(
            left: 10,
            right: 18,
            bottom: 20,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: DocuMindColors.outline),
                boxShadow: [
                  BoxShadow(
                    color: DocuMindColors.primary.withValues(alpha: .08),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.lock_rounded,
                    color: DocuMindColors.green,
                    size: 17,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Indexed on this device',
                      style: TextStyle(
                        color: DocuMindColors.ink,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.check_circle_rounded,
                    color: DocuMindColors.green,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardingIndicator extends StatelessWidget {
  const _OnboardingIndicator({
    required this.active,
    required this.index,
    required this.pageController,
  });

  final bool active;
  final int index;
  final PageController pageController;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Page ${index + 1}',
      selected: active,
      child: AnimatedBuilder(
        animation: pageController,
        builder: (context, _) {
          final page = pageController.hasClients
              ? pageController.page ?? index.toDouble()
              : index.toDouble();
          final distance = (page - index).abs().clamp(0.0, 1.0).toDouble();
          final progress = (1 - distance).toDouble();
          final width = MotionPrefs.reduceMotion(context)
              ? (active ? 26.0 : 7.0)
              : 7.0 + progress * 19;
          return AnimatedContainer(
            duration: MotionPrefs.duration(context, AppDurations.instant),
            curve: AppCurves.easeOutCubic,
            width: width,
            height: 7,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: progress > .5
                  ? DocuMindColors.primary
                  : DocuMindColors.outline,
              borderRadius: BorderRadius.circular(8),
            ),
          );
        },
      ),
    );
  }
}

class _MotionActionButton extends StatelessWidget {
  const _MotionActionButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.progress,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onPressed,
      child: Material(
        color: onPressed == null
            ? DocuMindColors.primary.withValues(alpha: .45)
            : DocuMindColors.primary,
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: double.infinity,
          height: 52,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (progress != null)
                  Align(
                    alignment: Alignment.bottomLeft,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(end: progress!),
                      duration: MotionPrefs.duration(
                        context,
                        AppDurations.base,
                      ),
                      builder: (context, value, _) => FractionallySizedBox(
                        widthFactor: value,
                        alignment: Alignment.centerLeft,
                        child: Container(
                          height: 3,
                          color: Colors.white.withValues(alpha: .5),
                        ),
                      ),
                    ),
                  ),
                Center(
                  child: AnimatedSwitcher(
                    duration: MotionPrefs.duration(context, AppDurations.fast),
                    child: DefaultTextStyle(
                      key: ValueKey(child.key),
                      style: const TextStyle(color: Colors.white),
                      child: child,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SearchHomeScreen extends StatefulWidget {
  const SearchHomeScreen({super.key});

  @override
  State<SearchHomeScreen> createState() => _SearchHomeScreenState();
}

class _SearchHomeScreenState extends State<SearchHomeScreen> {
  final TextEditingController _searchController = TextEditingController(
    text: 'rental lease deposit terms',
  );
  int _selectedTab = 0;
  int _selectedMatchTab = 0;
  bool _showEmptyState = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _selectSuggestion(String suggestion) {
    setState(() {
      _searchController.text = suggestion;
      _showEmptyState = false;
    });
  }

  void _submitSearch() {
    FocusScope.of(context).unfocus();
    final query = _searchController.text.trim().toLowerCase();
    const sampleQueries = {
      'rental lease deposit terms',
      '2025 tax return summary',
      'passport expiry date',
    };
    if (query.isEmpty) {
      _showMessage(context, 'Enter a search or try one of the sample prompts.');
      return;
    }
    setState(() {
      _showEmptyState = !sampleQueries.contains(query);
      _selectedMatchTab = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: _mobileFrame(
        context,
        Stack(
          children: [
            SafeArea(
              top: false,
              bottom: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 124),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _HomeHeader(
                      onSettings: () =>
                          _openScreen(context, const FolderSettingsScreen()),
                    ),
                    Transform.translate(
                      offset: const Offset(0, -20),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _SearchPanel(
                              controller: _searchController,
                              onSubmit: _submitSearch,
                              onRescan: () => _openScreen(
                                context,
                                const ScanProgressScreen(),
                              ),
                              onSuggestion: _selectSuggestion,
                            ),
                            const SizedBox(height: 18),
                            _MatchTabs(
                              selectedIndex: _selectedMatchTab,
                              onSelected: (index) =>
                                  setState(() => _selectedMatchTab = index),
                            ),
                            const SizedBox(height: 12),
                            AnimatedSwitcher(
                              duration: MotionPrefs.duration(
                                context,
                                AppDurations.normal,
                              ),
                              switchInCurve: AppCurves.easeOutCubic,
                              switchOutCurve: AppCurves.easeInOutCubic,
                              child: _showEmptyState
                                  ? _NoResultsState(
                                      key: const ValueKey('noSearchResults'),
                                      query: _searchController.text.trim(),
                                      onTrySample: () => _selectSuggestion(
                                        'rental lease deposit terms',
                                      ),
                                    )
                                  : Column(
                                      key: ValueKey(
                                        'search-results-$_selectedMatchTab',
                                      ),
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        if (_selectedMatchTab != 1)
                                          _AnswerCard(
                                            onFollowUp: () {
                                              setState(() {
                                                _selectedTab = 2;
                                                _selectedMatchTab = 2;
                                              });
                                            },
                                            onOpenFile: () => _openScreen(
                                              context,
                                              const DocumentPreviewScreen(),
                                              containerTransform: true,
                                            ),
                                          ),
                                        if (_selectedMatchTab != 1)
                                          const SizedBox(height: 16),
                                        if (_selectedMatchTab != 2) ...[
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  'Top matching files',
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .titleMedium,
                                                ),
                                              ),
                                              Text(
                                                '3 found',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodyMedium,
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 10),
                                          StaggeredList(
                                            children: [
                                              _FileMatchTile(
                                                key: const ValueKey(
                                                  'rentalLeaseResult',
                                                ),
                                                icon: Icons
                                                    .picture_as_pdf_rounded,
                                                iconColor: const Color(
                                                  0xFFDF5D65,
                                                ),
                                                title: 'Rental_Lease_2026.pdf',
                                                subtitle: 'Downloads · 2.4 MB',
                                                match: '98%',
                                                heroTitle: true,
                                                onTap: () => _openScreen(
                                                  context,
                                                  const DocumentPreviewScreen(),
                                                  containerTransform: true,
                                                ),
                                              ),
                                              const SizedBox(height: 7),
                                              _FileMatchTile(
                                                icon: Icons.description_rounded,
                                                iconColor: const Color(
                                                  0xFF4E78D6,
                                                ),
                                                title:
                                                    'Deposit_Receipt_Jan.docx',
                                                subtitle: 'Documents · 410 KB',
                                                match: '89%',
                                                onTap: () => _openScreen(
                                                  context,
                                                  const DocumentPreviewScreen(),
                                                  containerTransform: true,
                                                ),
                                              ),
                                              const SizedBox(height: 9),
                                              _ThirdMatchCard(
                                                onTap: () => _openScreen(
                                                  context,
                                                  const DocumentPreviewScreen(),
                                                  containerTransform: true,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                        if (_selectedMatchTab == 2) ...[
                                          const SizedBox(height: 10),
                                          _FollowUpCard(
                                            onSend: () => _showMessage(
                                              context,
                                              'Sample follow-up added to the demo.',
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                            ),
                            const SizedBox(height: 22),
                            _PhoneIndexCard(
                              onManage: () => _openScreen(
                                context,
                                const FolderSettingsScreen(),
                              ),
                            ),
                            const SizedBox(height: 10),
                            _StorageAccessCard(
                              key: const ValueKey('storageAccessCard'),
                              onTap: () => _openScreen(
                                context,
                                const StorageOnboardingScreen(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 12,
              child: _BottomDock(
                selectedTab: _selectedTab,
                onSelect: (index) {
                  setState(() {
                    _selectedTab = index;
                    if (index == 0) _selectedMatchTab = 0;
                    if (index == 2) _selectedMatchTab = 2;
                  });
                  if (index == 1) {
                    _openScreen(context, const FolderSettingsScreen());
                  } else if (index == 3) {
                    _openScreen(context, const ProfileScreen());
                  }
                },
                onAdd: () =>
                    _openScreen(context, const StorageOnboardingScreen()),
              ),
            ),
            Positioned(
              top: MediaQuery.paddingOf(context).top + 8,
              left: 0,
              right: 0,
              child: const ConnectivityBanner(),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.onSettings});

  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final safeTop = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Container(
        width: double.infinity,
        height: safeTop + 174,
        clipBehavior: Clip.antiAlias,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFF321476),
              DocuMindColors.heroStart,
              DocuMindColors.heroEnd,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
        ),
        child: Stack(
          children: [
            Positioned(
              top: safeTop + 7,
              left: 18,
              child: Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: DocuMindColors.blackAction,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.document_scanner_rounded,
                  color: Colors.white,
                  size: 19,
                ),
              ),
            ),
            Positioned(
              top: safeTop + 5,
              right: 18,
              child: Row(
                children: [
                  _HeroIconButton(
                    icon: Icons.notifications_none_rounded,
                    tooltip: 'Notifications',
                    onPressed: () =>
                        _showMessage(context, 'You are all caught up.'),
                  ),
                  const SizedBox(width: 8),
                  _HeroIconButton(
                    key: const ValueKey('settingsButton'),
                    icon: Icons.settings_outlined,
                    tooltip: 'Settings',
                    onPressed: onSettings,
                  ),
                ],
              ),
            ),
            Positioned(
              left: 18,
              right: 104,
              top: safeTop + 59,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hello, Maya!',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontSize: 23,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Ask AI to find any document on your phone',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: .9),
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(right: 13, bottom: 8, child: _MascotAvatar(size: 92)),
          ],
        ),
      ),
    );
  }
}

class _GradientHeader extends StatelessWidget {
  const _GradientHeader({
    required this.title,
    required this.subtitle,
    required this.onBack,
    this.trailing,
    this.showMascot = false,
    this.height = 164,
    this.heroTitle = false,
  });

  final String title;
  final String subtitle;
  final VoidCallback onBack;
  final Widget? trailing;
  final bool showMascot;
  final double height;
  final bool heroTitle;

  @override
  Widget build(BuildContext context) {
    final safeTop = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Container(
        width: double.infinity,
        height: safeTop + height,
        clipBehavior: Clip.antiAlias,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFF321476),
              DocuMindColors.heroStart,
              DocuMindColors.heroEnd,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
        ),
        child: Stack(
          children: [
            Positioned(
              top: safeTop + 5,
              left: 18,
              child: IconButton(
                onPressed: onBack,
                tooltip: 'Back',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: .16),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(48, 48),
                  padding: EdgeInsets.zero,
                ),
                icon: const Icon(Icons.arrow_back_rounded, size: 19),
              ),
            ),
            if (trailing != null)
              Positioned(top: safeTop + 5, right: 18, child: trailing!),
            Positioned(
              left: 18,
              right: showMascot ? 104 : 18,
              top: safeTop + 56,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  heroTitle
                      ? Hero(
                          tag: 'rental-lease-title',
                          child: Material(
                            color: Colors.transparent,
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(
                                    color: Colors.white,
                                    fontSize: 22,
                                    height: 1.15,
                                  ),
                            ),
                          ),
                        )
                      : Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(
                                color: Colors.white,
                                fontSize: 22,
                                height: 1.15,
                              ),
                        ),
                  const SizedBox(height: 5),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: .88),
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            if (showMascot)
              Positioned(right: 13, bottom: 8, child: _MascotAvatar(size: 88)),
          ],
        ),
      ),
    );
  }
}

class _OnDevicePill extends StatelessWidget {
  const _OnDevicePill();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .88),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.lock_outline_rounded,
            size: 12,
            color: DocuMindColors.primary,
          ),
          SizedBox(width: 5),
          Text(
            'On-device only',
            style: TextStyle(
              color: DocuMindColors.primary,
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchPanel extends StatelessWidget {
  const _SearchPanel({
    required this.controller,
    required this.onSubmit,
    required this.onRescan,
    required this.onSuggestion,
  });

  final TextEditingController controller;
  final VoidCallback onSubmit;
  final VoidCallback onRescan;
  final ValueChanged<String> onSuggestion;

  @override
  Widget build(BuildContext context) {
    return _SurfaceCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: DocuMindColors.green,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'Storage active · 1,284 files',
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(fontSize: 11, color: DocuMindColors.ink),
                ),
              ),
              TextButton.icon(
                key: const ValueKey('rescanButton'),
                onPressed: onRescan,
                style: TextButton.styleFrom(
                  foregroundColor: DocuMindColors.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  minimumSize: const Size(48, 48),
                ),
                icon: const Icon(Icons.sync_rounded, size: 14),
                label: const Text(
                  'Re-scan',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _SearchBox(controller: controller, onSubmit: onSubmit),
          const SizedBox(height: 9),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _SuggestionChip(
                  label: 'Lease deposit',
                  onTap: () => onSuggestion('rental lease deposit terms'),
                ),
                const SizedBox(width: 7),
                _SuggestionChip(
                  label: 'Tax 2025',
                  onTap: () => onSuggestion('2025 tax return summary'),
                ),
                const SizedBox(width: 7),
                _SuggestionChip(
                  label: 'Passport ID',
                  onTap: () => onSuggestion('passport expiry date'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MatchTabs extends StatelessWidget {
  const _MatchTabs({required this.selectedIndex, required this.onSelected});

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const _SectionTitle('Matches'),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: const Color(0xFFEDE8F7),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Row(
              children: [
                _MatchTab(
                  label: 'AI',
                  selected: selectedIndex == 0,
                  onTap: () => onSelected(0),
                ),
                _MatchTab(
                  label: 'Files',
                  selected: selectedIndex == 1,
                  onTap: () => onSelected(1),
                ),
                _MatchTab(
                  label: 'Chat',
                  selected: selectedIndex == 2,
                  onTap: () => onSelected(2),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MatchTab extends StatelessWidget {
  const _MatchTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration: MotionPrefs.duration(context, AppDurations.fast),
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                color: selected ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: DocuMindColors.primary.withValues(alpha: .08),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected
                      ? DocuMindColors.primary
                      : DocuMindColors.muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroIconButton extends StatelessWidget {
  const _HeroIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: Colors.white.withValues(alpha: .17),
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 48),
        padding: EdgeInsets.zero,
      ),
      icon: Icon(icon, size: 18),
    );
  }
}

class _MascotAvatar extends StatelessWidget {
  const _MascotAvatar({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFCFC8FF), Color(0xFFAAA0F4)],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: .42),
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF21105E).withValues(alpha: .25),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: CustomPaint(painter: _MascotPainter(), size: Size.square(size)),
    );
  }
}

class _MascotPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);

    final shadowPaint = Paint()
      ..color = const Color(0xFF4D3D9D).withValues(alpha: .18)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(50, 80), width: 48, height: 11),
      shadowPaint,
    );

    final appendagePaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFDFDFFF), Color(0xFF8F8CE0)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(const Rect.fromLTWH(15, 20, 70, 65));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(17, 36, 27, 55),
        const Radius.circular(7),
      ),
      appendagePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(73, 36, 83, 55),
        const Radius.circular(7),
      ),
      appendagePaint,
    );

    final bodyRect = const Rect.fromLTRB(28, 54, 72, 81);
    canvas.drawOval(
      bodyRect,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFE6E5FF), Color(0xFF9B98E9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(bodyRect),
    );

    final headRect = const Rect.fromLTRB(21, 19, 79, 68);
    canvas.drawRRect(
      RRect.fromRectAndRadius(headRect, const Radius.circular(23)),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFF0EFFF), Color(0xFFAAA8F1)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(headRect),
    );

    final faceRect = const Rect.fromLTRB(29, 27, 71, 61);
    canvas.drawRRect(
      RRect.fromRectAndRadius(faceRect, const Radius.circular(16)),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFFFEFF), Color(0xFFE5E1FF)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(faceRect),
    );

    final eyePaint = Paint()..color = const Color(0xFF34296D);
    canvas.drawCircle(const Offset(41, 43), 3.2, eyePaint);
    canvas.drawCircle(const Offset(59, 43), 3.2, eyePaint);
    final shinePaint = Paint()..color = Colors.white;
    canvas.drawCircle(const Offset(42, 42), 1.1, shinePaint);
    canvas.drawCircle(const Offset(60, 42), 1.1, shinePaint);

    final cheekPaint = Paint()
      ..color = const Color(0xFFFFB8CC).withValues(alpha: .7);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(34, 50), width: 7, height: 3.5),
      cheekPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(66, 50), width: 7, height: 3.5),
      cheekPaint,
    );

    final smilePaint = Paint()
      ..color = const Color(0xFF6D63B0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    final smile = Path()
      ..moveTo(46, 51)
      ..quadraticBezierTo(50, 55, 54, 51);
    canvas.drawPath(smile, smilePaint);

    final footPaint = Paint()..color = const Color(0xFFB7B2EF);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(38, 78), width: 16, height: 7),
      footPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(62, 78), width: 16, height: 7),
      footPaint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SearchBox extends StatefulWidget {
  const _SearchBox({required this.controller, required this.onSubmit});

  final TextEditingController controller;
  final VoidCallback onSubmit;

  @override
  State<_SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<_SearchBox> {
  late final FocusNode _focusNode;
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode()..addListener(_handleFocusChanged);
  }

  void _handleFocusChanged() {
    if (mounted) setState(() => _isFocused = _focusNode.hasFocus);
  }

  @override
  void dispose() {
    _focusNode
      ..removeListener(_handleFocusChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: MotionPrefs.duration(context, AppDurations.fast),
      curve: AppCurves.easeOutCubic,
      height: 48,
      padding: const EdgeInsets.only(left: 12, right: 5),
      decoration: BoxDecoration(
        color: _isFocused ? Colors.white : const Color(0xFFF7F3FF),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: _isFocused
              ? DocuMindColors.primary
              : DocuMindColors.primary.withValues(alpha: .18),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.auto_awesome_rounded,
            color: DocuMindColors.primary,
            size: 15,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: TextField(
              key: const ValueKey('searchInput'),
              controller: widget.controller,
              focusNode: _focusNode,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => widget.onSubmit(),
              style: const TextStyle(fontSize: 12, color: DocuMindColors.ink),
              decoration: const InputDecoration(
                hintText: 'Ask AI to find a document',
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          IconButton.filled(
            tooltip: 'Search files',
            onPressed: widget.onSubmit,
            style: IconButton.styleFrom(
              backgroundColor: DocuMindColors.blackAction,
              foregroundColor: Colors.white,
              minimumSize: const Size(48, 48),
              padding: EdgeInsets.zero,
            ),
            icon: const Icon(Icons.arrow_upward_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      onPressed: onTap,
      label: Text(label),
      labelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: DocuMindColors.primary,
        fontWeight: FontWeight.w600,
      ),
      backgroundColor: DocuMindColors.tint,
      side: BorderSide.none,
      shape: const StadiumBorder(),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(title, style: Theme.of(context).textTheme.titleMedium);
  }
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({required this.onFollowUp, required this.onOpenFile});

  final VoidCallback onFollowUp;
  final VoidCallback onOpenFile;

  @override
  Widget build(BuildContext context) {
    return _SurfaceCard(
      padding: const EdgeInsets.all(11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 27,
                height: 27,
                decoration: BoxDecoration(
                  color: DocuMindColors.tint,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: DocuMindColors.primary,
                  size: 15,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AI answer',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontSize: 13),
                    ),
                    Text(
                      'From 3 documents on device',
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(fontSize: 9),
                    ),
                  ],
                ),
              ),
              const _StatusPill(
                label: '98% match',
                color: DocuMindColors.green,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              style: Theme.of(context).textTheme.bodyLarge
                  ?.copyWith(height: 1.35, fontSize: 12),
              children: const [
                TextSpan(text: 'Your security deposit is '),
                TextSpan(
                  text: '\$2,400',
                  style: TextStyle(
                    color: DocuMindColors.primary,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TextSpan(text: ', returned within '),
                TextSpan(
                  text: '21 days',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(
                  text: ' after move-out inspection. Pet deposit (\$300) is non-refundable per Clause 8B.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: onOpenFile,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: DocuMindColors.tint,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.format_quote_rounded,
                    color: DocuMindColors.primary,
                    size: 17,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Rental_Lease_2026.pdf · p. 3',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: DocuMindColors.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Text(
                    'Cited',
                    style: TextStyle(
                      color: DocuMindColors.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 9),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: onFollowUp,
                style: FilledButton.styleFrom(
                  foregroundColor: DocuMindColors.primary,
                  backgroundColor: DocuMindColors.tint,
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  minimumSize: const Size(0, 48),
                ),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 14),
                label: const Text('Follow up', style: TextStyle(fontSize: 11)),
              ),
              FilledButton.icon(
                onPressed: onOpenFile,
                style: FilledButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: DocuMindColors.blackAction,
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  minimumSize: const Size(0, 48),
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 14),
                label: const Text('Open file', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NoResultsState extends StatelessWidget {
  const _NoResultsState({
    super.key,
    required this.query,
    required this.onTrySample,
  });

  final String query;
  final VoidCallback onTrySample;

  @override
  Widget build(BuildContext context) {
    return FadeSlideIn(
      child: _SurfaceCard(
        padding: const EdgeInsets.all(22),
        child: Column(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: DocuMindColors.tint,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.search_off_rounded,
                color: DocuMindColors.primary,
                size: 28,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'No sample matches yet',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 7),
            Text(
              '“$query” isn’t in this demo’s sample documents. Try the lease search to see cited results.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 14),
            _MotionActionButton(
              onPressed: onTrySample,
              child: const Text('Try a sample search'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FileMatchTile extends StatelessWidget {
  const _FileMatchTile({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.match,
    required this.onTap,
    this.heroTitle = false,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String match;
  final VoidCallback onTap;
  final bool heroTitle;

  @override
  Widget build(BuildContext context) {
    final titleText = Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 13),
    );
    return PressableScale(
      onTap: onTap,
      child: _SurfaceCard(
        padding: EdgeInsets.zero,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 15,
            vertical: 4,
          ),
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: iconColor),
          ),
          title: heroTitle
              ? Hero(
                  tag: 'rental-lease-title',
                  child: Material(color: Colors.transparent, child: titleText),
                )
              : titleText,
          subtitle: Text(
            subtitle,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(fontSize: 11),
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                match,
                style: const TextStyle(
                  color: DocuMindColors.green,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: DocuMindColors.muted,
                size: 19,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThirdMatchCard extends StatelessWidget {
  const _ThirdMatchCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      child: _SurfaceCard(
        padding: const EdgeInsets.all(15),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CircleAvatar(
              radius: 16,
              backgroundColor: DocuMindColors.tint,
              child: Text(
                '3',
                style: TextStyle(
                  color: DocuMindColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Move_In_Checklist.png',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontSize: 13),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'OCR text: Kitchen counter inspected, zero prior damage noted.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            const Text(
              '76%',
              style: TextStyle(
                color: DocuMindColors.green,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FollowUpCard extends StatelessWidget {
  const _FollowUpCard({required this.onSend});

  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return _SurfaceCard(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Is my pet deposit refundable if I move out early?',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontSize: 14, height: 1.4),
          ),
          const SizedBox(height: 8),
          Text(
            'No — Clause 8B says the \$300 pet fee is non-refundable, regardless of lease duration.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: IconButton.filled(
              onPressed: onSend,
              tooltip: 'Send follow-up',
              style: IconButton.styleFrom(
                backgroundColor: DocuMindColors.blackAction,
                foregroundColor: Colors.white,
                minimumSize: const Size(48, 48),
              ),
              icon: const Icon(Icons.send_rounded, size: 18),
            ),
          ),
        ],
      ),
    );
  }
}

class _PhoneIndexCard extends StatelessWidget {
  const _PhoneIndexCard({required this.onManage});

  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final manageAction = TextButton(
      onPressed: onManage,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        minimumSize: const Size(48, 48),
      ),
      child: const Text(
        'Manage 4 folders  ›',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
    final title = Text(
      'Phone Index',
      style: Theme.of(context).textTheme.titleMedium,
    );
    return _SurfaceCard(
      padding: const EdgeInsets.all(17),
      child: Column(
        children: [
          if (largeText) ...[
            Row(
              children: [
                const Icon(
                  Icons.folder_copy_outlined,
                  color: DocuMindColors.primary,
                ),
                const SizedBox(width: 9),
                Expanded(child: title),
              ],
            ),
            Align(alignment: Alignment.centerRight, child: manageAction),
          ] else
            Row(
              children: [
                const Icon(
                  Icons.folder_copy_outlined,
                  color: DocuMindColors.primary,
                ),
                const SizedBox(width: 9),
                Expanded(child: title),
                manageAction,
              ],
            ),
          const Divider(height: 20),
          const Row(
            children: [
              Expanded(
                child: _IndexCount(count: '842', label: 'PDFs'),
              ),
              Expanded(
                child: _IndexCount(count: '314', label: 'Docs'),
              ),
              Expanded(
                child: _IndexCount(count: '128', label: 'Scans'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _IndexCount extends StatelessWidget {
  const _IndexCount({required this.count, required this.label});

  final String count;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AnimatedNumber(
          value: double.tryParse(count) ?? 0,
          semanticsLabel: '$label indexed',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 18),
        ),
        const SizedBox(height: 2),
        Text(label, style: Theme.of(context).textTheme.bodyMedium),
      ],
    );
  }
}

class _StorageAccessCard extends StatelessWidget {
  const _StorageAccessCard({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _SurfaceCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 3),
        leading: const CircleAvatar(
          backgroundColor: DocuMindColors.tint,
          child: Icon(Icons.folder_open_rounded, color: DocuMindColors.primary),
        ),
        title: Text(
          'Phone storage access',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontSize: 14),
        ),
        subtitle: Text(
          'Your files stay on this device.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}

class _BottomDock extends StatelessWidget {
  const _BottomDock({
    required this.selectedTab,
    required this.onSelect,
    required this.onAdd,
  });

  final int selectedTab;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final children = [
      _DockItem(
        icon: Icons.home_rounded,
        label: 'Home',
        selected: selectedTab == 0,
        onTap: () => onSelect(0),
      ),
      _DockItem(
        icon: Icons.folder_outlined,
        label: 'Files',
        selected: selectedTab == 1,
        onTap: () => onSelect(1),
      ),
      IconButton.filled(
        onPressed: onAdd,
        tooltip: 'Add folders',
        style: IconButton.styleFrom(
          backgroundColor: DocuMindColors.blackAction,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 48),
        ),
        icon: const Icon(Icons.add_rounded, size: 25),
      ),
      _DockItem(
        icon: Icons.chat_bubble_outline_rounded,
        label: 'Chat',
        selected: selectedTab == 2,
        onTap: () => onSelect(2),
      ),
      _DockItem(
        icon: Icons.person_outline_rounded,
        label: 'Profile',
        selected: selectedTab == 3,
        onTap: () => onSelect(3),
      ),
    ];
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF392B74).withValues(alpha: .16),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: largeText
          ? Wrap(
              alignment: WrapAlignment.spaceAround,
              spacing: 4,
              runSpacing: 4,
              children: children,
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: children,
            ),
    );
  }
}

class _DockItem extends StatelessWidget {
  const _DockItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? DocuMindColors.primary : DocuMindColors.muted;
    return InkWell(
      onTap: () {
        if (!MotionPrefs.reduceMotion(context)) {
          HapticFeedback.selectionClick();
        }
        onTap();
      },
      borderRadius: BorderRadius.circular(18),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSwitcher(
                duration: MotionPrefs.duration(context, AppDurations.fast),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(scale: animation, child: child),
                ),
                child: Icon(
                  icon,
                  key: ValueKey('$label-$selected'),
                  size: 19,
                  color: color,
                ),
              ),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: MotionPrefs.duration(context, AppDurations.fast),
                curve: AppCurves.easeOutCubic,
                style: TextStyle(
                  color: color,
                  fontSize: 9,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
                child: Text(label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ScanProgressScreen extends StatefulWidget {
  const ScanProgressScreen({super.key});

  @override
  State<ScanProgressScreen> createState() => _ScanProgressScreenState();
}

class _ScanProgressScreenState extends State<ScanProgressScreen> {
  bool _isPaused = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DocuMindColors.tintStrong,
      body: _mobileFrame(
        context,
        SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 24),
            child: Column(
              children: [
                _GradientHeader(
                  title: 'Scanning files',
                  subtitle: 'Reading PDFs, docs, and scans locally for instant AI search.',
                  onBack: () => Navigator.of(context).maybePop(),
                  trailing: const _OnDevicePill(),
                  showMascot: true,
                  height: 164,
                ),
                Transform.translate(
                  offset: const Offset(0, -18),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        _SurfaceCard(
                          padding: const EdgeInsets.all(17),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              width: 7,
                                              height: 7,
                                              decoration: const BoxDecoration(
                                                color: DocuMindColors.primary,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            const SizedBox(width: 7),
                                            Expanded(
                                              child: Text(
                                                'Indexing storage',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleMedium
                                                    ?.copyWith(fontSize: 14),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          '874 of 1,284 documents',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(fontSize: 11),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '68%',
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineSmall
                                        ?.copyWith(
                                          color: DocuMindColors.primary,
                                          fontSize: 26,
                                          height: 1,
                                        ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              TweenAnimationBuilder<double>(
                                tween: Tween<double>(begin: 0, end: .68),
                                duration: MotionPrefs.duration(
                                  context,
                                  AppDurations.slow,
                                ),
                                curve: AppCurves.easeOutCubic,
                                builder: (context, progress, _) => Semantics(
                                  label: 'Scan progress',
                                  value: '${(progress * 100).round()}%',
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(20),
                                    child: LinearProgressIndicator(
                                      value: progress,
                                      minHeight: 7,
                                      backgroundColor:
                                          DocuMindColors.tintStrong,
                                      color: DocuMindColors.primary,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 11),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: DocuMindColors.tint,
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(
                                      Icons.check_circle_outline_rounded,
                                      size: 15,
                                      color: DocuMindColors.primary,
                                    ),
                                    SizedBox(width: 7),
                                    Expanded(
                                      child: Text(
                                        'Rental_Lease_2026.pdf',
                                        style: TextStyle(
                                          color: DocuMindColors.ink,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '~12s left',
                                      style: TextStyle(
                                        color: DocuMindColors.muted,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      key: const ValueKey('pauseScanButton'),
                                      onPressed: () => setState(
                                        () => _isPaused = !_isPaused,
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: DocuMindColors.primary,
                                        side: const BorderSide(
                                          color: Color(0xFFE9E2FB),
                                        ),
                                        minimumSize: const Size.fromHeight(40),
                                        shape: const StadiumBorder(),
                                      ),
                                      icon: Icon(
                                        _isPaused
                                            ? Icons.play_arrow_rounded
                                            : Icons.pause_rounded,
                                        size: 16,
                                      ),
                                      label: Text(
                                        _isPaused ? 'Resume' : 'Pause',
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: FilledButton(
                                      onPressed: () => Navigator.of(context)
                                          .popUntil((route) => route.isFirst),
                                      style: FilledButton.styleFrom(
                                        backgroundColor:
                                            DocuMindColors.blackAction,
                                        minimumSize: const Size.fromHeight(40),
                                        shape: const StadiumBorder(),
                                      ),
                                      child: const Text(
                                        'Search files',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        _SurfaceCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Permitted folders',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                  ),
                                  Text(
                                    '3 folders',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(fontSize: 10),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              const _FolderProgressRow(
                                icon: Icons.folder_rounded,
                                title: 'Downloads',
                                detail: '512 / 512 indexed',
                                status: 'Done',
                                progress: 1,
                              ),
                              const SizedBox(height: 7),
                              const _FolderProgressRow(
                                icon: Icons.folder_open_rounded,
                                title: 'Documents',
                                detail: '362 / 644 indexed',
                                status: 'Active',
                                progress: .56,
                              ),
                              const SizedBox(height: 7),
                              const _FolderProgressRow(
                                icon: Icons.image_search_rounded,
                                title: 'DCIM / Scans',
                                detail: '0 / 128 OCR queued',
                                status: 'Queued',
                                progress: 0,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        _SurfaceCard(
                          padding: const EdgeInsets.all(15),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (MediaQuery.textScalerOf(context).scale(1) >
                                  1.3)
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Indexed so far',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                    Text(
                                      'Ready as files are scanned',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
                                    ),
                                  ],
                                )
                              else
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Indexed so far',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium,
                                      ),
                                    ),
                                    Text(
                                      'Ready as files are scanned',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(fontSize: 9),
                                    ),
                                  ],
                                ),
                              const SizedBox(height: 14),
                              const Row(
                                children: [
                                  Expanded(
                                    child: _IndexCount(
                                      count: '540',
                                      label: 'PDFs',
                                    ),
                                  ),
                                  Expanded(
                                    child: _IndexCount(
                                      count: '248',
                                      label: 'Docs',
                                    ),
                                  ),
                                  Expanded(
                                    child: _IndexCount(
                                      count: '86',
                                      label: 'Scans',
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FolderProgressRow extends StatelessWidget {
  const _FolderProgressRow({
    required this.icon,
    required this.title,
    required this.detail,
    required this.status,
    required this.progress,
  });

  final IconData icon;
  final String title;
  final String detail;
  final String status;
  final double progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F5FF),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: DocuMindColors.primary, size: 16),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontSize: 11),
                ),
                const SizedBox(height: 3),
                Text(
                  detail,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(fontSize: 9),
                ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 3,
                    backgroundColor: const Color(0xFFE9E3F7),
                    color: DocuMindColors.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            status,
            style: TextStyle(
              color: status == 'Done'
                  ? DocuMindColors.green
                  : DocuMindColors.primary,
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class DocumentPreviewScreen extends StatefulWidget {
  const DocumentPreviewScreen({super.key});

  @override
  State<DocumentPreviewScreen> createState() => _DocumentPreviewScreenState();
}

class _DocumentPreviewScreenState extends State<DocumentPreviewScreen> {
  int _page = 3;
  int _selectedCitation = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DocuMindColors.tintStrong,
      body: _mobileFrame(
        context,
        SafeArea(
          top: false,
          child: Column(
            children: [
              _GradientHeader(
                title: 'Rental_Lease_2026.pdf',
                subtitle: 'Downloads · 2.4 MB · 12 pages',
                onBack: () => Navigator.of(context).maybePop(),
                heroTitle: true,
                trailing: _HeroIconButton(
                  icon: Icons.ios_share_rounded,
                  tooltip: 'Share',
                  onPressed: () => _showMessage(
                    context,
                    'Sharing is not connected in this demo.',
                  ),
                ),
                height: 132,
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Transform.translate(
                    offset: const Offset(0, -16),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        children: [
                          _SurfaceCard(
                            padding: const EdgeInsets.all(13),
                            child: Row(
                              children: [
                                const _StatusPill(
                                  label: '98% match',
                                  color: DocuMindColors.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Query: “rental lease deposit terms”',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: DocuMindColors.ink,
                                          fontSize: 10,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          _SurfaceCard(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.auto_awesome_rounded,
                                      size: 17,
                                      color: DocuMindColors.primary,
                                    ),
                                    const SizedBox(width: 7),
                                    Expanded(
                                      child: Text(
                                        '2 cited passages',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(fontSize: 14),
                                      ),
                                    ),
                                    Text(
                                      'Page $_page',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(fontSize: 10),
                                    ),
                                  ],
                                ),
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 10),
                                  child: Divider(height: 1),
                                ),
                                Row(
                                  children: [
                                    _PageChip(
                                      label: 'Clause 8A · Deposit',
                                      selected: _selectedCitation == 0,
                                      onTap: () =>
                                          setState(() => _selectedCitation = 0),
                                    ),
                                    const SizedBox(width: 8),
                                    _PageChip(
                                      label: 'Clause 8B · Pet fee',
                                      selected: _selectedCitation == 1,
                                      onTap: () =>
                                          setState(() => _selectedCitation = 1),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.fromLTRB(18, 19, 18, 22),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: DocuMindColors.outline.withValues(
                                  alpha: .8,
                                ),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: DocuMindColors.primary.withValues(
                                    alpha: .08,
                                  ),
                                  blurRadius: 20,
                                  offset: const Offset(0, 7),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'OAKRIDGE RESIDENTIAL LEASE',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                              fontSize: 11,
                                              letterSpacing: 1.2,
                                            ),
                                      ),
                                    ),
                                    Text(
                                      'p. $_page / 12',
                                      style: const TextStyle(
                                        color: DocuMindColors.muted,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(height: 24),
                                const _DocumentClause(
                                  title: '7. Term and Renewal',
                                  text: 'This Agreement commences on February 1, 2026 and continues for twelve (12) consecutive months, converting to month-to-month thereafter unless written notice is provided 30 days prior.',
                                ),
                                const SizedBox(height: 15),
                                _DocumentClause(
                                  title: '8A. Security Deposit',
                                  cited: true,
                                  segments: const [
                                    TextSpan(text: 'Tenant shall pay a '),
                                    TextSpan(
                                      text: 'security deposit of \$2,400',
                                      style: _DocumentClause.highlightStyle,
                                    ),
                                    TextSpan(
                                      text: ' prior to occupancy. Deposit is ',
                                    ),
                                    TextSpan(
                                      text:
                                          'refundable within 21 calendar days',
                                      style: _DocumentClause.highlightStyle,
                                    ),
                                    TextSpan(
                                      text: ' after move-out inspection, less itemized deductions.',
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                _DocumentClause(
                                  title: '8B. Pet Fee & Inspection',
                                  cited: true,
                                  segments: const [
                                    TextSpan(text: 'A one-time '),
                                    TextSpan(
                                      text: 'pet deposit of \$300 is non-refundable',
                                      style: _DocumentClause.highlightStyle,
                                    ),
                                    TextSpan(
                                      text: ' regardless of lease duration or early termination.',
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 15),
                                const _DocumentClause(
                                  title: '9. Utilities and Maintenance',
                                  text: 'Water and trash collection are included in monthly rent. Electricity and internet services remain the sole responsibility of Tenant.',
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    top: BorderSide(color: DocuMindColors.outline),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Previous page',
                        onPressed: _page > 1
                            ? () => setState(() => _page--)
                            : null,
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      Expanded(
                        child: Text(
                          'Page $_page / 12',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next page',
                        onPressed: _page < 12
                            ? () => setState(() => _page++)
                            : null,
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                      const SizedBox(width: 4),
                      FilledButton.icon(
                        onPressed: () => _showMessage(
                          context,
                          'Ready to open in PDF viewer — external viewer not connected.',
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: DocuMindColors.blackAction,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                        label: const Text('Ask AI'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PageChip extends StatelessWidget {
  const _PageChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
          decoration: BoxDecoration(
            color: selected ? DocuMindColors.tint : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? DocuMindColors.primary : DocuMindColors.outline,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? DocuMindColors.primary : DocuMindColors.muted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _DocumentClause extends StatelessWidget {
  const _DocumentClause({
    required this.title,
    this.text = '',
    this.segments,
    this.cited = false,
  });

  static const TextStyle highlightStyle = TextStyle(
    backgroundColor: Color(0xFFE7DCFF),
    color: DocuMindColors.primary,
    fontWeight: FontWeight.w700,
  );

  final String title;
  final String text;
  final List<TextSpan>? segments;
  final bool cited;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(cited ? 12 : 0),
      decoration: cited
          ? BoxDecoration(
              color: const Color(0xFFF6F1FE),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFEAE2FB)),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontSize: 14),
                ),
              ),
              if (cited)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: DocuMindColors.primary,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Cited',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (segments == null)
            Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: DocuMindColors.ink,
                height: 1.55,
                fontSize: 11,
              ),
            )
          else
            Text.rich(
              TextSpan(
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: DocuMindColors.ink,
                  height: 1.55,
                  fontSize: 11,
                ),
                children: segments,
              ),
            ),
        ],
      ),
    );
  }
}

class StorageOnboardingScreen extends StatefulWidget {
  const StorageOnboardingScreen({super.key});

  @override
  State<StorageOnboardingScreen> createState() =>
      _StorageOnboardingScreenState();
}

class _StorageOnboardingScreenState extends State<StorageOnboardingScreen> {
  final List<bool> _selectedFolders = [true, true, true];

  int get _selectedCount =>
      _selectedFolders.where((selected) => selected).length;

  @override
  Widget build(BuildContext context) {
    return _SubpageScaffold(
      title: 'Step 1 of 2',
      subtitle: 'Keep your documents private and on this device.',
      showMascot: true,
      trailing: TextButton(
        onPressed: () => Navigator.of(context).pop(),
        style: TextButton.styleFrom(foregroundColor: Colors.white),
        child: const Text('Skip'),
      ),
      onBack: () => Navigator.of(context).maybePop(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          Center(
            child: Container(
              width: 78,
              height: 78,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [DocuMindColors.heroStart, DocuMindColors.heroEnd],
                ),
                borderRadius: BorderRadius.circular(26),
              ),
              child: const Icon(
                Icons.folder_open_rounded,
                color: Colors.white,
                size: 36,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Allow storage access',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            'Search every PDF, note, and scan on your phone privately.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 20),
          const _PrivacyFeature(
            icon: Icons.verified_user_rounded,
            title: '100% on-device indexing',
            description: 'Your documents stay on your phone. Nothing is uploaded to external servers.',
          ),
          const SizedBox(height: 10),
          const _PrivacyFeature(
            icon: Icons.document_scanner_rounded,
            title: 'Reads PDFs, Docs & scans',
            description: 'Built-in OCR understands text inside receipts, IDs, and saved screenshots.',
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              const Expanded(child: _SectionTitle('Folders to index')),
              Text(
                '$_selectedCount selected',
                style: const TextStyle(
                  color: DocuMindColors.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _FolderChoiceTile(
            title: 'Downloads',
            subtitle: '512 files detected',
            icon: Icons.folder_rounded,
            checked: _selectedFolders[0],
            onChanged: (value) => setState(() => _selectedFolders[0] = value),
          ),
          const SizedBox(height: 8),
          _FolderChoiceTile(
            title: 'Documents',
            subtitle: '644 files detected',
            icon: Icons.folder_rounded,
            checked: _selectedFolders[1],
            onChanged: (value) => setState(() => _selectedFolders[1] = value),
          ),
          const SizedBox(height: 8),
          _FolderChoiceTile(
            title: 'Scans & images',
            subtitle: '128 scans detected',
            icon: Icons.image_search_rounded,
            checked: _selectedFolders[2],
            onChanged: (value) => setState(() => _selectedFolders[2] = value),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            key: const ValueKey('allowStorageButton'),
            onPressed: _selectedCount == 0
                ? null
                : () => _openScreen(context, const ScanProgressScreen()),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              backgroundColor: DocuMindColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            icon: const Icon(Icons.folder_open_rounded),
            label: const Text('Allow storage & start scan'),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Choose folders later'),
          ),
          const SizedBox(height: 6),
          Text(
            'This is a visual demo. No storage permission will be requested.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _PrivacyFeature extends StatelessWidget {
  const _PrivacyFeature({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: const Color(0xFFF9F7FF),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: DocuMindColors.tint,
            child: Icon(icon, color: DocuMindColors.primary, size: 19),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 3),
                Text(
                  description,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FolderChoiceTile extends StatelessWidget {
  const _FolderChoiceTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.checked,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool checked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return _SurfaceCard(
      padding: EdgeInsets.zero,
      child: CheckboxListTile(
        value: checked,
        onChanged: (value) => onChanged(value ?? false),
        activeColor: DocuMindColors.primary,
        controlAffinity: ListTileControlAffinity.trailing,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        secondary: Icon(icon, color: DocuMindColors.primary),
        title: Text(title, style: Theme.of(context).textTheme.titleMedium),
        subtitle: Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
      ),
    );
  }
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _SubpageScaffold(
      title: 'Profile',
      subtitle: 'A private workspace for your documents.',
      onBack: () => Navigator.of(context).maybePop(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        children: [
          _SurfaceCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 34,
                  backgroundColor: Theme.of(context)
                      .colorScheme
                      .primaryContainer,
                  child: Icon(
                    Icons.person_outline_rounded,
                    size: 34,
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Your local workspace',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 6),
                Text(
                  'Sign-in isn’t part of this demo. Your documents stay on this device.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _SurfaceCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              minVerticalPadding: 12,
              leading: Icon(
                Icons.folder_copy_outlined,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: Text(
                'Folders & Index',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              subtitle: Text(
                'Choose folders and on-device search preferences',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _openScreen(context, const FolderSettingsScreen()),
            ),
          ),
          const SizedBox(height: 10),
          _SurfaceCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              minVerticalPadding: 12,
              leading: Icon(
                Icons.replay_rounded,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: Text(
                'Replay introduction',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              subtitle: Text(
                'See how DocuMind finds documents and cites answers',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _replayOnboarding(context),
            ),
          ),
        ],
      ),
    );
  }
}

class FolderSettingsScreen extends StatefulWidget {
  const FolderSettingsScreen({super.key});

  @override
  State<FolderSettingsScreen> createState() => _FolderSettingsScreenState();
}

class _FolderSettingsScreenState extends State<FolderSettingsScreen> {
  final List<bool> _included = [true, true, true, false];
  bool _ocrEnabled = true;
  bool _autoIndex = true;
  bool _semanticMatching = true;

  @override
  Widget build(BuildContext context) {
    return _SubpageScaffold(
      title: 'Folders & Index',
      subtitle:
          'Choose which directories DocuMind scans and how OCR runs on-device.',
      trailing: const _OnDevicePill(),
      onBack: () => Navigator.of(context).maybePop(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        children: [
          Row(
            children: [
              const Expanded(child: _SectionTitle('Indexed folders')),
              const _StatusPill(
                label: '1,284 files',
                color: DocuMindColors.green,
              ),
            ],
          ),
          const SizedBox(height: 10),
          _SettingsFolderTile(
            title: 'Downloads',
            subtitle: '512 files · PDFs & receipts',
            checked: _included[0],
            onChanged: (value) => setState(() => _included[0] = value),
          ),
          const SizedBox(height: 8),
          _SettingsFolderTile(
            title: 'Documents',
            subtitle: '644 files · Contracts & notes',
            checked: _included[1],
            onChanged: (value) => setState(() => _included[1] = value),
          ),
          const SizedBox(height: 8),
          _SettingsFolderTile(
            title: 'Scans & images',
            subtitle: '128 files · OCR enabled',
            checked: _included[2],
            onChanged: (value) => setState(() => _included[2] = value),
          ),
          const SizedBox(height: 8),
          _SettingsFolderTile(
            title: 'Shared',
            subtitle: 'Excluded · Tap to include',
            checked: _included[3],
            onChanged: (value) => setState(() => _included[3] = value),
          ),
          const SizedBox(height: 22),
          const _SectionTitle('AI & OCR preferences'),
          const SizedBox(height: 10),
          _SurfaceCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                _PreferenceSwitch(
                  title: 'On-device OCR',
                  subtitle: 'Extract text from scanned PDFs and photos',
                  value: _ocrEnabled,
                  onChanged: (value) => setState(() => _ocrEnabled = value),
                ),
                const Divider(height: 1, indent: 15, endIndent: 15),
                _PreferenceSwitch(
                  title: 'Auto-index new files',
                  subtitle: 'Scan new downloads in the background',
                  value: _autoIndex,
                  onChanged: (value) => setState(() => _autoIndex = value),
                ),
                const Divider(height: 1, indent: 15, endIndent: 15),
                _PreferenceSwitch(
                  title: 'Semantic AI matching',
                  subtitle: 'Match meaning, not just exact keywords',
                  value: _semanticMatching,
                  onChanged: (value) =>
                      setState(() => _semanticMatching = value),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SurfaceCard(
            padding: const EdgeInsets.all(15),
            child: Row(
              children: [
                const Icon(
                  Icons.storage_rounded,
                  color: DocuMindColors.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Local index',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        '42.6 MB',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () =>
                      _openScreen(context, const ScanProgressScreen()),
                  icon: const Icon(Icons.sync_rounded, size: 17),
                  label: const Text('Rebuild'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _SurfaceCard(
            padding: const EdgeInsets.all(15),
            child: Row(
              children: [
                const Icon(Icons.replay_rounded, color: DocuMindColors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'App introduction',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        'Replay the DocuMind introduction',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => _replayOnboarding(context),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  child: const Text('Replay'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () => _confirmClearIndex(context),
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Clear cached index'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFBA1A1A),
              minimumSize: const Size.fromHeight(48),
              side: const BorderSide(color: Color(0xFFE9C9C6)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Settings changes in this screen are temporary demo state.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(fontSize: 11),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmClearIndex(BuildContext context) async {
    final shouldClear = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear cached index?'),
        content: const Text(
          'This demo does not access or modify any local files.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (shouldClear == true && mounted) {
      _showMessage(this.context, 'Demo only — no index was changed.');
    }
  }
}

class _SettingsFolderTile extends StatelessWidget {
  const _SettingsFolderTile({
    required this.title,
    required this.subtitle,
    required this.checked,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool checked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return _SurfaceCard(
      padding: EdgeInsets.zero,
      child: CheckboxListTile(
        value: checked,
        onChanged: (value) => onChanged(value ?? false),
        activeColor: DocuMindColors.primary,
        controlAffinity: ListTileControlAffinity.trailing,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        secondary: const Icon(
          Icons.folder_rounded,
          color: DocuMindColors.primary,
        ),
        title: Text(title, style: Theme.of(context).textTheme.titleMedium),
        subtitle: Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
      ),
    );
  }
}

class _PreferenceSwitch extends StatelessWidget {
  const _PreferenceSwitch({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      value: value,
      onChanged: onChanged,
      activeThumbColor: DocuMindColors.primary,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14),
      title: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 14),
      ),
      subtitle: Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
    );
  }
}

class _SubpageScaffold extends StatelessWidget {
  const _SubpageScaffold({
    required this.title,
    required this.onBack,
    required this.child,
    this.trailing,
    this.subtitle = '',
    this.showMascot = false,
  });

  final String title;
  final VoidCallback onBack;
  final Widget child;
  final Widget? trailing;
  final String subtitle;
  final bool showMascot;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DocuMindColors.tintStrong,
      body: _mobileFrame(
        context,
        SafeArea(
          top: false,
          child: Column(
            children: [
              _GradientHeader(
                title: title,
                subtitle: subtitle,
                onBack: onBack,
                trailing: trailing,
                showMascot: showMascot,
                height: 150,
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

class _SurfaceCard extends StatelessWidget {
  const _SurfaceCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: DocuMindColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: DocuMindColors.outline.withValues(alpha: .7)),
        boxShadow: [
          BoxShadow(
            color: DocuMindColors.primary.withValues(alpha: .055),
            blurRadius: 17,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
