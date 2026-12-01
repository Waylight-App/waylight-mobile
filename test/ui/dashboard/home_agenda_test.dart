import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:waylight_mobile/data/repositories/calendar/calendar_repository.dart';
import 'package:waylight_mobile/data/repositories/server/server_repository.dart';
import 'package:waylight_mobile/domain/models/agenda.dart';
import 'package:waylight_mobile/domain/models/api_exception.dart';
import 'package:waylight_mobile/domain/models/dashboard.dart';
import 'package:waylight_mobile/domain/models/information.dart';
import 'package:waylight_mobile/ui/core/link_opener.dart';
import 'package:waylight_mobile/ui/core/widget_registry.dart';
import 'package:waylight_mobile/ui/dashboard/view_models/dashboard_view_model.dart';
import 'package:waylight_mobile/ui/dashboard/widgets/dashboard_screen.dart';
import 'package:waylight_mobile/ui/dashboard/widgets/home_agenda.dart';
import 'package:waylight_mobile/utils/result.dart';

import '../../testing/fakes/fake_action_repositories.dart';
import '../../testing/fakes/fake_dashboard_repository.dart';
import '../../testing/fakes/fake_link_opener.dart';
import '../../testing/fakes/fake_server_repository.dart';
import '../../testing/pump_app.dart';

void main() {
  // Sunday 29 November 2026, 12:00.
  final now = DateTime(2026, 11, 29, 12);

  CalendarEvent event(
    String summary,
    DateTime start, {
    Duration length = const Duration(hours: 1),
    bool allDay = false,
  }) => CalendarEvent(
    summary: summary,
    start: start,
    end: start.add(allDay ? const Duration(days: 1) : length),
    allDay: allDay,
  );

  group('Agenda', () {
    test('keeps today and tomorrow apart and drops what is over', () {
      final agenda = Agenda.of([
        event('Over', DateTime(2026, 11, 29, 9)),
        event('Dentist', DateTime(2026, 11, 29, 15)),
        event('Lunch', DateTime(2026, 11, 29, 12, 30)),
        event('Holiday', DateTime(2026, 11, 29), allDay: true),
        event('Standup', DateTime(2026, 11, 30, 9)),
        event('Later', DateTime(2026, 12)),
      ], now);

      expect(agenda.today.map((e) => e.summary), [
        'Holiday',
        'Lunch',
        'Dentist',
      ]);
      expect(agenda.tomorrow.map((e) => e.summary), ['Standup']);
      expect(agenda.isEmpty, isFalse);
    });

    test('an event over midnight is on both days', () {
      final agenda = Agenda.of([
        event(
          'Night shift',
          DateTime(2026, 11, 29, 22),
          length: const Duration(hours: 8),
        ),
      ], now);

      expect(agenda.today, hasLength(1));
      expect(agenda.tomorrow, hasLength(1));
    });
  });

  group('block', () {
    late FakeCalendarRepository calendar;
    late FakeLinkOpener opener;
    final servers = FakeServerRepository(current: testServer());

    Future<void> pump(WidgetTester tester, {Uri? webUrl}) async {
      opener = FakeLinkOpener();
      await tester.pumpScreen(
        LinkOpenerScope(
          opener: opener,
          child: MultiProvider(
            providers: [
              ChangeNotifierProvider<ServerRepository>.value(value: servers),
              Provider<CalendarRepository>.value(value: calendar),
            ],
            child: SingleChildScrollView(
              child: HomeAgenda(webUrl: webUrl, now: () => now),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    setUp(() => calendar = FakeCalendarRepository());

    testWidgets('lists today and tomorrow with their times', (tester) async {
      calendar.events = [
        event('Dentist', DateTime(2026, 11, 29, 15)),
        event('Standup', DateTime(2026, 11, 30, 9, 30)),
        event('Holiday', DateTime(2026, 11, 30), allDay: true),
      ];
      await pump(tester);

      expect(find.text('Appointments'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Tomorrow'), findsOneWidget);
      expect(find.text('15:00'), findsOneWidget);
      expect(find.text('09:30'), findsOneWidget);
      expect(find.text('all day'), findsOneWidget);
      expect(find.text('Dentist'), findsOneWidget);
    });

    testWidgets('says so when nothing is planned', (tester) async {
      await pump(tester);

      expect(find.text('No appointments today or tomorrow.'), findsOneWidget);
    });

    testWidgets('without a calendar one button opens the web interface', (
      tester,
    ) async {
      calendar.agendaFails = const ApiException(ApiFailure.notFound);
      final web = Uri.parse('https://waylight.example/');
      await pump(tester, webUrl: web);

      expect(find.textContaining('No calendar is connected'), findsOneWidget);
      expect(find.byType(FilledButton), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('setUp')));
      await tester.pump();
      expect(opener.opened, [web]);
    });

    testWidgets('other failures are not mistaken for a missing calendar', (
      tester,
    ) async {
      calendar.agendaFails = const ApiException(ApiFailure.unreachable);
      await pump(tester);

      expect(find.textContaining('No calendar is connected'), findsNothing);
    });
  });

  group('dashboard', () {
    const clock = WidgetPlacement(id: 'c', kind: 'clock', title: 'Clock');
    const tabs = [
      DashboardTab(id: 'other', name: 'Other', widgets: [clock]),
      DashboardTab(id: 'home', name: 'Home', widgets: [clock]),
    ];

    DashboardViewModel create() {
      final vm = DashboardViewModel(
        serverRepository: FakeServerRepository(current: testServer()),
        dashboardRepository: FakeDashboardRepository()
          ..result = const Result.ok(
            Dashboard(tabs: tabs, defaultTabId: 'home'),
          ),
      );
      addTearDown(vm.dispose);
      return vm;
    }

    test('the default tab is the home tab', () async {
      final vm = create();
      await pumpEventQueue();

      expect(vm.isHome(tabs[1]), isTrue);
      expect(vm.isHome(tabs[0]), isFalse);
    });

    testWidgets('the home tab shows the appointments above its widgets', (
      tester,
    ) async {
      final vm = create();
      await tester.pumpScreen(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ServerRepository>.value(
              value: FakeServerRepository(current: testServer()),
            ),
            Provider<CalendarRepository>.value(value: FakeCalendarRepository()),
          ],
          child: DashboardScreen(
            viewModel: vm,
            registry: const WidgetRegistry({}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final agenda = find.byKey(const ValueKey('dashboard.agenda'));
      expect(agenda, findsOneWidget);
      expect(
        tester.getTopLeft(agenda).dy,
        lessThan(tester.getTopLeft(find.text('Clock').first).dy),
      );
    });
  });
}
