import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';

class ShakeDetector extends StatefulWidget {
  const ShakeDetector({
    super.key,
    required this.onShake,
    required this.child,
  });

  final VoidCallback onShake;
  final Widget child;

  @override
  State<ShakeDetector> createState() => _ShakeDetectorState();
}

class _ShakeDetectorState extends State<ShakeDetector>
    with WidgetsBindingObserver {
  static const _shakeThreshold = 15.0;
  static const _cooldown = Duration(seconds: 2);

  StreamSubscription<UserAccelerometerEvent>? _subscription;
  DateTime? _lastShakeAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startListening();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startListening();
    } else {
      _stopListening();
    }
  }

  void _startListening() {
    if (_subscription != null ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }

    _subscription = userAccelerometerEventStream(
      samplingPeriod: SensorInterval.uiInterval,
    ).listen(
      _onAccelerometerEvent,
      onError: (Object error, StackTrace stackTrace) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'shake detector',
            context: ErrorDescription('while listening to the accelerometer'),
          ),
        );
      },
    );
  }

  void _onAccelerometerEvent(UserAccelerometerEvent event) {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;

    final acceleration = math.sqrt(
      event.x * event.x + event.y * event.y + event.z * event.z,
    );
    if (acceleration < _shakeThreshold) return;

    final now = DateTime.now();
    if (_lastShakeAt != null && now.difference(_lastShakeAt!) < _cooldown) {
      return;
    }

    _lastShakeAt = now;
    unawaited(HapticFeedback.mediumImpact());
    widget.onShake();
  }

  void _stopListening() {
    final subscription = _subscription;
    _subscription = null;
    if (subscription != null) unawaited(subscription.cancel());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopListening();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
