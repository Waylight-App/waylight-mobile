import 'dart:async';

import 'package:flutter/foundation.dart';

/// The moment the Tonight card shows (#370), renewed every second so the
/// minute changes on time.
class TonightClock extends ChangeNotifier {
  /// Creates the clock; the source of time and [tick] can be replaced in
  /// tests.
  TonightClock({
    this._now = DateTime.now,
    Duration tick = const Duration(seconds: 1),
  }) {
    _timer = Timer.periodic(tick, (_) => notifyListeners());
  }

  final DateTime Function() _now;
  late final Timer _timer;

  /// The current moment, in the phone's time zone.
  DateTime get now => _now();

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }
}
