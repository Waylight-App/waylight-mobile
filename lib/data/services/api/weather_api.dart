import 'package:waylight_mobile/data/services/api/api_client.dart';
import 'package:waylight_mobile/domain/models/api_exception.dart';
import 'package:waylight_mobile/domain/models/place.dart';
import 'package:waylight_mobile/domain/models/server_address.dart';
import 'package:waylight_mobile/domain/models/weather.dart';
import 'package:waylight_mobile/utils/result.dart';

/// The weather endpoint of the server (`api/modules/weather.yaml`).
class WeatherApi {
  /// Creates the service on top of an [ApiClient].
  const WeatherApi(this._client);

  final ApiClient _client;

  /// Reads `GET /api/weather` for a place.
  Future<Result<Weather>> weather(
    ServerAddress server, {
    required double lat,
    required double lon,
  }) async {
    final uri = server
        .resolve('/api/weather')
        .replace(queryParameters: {'lat': '$lat', 'lon': '$lon'});
    final result = await _client.getJson(uri);
    switch (result) {
      case Ok(:final value):
        final weather = parseWeather(value);
        return weather == null
            ? const Result.error(ApiException(ApiFailure.server))
            : Result.ok(weather);
      case Error(:final error):
        return Result.error(error);
    }
  }

  /// Searches places by name (`GET /api/weather/places?q=`).
  ///
  /// Region and country names come in [language] ("en", "de"); empty
  /// leaves the choice to the server.
  Future<Result<List<Place>>> places(
    ServerAddress server,
    String query, {
    String language = '',
  }) async {
    final uri = server
        .resolve('/api/weather/places')
        .replace(
          queryParameters: {
            'q': query,
            if (language.isNotEmpty) 'lang': language,
          },
        );
    return switch (await _client.getJson(uri)) {
      Ok(:final value) => switch (parsePlaces(value)) {
        final places? => Result.ok(places),
        null => const Result.error(ApiException(ApiFailure.server)),
      },
      Error(:final error) => Result.error(error),
    };
  }
}

/// Maps the JSON of `GET /api/weather/places`; `null` if it does not
/// match.
List<Place>? parsePlaces(Object? json) => switch (json) {
  final List<Object?> places => [
    for (final p in places)
      if (p
          case {
                'name': final String name,
                'lat': final num lat,
                'lon': final num lon,
              } &&
              final Map<String, Object?> o)
        Place(
          name: name,
          lat: lat.toDouble(),
          lon: lon.toDouble(),
          region: switch (o['region']) {
            final String r => r,
            _ => '',
          },
          country: switch (o['country']) {
            final String c => c,
            _ => '',
          },
        ),
  ],
  _ => null,
};

/// Maps the JSON of `GET /api/weather`; `null` if it does not match.
Weather? parseWeather(Object? json) {
  if (json case {
    'temperature': final num temperature,
    'apparentTemperature': final num apparent,
    'weatherCode': final int code,
    'days': final List<Object?> days,
  }) {
    final parsed = <ForecastDay>[];
    for (final day in days) {
      if (day case {
        'date': final String date,
        'temperatureMin': final num min,
        'temperatureMax': final num max,
        'weatherCode': final int dayCode,
      }) {
        final parsedDate = DateTime.tryParse(date);
        if (parsedDate == null) return null;
        parsed.add(
          ForecastDay(
            date: parsedDate,
            min: min.toDouble(),
            max: max.toDouble(),
            condition: WeatherCondition.fromCode(dayCode),
            precipitationProbability: switch (day['precipitationProbability']) {
              final int p => p,
              _ => 0,
            },
            sunrise: _instant(day['sunrise']),
            sunset: _instant(day['sunset']),
          ),
        );
      } else {
        return null;
      }
    }
    return Weather(
      temperature: temperature.toDouble(),
      apparentTemperature: apparent.toDouble(),
      condition: WeatherCondition.fromCode(code),
      days: parsed,
      isDay: json['isDay'] != false,
      hours: _hours(json['hours']),
      rainNotice: _rainNotice(json['rainNotice']),
    );
  }
  return null;
}

/// A moment such as the server's `sunrise` in local time; `null` if absent or
/// unreadable.
DateTime? _instant(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toLocal() : null;

/// The hours of the forecast; entries that do not match are left out, as
/// old servers send none.
List<WeatherHour> _hours(Object? json) => switch (json) {
  final List<Object?> hours => [
    for (final h in hours)
      if (h
          case {
                'time': final String time,
                'temperature': final num temperature,
                'weatherCode': final int code,
              } &&
              final Map<String, Object?> o)
        if (DateTime.tryParse(time)?.toLocal() case final at?)
          WeatherHour(
            time: at,
            temperature: temperature.toDouble(),
            condition: WeatherCondition.fromCode(code),
            precipitationProbability: switch (o['precipitationProbability']) {
              final num p => p.round(),
              _ => 0,
            },
          ),
  ],
  _ => const [],
};

/// The rain notice, or `null` if none is due or it does not match.
RainNotice? _rainNotice(Object? json) {
  if (json case {'from': final String from, 'kind': final String kind}
      when json is Map<String, Object?>) {
    final at = DateTime.tryParse(from)?.toLocal();
    if (at == null) return null;
    return RainNotice(
      from: at,
      snow: kind == 'snow',
      ongoing: json['ongoing'] == true,
    );
  }
  return null;
}
