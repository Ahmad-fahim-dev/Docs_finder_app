part of '../../app.dart';

class _SubpageScaffold extends StatelessWidget {
  const _SubpageScaffold({
    required this.title,
    required this.onBack,
    required this.child,
    this.subtitle = '',
  });

  final String title;
  final VoidCallback onBack;
  final Widget child;
  final String subtitle;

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
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
