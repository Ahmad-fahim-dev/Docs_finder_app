import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

abstract final class AppDurations {
  static const instant = Duration(milliseconds: 100);
  static const fast = Duration(milliseconds: 180);
  static const base = Duration(milliseconds: 280);
  static const normal = Duration(milliseconds: 280);
  static const slow = Duration(milliseconds: 420);
  static const hero = Duration(milliseconds: 600);
  static const page = Duration(milliseconds: 400);
}

abstract final class AppCurves {
  static const easeOutCubic = Cubic(0.215, 0.61, 0.355, 1);
  static const standard = Cubic(0.215, 0.61, 0.355, 1);
  static const easeInOutCubic = Cubic(0.645, 0.045, 0.355, 1);
  static const decelerate = Cubic(0.05, 0.7, 0.1, 1);
  static const accelerate = Cubic(0.7, 0, 1, 1);
  static const subtleSpring = Cubic(0.2, 0.8, 0.2, 1);
  static const emphasized = Cubic(0.2, 0, 0, 1);
}

abstract final class AppStagger {
  static const step = Duration(milliseconds: 50);
  static const maxItems = 8;
}

abstract final class MotionPrefs {
  static bool reduceMotion(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MotionScope>()?.reduceMotion ??
      MediaQuery.maybeOf(context)?.disableAnimations ??
      false;

  static Duration duration(BuildContext context, Duration duration) =>
      reduceMotion(context) ? Duration.zero : duration;
}

class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = AppDurations.normal,
    this.curve = AppCurves.easeOutCubic,
    this.offset = const Offset(0, .035),
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final Curve curve;
  final Offset offset;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _delayTimer;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateMotionPreference();
  }

  @override
  void didUpdateWidget(covariant FadeSlideIn oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration ||
        oldWidget.delay != widget.delay) {
      _controller.duration = widget.duration;
      _delayTimer?.cancel();
      _started = false;
      _updateMotionPreference();
    }
  }

  void _updateMotionPreference() {
    if (MotionPrefs.reduceMotion(context)) {
      _delayTimer?.cancel();
      _started = true;
      _controller.value = 1;
      return;
    }
    if (_started) return;
    _started = true;
    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      _delayTimer = Timer(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MotionPrefs.reduceMotion(context)) return widget.child;
    final slide = Tween<Offset>(
      begin: widget.offset,
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: widget.curve));
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _controller.value,
        child: FractionalTranslation(translation: slide.value, child: child),
      ),
    );
  }
}

class StaggeredList extends StatelessWidget {
  const StaggeredList({
    super.key,
    required this.children,
    this.stagger = AppStagger.step,
    this.maxAnimatedItems = AppStagger.maxItems,
  });

  final List<Widget> children;
  final Duration stagger;
  final int maxAnimatedItems;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < children.length; index++)
          if (index < maxAnimatedItems)
            FadeSlideIn(
              key: ValueKey('staggered-$index'),
              delay: stagger * index,
              child: children[index],
            )
          else
            children[index],
      ],
    );
  }
}

class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    required this.onTap,
    this.scale = .975,
    this.haptics = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final bool haptics;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  void _setPressed(bool pressed) {
    if (!mounted || _pressed == pressed) return;
    setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final isDisabled = widget.onTap == null;
    final reduced = MotionPrefs.reduceMotion(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: isDisabled ? null : (_) => _setPressed(true),
      onTapCancel: isDisabled ? null : () => _setPressed(false),
      onTapUp: isDisabled
          ? null
          : (_) {
              _setPressed(false);
              if (widget.haptics && !reduced) {
                HapticFeedback.lightImpact();
              }
              widget.onTap?.call();
            },
      child: AnimatedScale(
        scale: _pressed && !reduced ? widget.scale : 1,
        duration: MotionPrefs.duration(context, AppDurations.fast),
        curve: _pressed ? AppCurves.standard : AppCurves.subtleSpring,
        child: Semantics(
          button: true,
          enabled: !isDisabled,
          onTap: widget.onTap,
          child: widget.child,
        ),
      ),
    );
  }
}

class AnimatedCounter extends StatelessWidget {
  const AnimatedCounter({
    super.key,
    required this.value,
    this.duration = AppDurations.slow,
    this.curve = AppCurves.easeOutCubic,
    this.style,
    this.semanticsLabel,
    this.suffix = '',
  });

  final double value;
  final Duration duration;
  final Curve curve;
  final TextStyle? style;
  final String? semanticsLabel;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value),
      duration: MotionPrefs.duration(context, duration),
      curve: curve,
      builder: (context, animatedValue, _) {
        final label = '${animatedValue.round()}$suffix';
        return Semantics(
          label: semanticsLabel,
          value: label,
          child: ExcludeSemantics(
            child: Text(
              label,
              style: style?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        );
      },
    );
  }
}

class ShimmerSkeleton extends StatefulWidget {
  const ShimmerSkeleton({
    super.key,
    this.width,
    this.height = 16,
    this.borderRadius = 8,
    this.baseColor,
    this.highlightColor,
    this.child,
  });

  final double? width;
  final double height;
  final double borderRadius;
  final Color? baseColor;
  final Color? highlightColor;
  final Widget? child;

  @override
  State<ShimmerSkeleton> createState() => _ShimmerSkeletonState();
}

