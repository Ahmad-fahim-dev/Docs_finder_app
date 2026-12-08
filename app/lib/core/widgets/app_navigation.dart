part of '../../app.dart';

void _showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
      ),
    );
}

String _scanSummary(ScanResult result) {
  if (result.cancelled) {
    return result.isWholeStorage
        ? 'Storage scan cancelled. Documents indexed so far remain searchable.'
        : 'Scan cancelled. Earlier indexed documents were kept.';
  }
  if (result.errors == 0 && result.warningCount == 0) {
    return result.isWholeStorage
        ? 'Scanned shared storage and indexed '
              '${result.indexedFiles} documents.'
        : 'Scanned ${result.indexedFiles} documents.';
  }
  if (result.errors == 0) {
    return 'Indexed ${result.indexedFiles} documents. Text could not be '
        'extracted from ${result.warningCount}; they remain searchable by name.';
  }
  final firstError = result.errorMessages.isEmpty
      ? ''
      : ' ${result.errorMessages.first}';
  final scanDescription = result.isWholeStorage
      ? 'Scanned shared storage and indexed'
      : 'Scanned';
  return '$scanDescription ${result.indexedFiles} documents with '
      '${result.errors} issue${result.errors == 1 ? '' : 's'}.$firstError'
      '${result.warningCount == 0 ? '' : ' '
                '${result.warningCount} files were indexed by name only.'}';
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
