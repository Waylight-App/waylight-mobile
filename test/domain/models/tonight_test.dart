import 'package:flutter_test/flutter_test.dart';
import 'package:waylight_mobile/domain/models/tonight.dart';
import 'package:waylight_mobile/domain/models/weather.dart';

WeatherHour _hour(DateTime time, double t, {int rain = 0}) => WeatherHour(
  time: time,
  temperature: t,
  condition: WeatherCondition.fromCode(0),
  precipitationProbability: rain,
);

Weather _weather(List<WeatherHour> hours, {DateTime? sunset}) => Weather(
  temperature: 10,
  apparentTemperature: 8,
  condition: WeatherCondition.fromCode(0),
  hours: hours,
  days: [
    ForecastDay(
      date: DateTime(2026, 12, 5),
      min: 2,
      max: 12,
      condition: WeatherCondition.fromCode(0),
      precipitationProbability: 0,
      sunset: sunset,
    ),
  ],
);

void main() {
  final now = DateTime(2026, 12, 5, 15, 10);
  final hours = [
    for (var h = 15; h < 24; h++)
      _hour(DateTime(2026, 12, 5, h), 20.0 - h, rain: h == 20 ? 60 : 10),
    for (var h = 0; h < 12; h++) _hour(DateTime(2026, 12, 6, h), h - 4.0),
  ];

  test('takes the evening, tomorrow morning and the sunset (#370)', () {
    final o = TonightOutlook.of(
      _weather(hours, sunset: DateTime(2026, 12, 5, 16, 20)),
      now,
    );
    expect(o.evening?.from, 2);
    expect(o.evening?.to, -3);
    expect(o.evening?.rainFrom, DateTime(2026, 12, 5, 20));
    expect(o.morning, 2);
    expect(o.frost, isFalse);
    expect(o.sunset, DateTime(2026, 12, 5, 16, 20));
  });

  test('leaves out what is over or not forecast', () {
    final late = DateTime(2026, 12, 5, 23, 30);
    final o = TonightOutlook.of(
      _weather([
        _hour(DateTime(2026, 12, 6, 7), -1),
      ], sunset: DateTime(2026, 12, 5, 16, 20)),
      late,
    );
    expect(o.evening, isNull);
    expect(o.sunset, isNull);
    expect(o.morning, -1);
    expect(o.frost, isTrue);
    expect(TonightOutlook.of(_weather(const []), now).isEmpty, isTrue);
  });

  test('takes the coming morning after midnight', () {
    final night = DateTime(2026, 12, 6, 1);
    final o = TonightOutlook.of(
      _weather([
        _hour(DateTime(2026, 12, 6, 7), -2),
        _hour(DateTime(2026, 12, 7, 7), 5),
      ]),
      night,
    );
    expect(o.morning, -2);
  });

  test('calls no coming evening tonight after midnight', () {
    final o = TonightOutlook.of(
      _weather([_hour(DateTime(2026, 12, 6, 19), 4)]),
      DateTime(2026, 12, 6, 1, 30),
    );
    expect(o.evening, isNull);
  });
}
