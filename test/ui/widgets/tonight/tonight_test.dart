import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:waylight_mobile/data/repositories/server/server_repository.dart';
import 'package:waylight_mobile/data/repositories/weather/weather_repository.dart';
import 'package:waylight_mobile/domain/models/dashboard.dart';
import 'package:waylight_mobile/ui/widgets/tonight/tonight_clock.dart';
import 'package:waylight_mobile/ui/widgets/tonight/tonight_widget.dart';

import '../../../testing/fakes/fake_server_repository.dart';
import '../../../testing/fakes/fake_weather_repository.dart';
import '../../../testing/pump_app.dart';

void main() {
  setUpAll(initializeDateFormatting);

  final servers = FakeServerRepository(current: testServer());

  Future<void> pump(WidgetTester tester, Map<String, Object?> config) async {
    await tester.pumpScreen(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ServerRepository>.value(value: servers),
          Provider<WeatherRepository>.value(value: FakeWeatherRepository()),
        ],
        child: TonightWidget(
          widget: WidgetPlacement(id: 't', kind: 'tonight', config: config),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('shows the time and the weather of its place (#370)', (
    tester,
  ) async {
    await pump(tester, {'lat': 1.0, 'lon': 2.0, 'label': 'Berlin'});

    expect(find.text(l10nEn.tonightTitleIn('Berlin')), findsOneWidget);
    expect(find.byKey(const ValueKey('tonight.time')), findsOneWidget);
    expect(find.text(l10nEn.tonightDegrees(14)), findsOneWidget);
    expect(find.textContaining(l10nEn.tonightFeels(13)), findsOneWidget);
    expect(find.text(l10nEn.dashboardWidgetNotYet), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('asks for a place without one', (tester) async {
    await pump(tester, const {});

    expect(find.text(l10nEn.tonightTitle), findsOneWidget);
    expect(find.text(l10nEn.weatherNoPlace), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the clock ticks when the minute changes', (tester) async {
    var ticks = 0;
    final clock = TonightClock(now: () => DateTime(2026, 12, 5, 15, 10, 42))
      ..addListener(() => ticks++);

    await tester.pump(const Duration(seconds: 17));
    expect(ticks, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(ticks, 1);
    clock.dispose();
  });

  testWidgets('the clock catches up when the app returns', (tester) async {
    var ticks = 0;
    final clock = TonightClock()..addListener(() => ticks++);

    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }

    expect(ticks, 1);
    clock.dispose();
  });
}
