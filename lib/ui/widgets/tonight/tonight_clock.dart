import 'dart:async';

import 'package:flutter/foundation.dart';

/// The moment the Tonight card shows (#370), renewed when the minute changes.
class TonightClock extends ChangeNotifier {
  /// Creates the clock; the source of time can be replaced in tests.
  TonightClock({this._now = DateTime.now}) {
    _schedule();
  }

  final DateTime Function() _now;
  late Timer _timer;

  /// The current moment, in the phone's time zone.
  DateTime get now => _now();

  // Waits for the next full minute, as the card shows no seconds.
  void _schedule() {
    final at = _now();
    final intoMinute = Duration(
      seconds: at.second,
      milliseconds: at.millisecond,
      microseconds: at.microsecond,
    );
    _timer = Timer(const Duration(minutes: 1) - intoMinute, () {
      notifyListeners();
      _schedule();
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }
}
