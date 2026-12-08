part of '../../../app.dart';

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
      eyebrow: 'WELCOME TO DOCFINDER',
      title: 'Your documents, found in seconds.',
      description:
          'DocFinder searches the files on your phone — by name and by the text inside them — all without leaving your device.',
    ),
    _OnboardingPageData(
      eyebrow: 'SEARCH NATURALLY',
      title: 'Find the right file, faster.',
      description:
          'Type in plain language like “my lease deposit” and let DocFinder locate the matching document.',
    ),
    _OnboardingPageData(
      eyebrow: 'ANSWERS WITH SOURCES',
      title: 'See exactly where it came from.',
      description:
          'Review the matching document and extracted text, with the source file cited for every result.',
    ),
    _OnboardingPageData(
      eyebrow: 'PRIVATE BY DESIGN',
      title: 'Your documents stay on your phone.',
      description:
          'Choose a folder. Search and extracted text stay on this device — nothing is uploaded.',
    ),
    _OnboardingPageData(
      eyebrow: 'SUPPORTED FILE TYPES',
      title: 'PDF, DOCX, TXT, MD, CSV, PPTX, XLSX.',
      description:
          'Index and search the most common document formats stored on your device.',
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
                        'DocFinder',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(),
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
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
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
                        ?.copyWith(height: 1.2),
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
                        ?.copyWith(height: 1.55),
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
    if (largeText && _pulse.isAnimating) {
      _pulse
        ..stop()
        ..value = 0;
    }
    final page = widget.pageController.hasClients
        ? widget.pageController.page ?? widget.index.toDouble()
        : widget.index.toDouble();
    final distance = (page - widget.index).abs().clamp(0.0, 1.0).toDouble();
    final visibility = (1 - distance * .35).clamp(.65, 1.0).toDouble();
    return SizedBox(
      height: largeText ? 180 : 230,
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
                  width: largeText ? 160 : 210,
                  height: largeText ? 160 : 210,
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
                  0 => Icons.info_outlined,
                  1 => Icons.manage_search_rounded,
                  2 => Icons.article_outlined,
                  3 => Icons.privacy_tip_outlined,
                  _ => Icons.description_outlined,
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
                    0 => _WelcomeIllustration(),
                    1 => _SearchIllustration(),
                    2 => _CitationIllustration(),
                    3 => _PrivacyIllustration(),
                    _ => _FileTypesIllustration(),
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
                    Icons.manage_search_rounded,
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
              detail: 'Example document · local result',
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
                    'Example result',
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
                _StatusPill(
                  label: 'Illustration',
                  color: DocuMindColors.primary,
                ),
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
          Positioned(top: 19, right: 30, child: _MascotAvatar(size: 84)),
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

class _WelcomeIllustration extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 250,
      height: 220,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 170,
            height: 170,
            decoration: BoxDecoration(
              color: DocuMindColors.tintStrong,
              shape: BoxShape.circle,
              border: Border.all(
                color: DocuMindColors.primary.withValues(alpha: .1),
              ),
            ),
          ),
          const Positioned(
            top: 22,
            right: 32,
            child: _MascotAvatar(size: 80),
          ),
          Positioned(
            left: 12,
            right: 18,
            bottom: 22,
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
                    Icons.device_unknown_rounded,
                    color: DocuMindColors.primary,
                    size: 17,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Searches locally on your phone',
                      style: TextStyle(
                        color: DocuMindColors.ink,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.done_rounded,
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

class _FileTypesIllustration extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final files = [
      {'icon': Icons.picture_as_pdf_rounded, 'name': 'PDF'},
      {'icon': Icons.description_rounded, 'name': 'DOCX'},
      {'icon': Icons.text_fields_rounded, 'name': 'TXT'},
      {'icon': Icons.insert_drive_file_rounded, 'name': 'CSV'},
      {'icon': Icons.insert_drive_file_rounded, 'name': 'PPTX'},
      {'icon': Icons.insert_drive_file_rounded, 'name': 'XLSX'},
    ];

    return SizedBox(
      width: 250,
      height: 220,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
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
            child: const Icon(
              Icons.description_outlined,
              color: DocuMindColors.primary,
              size: 48,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: files
                .map(
                  (f) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: DocuMindColors.outline),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          f['icon'] as IconData,
                          size: 14,
                          color: DocuMindColors.primary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          f['name'] as String,
                          style: const TextStyle(
                            color: DocuMindColors.ink,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}

class _MascotAvatar extends StatelessWidget {
  const _MascotAvatar({this.size = 84});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: DocuMindColors.primary,
        shape: BoxShape.circle,
      ),
      child: const Icon(
        Icons.chat_bubble_outline_rounded,
        color: Colors.white,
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
    final label = child is Text ? (child as Text).data : null;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      liveRegion: onPressed == null,
      label: onPressed == null ? 'Action in progress' : label,
      onTap: onPressed,
      child: PressableScale(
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
                      duration: MotionPrefs.duration(
                        context,
                        AppDurations.fast,
                      ),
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
      ),
    );
  }
}