class _ShimmerSkeletonState extends State<ShimmerSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: AppDurations.slow);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MotionPrefs.reduceMotion(context) ||
        !TickerMode.valuesOf(context).enabled) {
      _controller
        ..stop()
        ..value = .5;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final base = widget.baseColor ?? colorScheme.surfaceContainerLow;
    final highlight =
        widget.highlightColor ?? colorScheme.surfaceContainerHighest;
    final reduced = MotionPrefs.reduceMotion(context);
    return Semantics(
      label: 'Loading',
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final progress = reduced ? .5 : _controller.value;
            final shift = -1.2 + progress * 2.4;
            return Container(
              width: widget.width,
              height: widget.height,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(widget.borderRadius),
                gradient: LinearGradient(
                  begin: Alignment(shift - .7, 0),
                  end: Alignment(shift + .7, 0),
                  colors: [base, highlight, base],
                  stops: const [0, .5, 1],
                ),
              ),
              child: widget.child,
            );
          },
        ),
      ),
    );
  }
}

class SearchResultsSkeleton extends StatelessWidget {
  const SearchResultsSkeleton({super.key, this.itemCount = 3});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ShimmerSkeleton(width: 132, height: 18),
        const SizedBox(height: 12),
        for (var index = 0; index < math.min(itemCount, 8); index++) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: Row(
              children: [
                const ShimmerSkeleton(width: 40, height: 40, borderRadius: 12),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      ShimmerSkeleton(width: 150, height: 14),
                      SizedBox(height: 8),
                      ShimmerSkeleton(width: 100, height: 11),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                const ShimmerSkeleton(width: 32, height: 12),
              ],
            ),
          ),
          if (index + 1 < math.min(itemCount, 8)) const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class MotionScope extends InheritedWidget {
  const MotionScope({
    super.key,
    required this.reduceMotion,
    required super.child,
  });

  final bool reduceMotion;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MotionScope>()?.reduceMotion ??
      MotionPrefs.reduceMotion(context);

  @override
  bool updateShouldNotify(MotionScope oldWidget) =>
      reduceMotion != oldWidget.reduceMotion;
}

class StaggeredReveal extends StatelessWidget {
  const StaggeredReveal({
    super.key,
    required this.children,
    this.step = AppStagger.step,
    this.direction = Offset.zero,
    this.distance = 16,
  });

  final List<Widget> children;
  final Duration step;
  final Offset direction;
  final double distance;

  @override
  Widget build(BuildContext context) {
    final itemCount = math.min(children.length, AppStagger.maxItems);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < children.length; index++)
          if (index < itemCount)
            FadeSlideIn(
              key: ValueKey('revealed-$index'),
              delay: step * index,
              offset: direction == Offset.zero
                  ? Offset(0, distance / 400)
                  : Offset(
                      direction.dx * distance / 400,
                      direction.dy * distance / 400,
                    ),
              child: children[index],
            )
          else
            children[index],
      ],
    );
  }
}

class AnimatedNumber extends StatelessWidget {
  const AnimatedNumber({
    super.key,
    required this.value,
    this.duration = AppDurations.slow,
    this.style,
    this.semanticsLabel,
    this.suffix = '',
  });

  final double value;
  final Duration duration;
  final TextStyle? style;
  final String? semanticsLabel;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    return AnimatedCounter(
      value: value,
      duration: duration,
      style: style?.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      semanticsLabel: semanticsLabel,
      suffix: suffix,
    );
  }
}

abstract final class GentleSpring {
  static const spring = SpringDescription(mass: 1, stiffness: 350, damping: 28);
}

class FadeThroughRoute<T> extends PageRouteBuilder<T> {
  FadeThroughRoute({required Widget screen})
    : super(
        transitionDuration: AppDurations.base,
        reverseTransitionDuration: const Duration(milliseconds: 196),
        pageBuilder: (context, animation, secondaryAnimation) => screen,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final fade = CurvedAnimation(
            parent: animation,
            curve: AppCurves.decelerate,
            reverseCurve: AppCurves.accelerate,
          );
          if (MotionScope.of(context)) {
            return FadeTransition(opacity: fade, child: child);
          }
          return FadeTransition(
            opacity: fade,
            child: ScaleTransition(
              scale: Tween<double>(begin: .98, end: 1).animate(fade),
              child: child,
            ),
          );
        },
      );
}

class SharedAxisRoute<T> extends PageRouteBuilder<T> {
  SharedAxisRoute({required Widget screen, this.horizontal = true})
    : super(
        transitionDuration: AppDurations.base,
        reverseTransitionDuration: const Duration(milliseconds: 196),
        pageBuilder: (context, animation, secondaryAnimation) => screen,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final incoming = CurvedAnimation(
            parent: animation,
            curve: AppCurves.decelerate,
            reverseCurve: AppCurves.accelerate,
          );
          if (MotionScope.of(context)) {
            return FadeTransition(opacity: incoming, child: child);
          }
          final offset = horizontal
              ? Tween<Offset>(begin: const Offset(.04, 0), end: Offset.zero)
              : Tween<Offset>(begin: const Offset(0, .04), end: Offset.zero);
          return FadeTransition(
            opacity: incoming,
            child: SlideTransition(
              position: offset.animate(incoming),
              child: child,
            ),
          );
        },
      );

  final bool horizontal;
}

class ContainerTransformRoute<T> extends PageRouteBuilder<T> {
  ContainerTransformRoute({required Widget screen})
    : super(
        transitionDuration: AppDurations.slow,
        reverseTransitionDuration: AppDurations.base,
        pageBuilder: (context, animation, secondaryAnimation) => screen,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: AppCurves.emphasized,
            reverseCurve: AppCurves.accelerate,
          );
          if (MotionScope.of(context)) {
            return FadeTransition(opacity: curved, child: child);
          }
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: .94, end: 1).animate(curved),
              alignment: Alignment.topCenter,
              child: child,
            ),
          );
        },
      );
}
