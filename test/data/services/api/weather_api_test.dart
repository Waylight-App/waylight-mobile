import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:waylight_mobile/data/services/api/api_client.dart';
import 'package:waylight_mobile/data/services/api/weather_api.dart';
import 'package:waylight_mobile/domain/models/weather.dart';
import 'package:waylight_mobile/utils/result.dart';

import '../../../testing/fakes/fake_server_repository.dart';

void main() {
  // Recorded from https://demo.getwaylight.app (GET /api/weather).
  final demo = File('test/fixtures/weather_demo.json').readAsStringSync();

  test('reads the weather of the demo', () {
    final weather = parseWeather(jsonDecode(demo))!;

    expect(weather.temperature, 14.2);
    expect(weather.condition, WeatherCondition.partlyCloudy);
    expect(weather.days, isNotEmpty);
    expect(weather.days.first.date, DateTime(2026, 11, 19));
    expect(weather.days.first.max, 16);
  });

  test('reads the day flag and the sun times; old servers read as day', () {
    final weather = parseWeather({
      'temperature': 3,
      'apparentTemperature': 1,
      'weatherCode': 0,
      'isDay': false,
      'days': [
        {
          'date': '2026-11-19',
          'temperatureMin': 1,
          'temperatureMax': 5,
          'weatherCode': 0,
          'sunrise': '2026-11-19T06:30:00Z',
          'sunset': '2026-11-19T16:45:00+01:00',
        },
        {
          'date': '2026-11-20',
          'temperatureMin': 1,
          'temperatureMax': 5,
          'weatherCode': 0,
          'sunrise': null,
        },
      ],
    })!;
    expect(weather.isDay, isFalse);
    // UTC and offset values both come out as local time.
    expect(
      weather.days.first.sunrise,
      DateTime.utc(2026, 11, 19, 6, 30).toLocal(),
    );
    expect(
      weather.days.first.sunset,
      DateTime.utc(2026, 11, 19, 15, 45).toLocal(),
    );
    expect(weather.days.last.sunrise, isNull);

    expect(parseWeather(jsonDecode(demo))!.isDay, isTrue);
  });

  test('reads the hours and the rain notice; old servers have none', () {
    Map<String, Object?> body(Map<String, Object?> extra) => {
      'temperature': 3,
      'apparentTemperature': 1,
      'weatherCode': 0,
      'days': <Object?>[],
      ...extra,
    };
    final weather = parseWeather(
      body({
        'hours': [
          {
            'time': '2026-11-19T08:00:00Z',
            'temperature': 3.4,
            'weatherCode': 61,
            'precipitationProbability': 70,
            'precipitation': 0.4,
          },
          {'time': 'x', 'temperature': 1, 'weatherCode': 0},
          {'time': '2026-11-19T09:00:00Z', 'temperature': 4, 'weatherCode': 3},
        ],
        'rainNotice': {
          'from': '2026-11-19T14:00:00Z',
          'kind': 'snow',
          'ongoing': false,
        },
      }),
    )!;

    expect(weather.hours, hasLength(2));
    expect(weather.hours.first.time.toUtc(), DateTime.utc(2026, 11, 19, 8));
    expect(weather.hours.first.condition, WeatherCondition.lightRain);
    expect(weather.hours.first.precipitationProbability, 70);
    expect(weather.hours.last.precipitationProbability, 0);
    expect(weather.rainNotice!.snow, isTrue);
    expect(weather.rainNotice!.ongoing, isFalse);
    expect(weather.rainNotice!.from.toUtc(), DateTime.utc(2026, 11, 19, 14));

    final old = parseWeather(body({'rainNotice': null}))!;
    expect(old.hours, isEmpty);
    expect(old.rainNotice, isNull);
    // Showing fewer days keeps both.
    expect(weather.withDays(0).hours, hasLength(2));
    expect(weather.withDays(0).rainNotice, isNotNull);
  });

  test('asks for place names in the interface language', () async {
    final asked = <Uri>[];
    final api = WeatherApi(
      ApiClient(
        client: MockClient((request) async {
          asked.add(request.url);
          return http.Response('[]', 200);
        }),
      ),
    );

    await api.places(testServer(), 'Oldenburg', language: 'de');
    await api.places(testServer(), 'Oldenburg');

    expect(asked.first.queryParameters, {'q': 'Oldenburg', 'lang': 'de'});
    expect(asked.last.queryParameters, {'q': 'Oldenburg'});
  });

  test('rejects other JSON', () {
    expect(parseWeather(null), isNull);
    expect(parseWeather({'temperature': 'warm'}), isNull);
  });

  test('asks the server for the place', () async {
    late Uri asked;
    final api = WeatherApi(
      ApiClient(
        client: MockClient((request) async {
          asked = request.url;
          return http.Response(demo, 200);
        }),
      ),
    );

    final result = await api.weather(testServer(), lat: 52.52, lon: 13.41);

    expect(result, isA<Ok<Weather>>());
    expect(asked.path, '/api/weather');
    expect(asked.queryParameters, {'lat': '52.52', 'lon': '13.41'});
  });

  test('maps WMO codes like the web interface', () {
    expect(WeatherCondition.fromCode(0), WeatherCondition.clearSky);
    expect(WeatherCondition.fromCode(57), WeatherCondition.freezingDrizzle);
    expect(
      WeatherCondition.fromCode(99),
      WeatherCondition.thunderstormWithHail,
    );
    expect(WeatherCondition.fromCode(42), WeatherCondition.unknown);
  });
}
