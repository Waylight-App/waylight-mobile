import 'package:waylight_mobile/domain/models/weather.dart';

/// The evening of the Tonight card: its first and last temperature and the
/// hour rain starts, if it does.
typedef EveningOutlook = ({double from, double to, DateTime? rainFrom});

/// The outlook lines of the Tonight card (#370), worked out from the hourly
/// forecast the way the web interface does: the rest of this evening, the
/// coldest hour of tomorrow morning and today's sunset.
final class TonightOutlook {
  /// Creates the outlook.
  const TonightOutlook({this.evening, this.morning, this.sunset});

  /// Works the outlook out of [weather] at [now]; parts the forecast does
  /// not cover stay `null`.
  factory TonightOutlook.of(Weather weather, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    // After midnight the evening is over and the coming morning is still on
    // today's date.
    final beforeMorning = now.hour < morningStartHour;
    final tomorrow = beforeMorning
        ? today
        : DateTime(now.year, now.month, now.day + 1);
    final currentHour = DateTime(now.year, now.month, now.day, now.hour);
    final evening = [
      for (final h in weather.hours)
        if (!beforeMorning &&
            _sameDay(h.time, today) &&
            h.time.hour >= eveningStartHour &&
            !h.time.isBefore(currentHour))
          h,
    ];
    final morning = [
      for (final h in weather.hours)
        if (_sameDay(h.time, tomorrow) &&
            h.time.hour >= morningStartHour &&
            h.time.hour < morningEndHour)
          h.temperature,
    ];
    final sunset = weather.days.isEmpty ? null : weather.days.first.sunset;
    return TonightOutlook(
      evening: evening.isEmpty
          ? null
          : (
              from: evening.first.temperature,
              to: evening.last.temperature,
              rainFrom: [
                for (final h in evening)
                  if (h.precipitationProbability >= wetProbability) h.time,
              ].firstOrNull,
            ),
      morning: morning.isEmpty ? null : morning.reduce((a, b) => a < b ? a : b),
      sunset: sunset != null && sunset.isAfter(now) ? sunset : null,
    );
  }

  /// The hour the evening starts.
  static const int eveningStartHour = 18;

  /// The first hour of the morning.
  static const int morningStartHour = 6;

  /// The hour after the morning.
  static const int morningEndHour = 9;

  /// The chance of rain, in %, from which an hour counts as wet.
  static const int wetProbability = 50;

  /// The temperature, in °C, at or below which the morning has frost.
  static const double frostBelow = 0;

  /// The rest of this evening; `null` once it is over (until the morning
  /// starts) or not forecast.
  final EveningOutlook? evening;

  /// The lowest temperature of the coming morning between
  /// [morningStartHour] and [morningEndHour].
  final double? morning;

  /// Today's sunset while it is still ahead.
  final DateTime? sunset;

  /// Whether tomorrow morning brings frost.
  bool get frost => switch (morning) {
    final t? => t <= frostBelow,
    null => false,
  };

  /// Whether there is nothing to say.
  bool get isEmpty => evening == null && morning == null && sunset == null;

  static bool _sameDay(DateTime a, DateTime day) =>
      a.year == day.year && a.month == day.month && a.day == day.day;
}
