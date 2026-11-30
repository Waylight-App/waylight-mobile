import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:waylight_mobile/data/repositories/server/server_repository.dart';
import 'package:waylight_mobile/data/repositories/weather/weather_repository.dart';
import 'package:waylight_mobile/domain/models/api_exception.dart';
import 'package:waylight_mobile/domain/models/compact_derived.dart';
import 'package:waylight_mobile/domain/models/dashboard.dart';
import 'package:waylight_mobile/domain/models/place.dart';
import 'package:waylight_mobile/domain/models/weather.dart';
import 'package:waylight_mobile/ui/core/widget_size_scope.dart';
import 'package:waylight_mobile/ui/widgets/weather/weather_view_model.dart';
import 'package:waylight_mobile/ui/widgets/weather/weather_widget.dart';
import 'package:waylight_mobile/utils/result.dart';

import '../../../testing/fakes/fake_dashboard_repository.dart';
import '../../../testing/fakes/fake_places_repository.dart';
import '../../../testing/fakes/fake_server_repository.dart';
import '../../../testing/fakes/fake_weather_repository.dart';
import '../../../testing/pump_app.dart';

void main() {
  setUpAll(initializeDateFormatting);

  late FakeWeatherRepository weather;
  final servers = FakeServerRepository(current: testServer());

  setUp(() => weather = FakeWeatherRepository());

  WeatherViewModel create(Map<String, Object?> config) => WeatherViewModel(
    config: WeatherConfig.fromJson(config),
    serverRepository: servers,
    weatherRepository: weather,
  );

  test('loads the place of the widget and keeps its number of days', () async {
    final viewModel = create({'lat': 52.52, 'lon': 13.41, 'days': 2});
    await viewModel.load.execute();

    expect(weather.calls.single, (52.52, 13.41));
    expect((viewModel.load.result! as Ok<Weather>).value.days, hasLength(2));
    viewModel.dispose();
  });

  test('stores a place from the phone with its id on the widget', () async {
    final dashboard = FakeDashboardRepository();
    final places = FakePlacesRepository();
    final viewModel = WeatherViewModel(
      config: WeatherConfig.fromJson(const {}),
      serverRepository: servers,
      weatherRepository: weather,
      dashboardRepository: dashboard,
      placesRepository: places,
      widgetId: 'w',
    );
    expect(viewModel.canUseLocation, isTrue);

    final place =
        (await viewModel.useMyLocation('My location') as Ok<Place>).value;
    await viewModel.choosePlace.execute(place);

    expect(places.asked, ['My location']);
    expect(dashboard.updated['w'], containsPair('placeId', 'p1'));
    expect(viewModel.config.lat, 52.37);
    viewModel.dispose();
  });

  test('offers the location only where the phone can tell it', () {
    final viewModel = WeatherViewModel(
      config: WeatherConfig.fromJson(const {}),
      serverRepository: servers,
      weatherRepository: weather,
      dashboardRepository: FakeDashboardRepository(),
      placesRepository: FakePlacesRepository(canLocate: false),
      widgetId: 'w',
    );
    expect(viewModel.canUseLocation, isFalse);
    viewModel.dispose();
  });

  test('needs a place', () async {
    final viewModel = create({});
    await viewModel.load.execute();

    expect(
      (viewModel.load.result! as Error<Weather>).error,
      isA<NoPlaceException>(),
    );
    expect(weather.calls, isEmpty);
    viewModel.dispose();
  });

  test('reads the configuration leniently', () {
    final config = WeatherConfig.fromJson({'days': 9, 'label': ' Berlin '});
    expect(config.days, 5);
    expect(config.label, 'Berlin');
    expect(config.lat, isNull);
  });

  Future<void> pump(
    WidgetTester tester,
    Map<String, Object?> config, {
    (WidgetSize, Size)? tile,
  }) async {
    Widget view = WeatherWidget(
      widget: WidgetPlacement(id: 'w', kind: 'weather', config: config),
    );
    if (tile case (final size, final pixels)) {
      view = Align(
        alignment: Alignment.topLeft,
        child: SizedBox.fromSize(
          size: pixels,
          // Like the dashboard tile: the view is laid out in a scroll
          // view and told the height it has.
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: WidgetSizeScope(
              size: size,
              height: pixels.height,
              child: view,
            ),
          ),
        ),
      );
    }
    await tester.pumpScreen(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ServerRepository>.value(value: servers),
          Provider<WeatherRepository>.value(value: weather),
        ],
        child: view,
      ),
    );
    await tester.pumpAndSettle();
  }

  // The tiles of a narrow phone (360 dp): an overflow fails the test.
  const small = (WidgetSize.small, Size(150, 150));
  const strip = (WidgetSize.strip, Size(328, 70));

  testWidgets('fits a small tile (#211)', (tester) async {
    await pump(tester, {
      'lat': 1.0,
      'lon': 2.0,
      'label': 'A rather long place name',
    }, tile: small);

    expect(find.text('14 °C'), findsOneWidget);
    expect(find.text('8° / 16°'), findsOneWidget);
    expect(find.text(l10nEn.weatherFeelsLike(13)), findsNothing);
  });

  testWidgets('fits a strip on one line (#211)', (tester) async {
    await pump(tester, {'lat': 1.0, 'lon': 2.0}, tile: strip);

    expect(
      find.textContaining('14 °C · ${l10nEn.weatherPartlyCloudy}'),
      findsOneWidget,
    );
  });

  testWidgets('shows errors in a small tile', (tester) async {
    weather.result = const Result.error(ApiException(ApiFailure.unreachable));
    await pump(tester, {'lat': 1.0, 'lon': 2.0}, tile: small);

    expect(find.text(l10nEn.errorUnreachable), findsOneWidget);
  });

  testWidgets('shows now and the next days', (tester) async {
    await pump(tester, {'lat': 1.0, 'lon': 2.0, 'days': 3, 'label': 'Berlin'});

    expect(find.text('Berlin'), findsOneWidget);
    expect(find.text('14 °C'), findsOneWidget);
    expect(find.text(l10nEn.weatherPartlyCloudy), findsOneWidget);
    expect(find.text(l10nEn.weatherFeelsLike(13)), findsOneWidget);
    expect(find.text('Thu'), findsOneWidget);
    expect(find.text('8° / 16°'), findsOneWidget);
    expect(find.text(l10nEn.weatherPrecipitation(80)), findsOneWidget);
  });

  Weather wet({bool snow = false, bool ongoing = false}) => Weather(
    temperature: 14.2,
    apparentTemperature: 12.8,
    condition: WeatherCondition.partlyCloudy,
    days: sampleWeather().days,
    hours: [
      for (var i = 0; i < 4; i++)
        WeatherHour(
          time: DateTime(2026, 11, 19, 12 + i),
          temperature: 14.0 - i,
          condition: i < 2 ? WeatherCondition.overcast : WeatherCondition.rain,
          precipitationProbability: i < 2 ? 0 : 70,
        ),
    ],
    rainNotice: RainNotice(
      from: DateTime(2026, 11, 19, 14),
      snow: snow,
      ongoing: ongoing,
    ),
  );

  testWidgets('tells when the rain starts in a medium tile', (tester) async {
    weather.result = Result.ok(wet());
    await pump(
      tester,
      {'lat': 1.0, 'lon': 2.0},
      tile: (WidgetSize.medium, const Size(328, 190)),
    );
    expect(find.text(l10nEn.weatherRainFrom('14:00')), findsOneWidget);
    // A tile has no room for the hours.
    expect(find.text(l10nEn.weatherNow), findsNothing);
  });

  testWidgets('shows the hours in the detail', (tester) async {
    weather.result = Result.ok(wet());
    await pump(tester, {'lat': 1.0, 'lon': 2.0});
    expect(find.text(l10nEn.weatherRainFrom('14:00')), findsOneWidget);
    expect(find.text(l10nEn.weatherNow), findsOneWidget);
    expect(find.text('13:00'), findsOneWidget);
    expect(find.text('70 %'), findsWidgets);
  });

  testWidgets('says snow in words', (tester) async {
    weather.result = Result.ok(wet(snow: true));
    await pump(tester, {'lat': 1.0, 'lon': 2.0});
    expect(find.text(l10nEn.weatherSnowFrom('14:00')), findsOneWidget);
  });

  testWidgets('says when it rains already', (tester) async {
    weather.result = Result.ok(wet(ongoing: true));
    await pump(tester, {'lat': 1.0, 'lon': 2.0});
    expect(find.text(l10nEn.weatherRainNow), findsOneWidget);
  });

  testWidgets('shows neither notice nor hours for old servers', (tester) async {
    await pump(tester, {'lat': 1.0, 'lon': 2.0});
    expect(find.text(l10nEn.weatherNow), findsNothing);
    expect(find.textContaining('Rain from'), findsNothing);
  });

  test('searches places in the interface language', () async {
    final viewModel = create({'lat': 1.0, 'lon': 2.0});
    await viewModel.searchPlaces('Oldenburg', language: 'de');
    expect(weather.placeLanguages, ['de']);
    viewModel.dispose();
  });

  testWidgets('explains a missing place', (tester) async {
    await pump(tester, {});

    expect(find.text(l10nEn.weatherNoPlace), findsOneWidget);
  });

  testWidgets('shows errors inside the card', (tester) async {
    weather.result = const Result.error(ApiException(ApiFailure.unreachable));
    await pump(tester, {'lat': 1.0, 'lon': 2.0});

    expect(find.text(l10nEn.errorUnreachable), findsOneWidget);
  });

  testWidgets('tile, detail and home widget show one observation (#346)', (
    tester,
  ) async {
    final now = DateTime.now();
    // The server fetched at noon; it is night now.
    weather.result = Result.ok(
      Weather(
        temperature: 14.2,
        apparentTemperature: 12.8,
        condition: WeatherCondition.partlyCloudy,
        days: [
          ForecastDay(
            date: DateTime(now.year, now.month, now.day),
            min: 8,
            max: 16,
            condition: WeatherCondition.partlyCloudy,
            precipitationProbability: 10,
            sunrise: now.add(const Duration(hours: 8)),
            sunset: now.subtract(const Duration(hours: 2)),
          ),
        ],
      ),
    );
    final home = compactWeather((weather.result as Ok<Weather>).value, now);
    expect(home.title.text, '14 °C, feels like 13 °C');

    await pump(tester, {'lat': 1.0, 'lon': 2.0}, tile: small);
    expect(find.text('14 °C'), findsOneWidget);
    expect(find.byIcon(Icons.nights_stay_outlined), findsOneWidget);
    expect(find.byIcon(Icons.wb_cloudy_outlined), findsNothing);

    await pump(tester, {'lat': 1.0, 'lon': 2.0, 'days': 0});
    expect(find.text('14 °C'), findsOneWidget);
    expect(find.byIcon(Icons.nights_stay_outlined), findsOneWidget);
    expect(find.byIcon(Icons.wb_cloudy_outlined), findsNothing);
  });

  testWidgets('shows the sun by day (#346)', (tester) async {
    await pump(tester, {'lat': 1.0, 'lon': 2.0, 'days': 0});
    expect(find.byIcon(Icons.wb_cloudy_outlined), findsOneWidget);
  });

  test('night icons for the clear and partly cloudy sky (#346)', () {
    expect(
      iconOf(WeatherCondition.clearSky, day: false),
      Icons.nightlight_outlined,
    );
    expect(
      iconOf(WeatherCondition.partlyCloudy, day: false),
      Icons.nights_stay_outlined,
    );
    expect(
      iconOf(WeatherCondition.rain, day: false),
      iconOf(WeatherCondition.rain),
    );
  });

  test('every condition has words and an icon', () {
    for (final condition in WeatherCondition.values) {
      expect(labelOf(l10nEn, condition), isNotEmpty);
      expect(iconOf(condition), isA<IconData>());
    }
  });
}
