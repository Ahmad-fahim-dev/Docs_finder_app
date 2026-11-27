import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/app_motion.dart';

class ConnectivityBanner extends StatefulWidget {
  const ConnectivityBanner({super.key});

  @override
  State<ConnectivityBanner> createState() => _ConnectivityBannerState();
}

class _ConnectivityBannerState extends State<ConnectivityBanner> {
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  bool? _isOffline;
  bool _statusUnavailable = false;

  @override
  void initState() {
    super.initState();
    _subscription = _connectivity.onConnectivityChanged.listen(
      _updateConnectivity,
      onError: _handleStatusError,
    );
    unawaited(_readInitialConnectivity());
  }

  Future<void> _readInitialConnectivity() async {
    try {
      _updateConnectivity(await _connectivity.checkConnectivity());
    } on Object {
      _handleStatusError();
    }
  }

  void _updateConnectivity(List<ConnectivityResult> results) {
    if (!mounted) return;
    setState(() {
      _isOffline =
          results.isEmpty ||
          results.every((result) => result == ConnectivityResult.none);
      _statusUnavailable = false;
    });
  }

  void _handleStatusError([Object? error]) {
    if (!mounted) return;
    setState(() {
      _isOffline = null;
      _statusUnavailable = true;
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visible = _isOffline == true || _statusUnavailable;
    final scheme = Theme.of(context).colorScheme;
    final reduceMotion = MotionPrefs.reduceMotion(context);
    final duration = MotionPrefs.duration(context, AppDurations.fast);
    return Semantics(
      liveRegion: true,
      child: AnimatedSlide(
        offset: visible || reduceMotion ? Offset.zero : const Offset(0, -1.2),
        duration: duration,
        curve: Curves.easeOutCubic,
        child: AnimatedSize(
          duration: duration,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: visible
              ? Container(
                  width: double.infinity,
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _statusUnavailable
                            ? Icons.wifi_tethering_error_rounded
                            : Icons.wifi_off_rounded,
                        color: scheme.onErrorContainer,
                        size: 18,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _statusUnavailable
                              ? 'Network status is unavailable.'
                              : 'No network connection. Your local files remain available.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: scheme.onErrorContainer),
                        ),
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ),
    );
  }
}
