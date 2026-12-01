import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:waylight_mobile/data/repositories/calendar/calendar_repository.dart';
import 'package:waylight_mobile/data/repositories/server/server_repository.dart';
import 'package:waylight_mobile/domain/models/agenda.dart';
import 'package:waylight_mobile/domain/models/information.dart';
import 'package:waylight_mobile/ui/core/link_opener.dart';
import 'package:waylight_mobile/ui/core/localization.dart';
import 'package:waylight_mobile/ui/core/themes/dimens.dart';
import 'package:waylight_mobile/ui/core/widgets/view_model_host.dart';
import 'package:waylight_mobile/ui/core/widgets/widget_frame.dart';
import 'package:waylight_mobile/ui/dashboard/view_models/home_agenda_view_model.dart';

/// Today's and tomorrow's appointments at the top of the home tab (#350).
///
/// Without a connected calendar it says so and offers one action: setting
/// one up in the web interface, which [webUrl] opens.
class HomeAgenda extends StatelessWidget {
  /// Creates the block; [now] is for tests.
  const HomeAgenda({this.webUrl, this.now, super.key});

  /// The web interface, where a calendar is connected.
  final Uri? webUrl;

  /// The current time; tests pass a fixed one.
  final DateTime Function()? now;

  @override
  Widget build(BuildContext context) {
    // Screens built without a calendar repository, such as tests of other
    // parts of the dashboard, show no block.
    final calendar = context.read<CalendarRepository?>();
    if (calendar == null) return const SizedBox.shrink();
    return ViewModelHost(
      create: (context) => HomeAgendaViewModel(
        serverRepository: context.read<ServerRepository>(),
        calendarRepository: calendar,
        now: now ?? DateTime.now,
      ),
      builder: (context, viewModel) {
        final l10n = context.l10n;
        final url = webUrl;
        return WidgetFrame<Agenda>(
          key: const ValueKey('dashboard.agenda'),
          title: l10n.homeAgendaTitle,
          load: viewModel.load,
          setUp: (error) => HomeAgendaViewModel.isNotConnected(error)
              ? (
                  message: l10n.homeAgendaNoCalendar,
                  onSetUp: url == null
                      ? () {}
                      : () => openLink(
                          context,
                          url,
                          l10n.linkOpenFailed,
                        ).ignore(),
                )
              : null,
          builder: (context, agenda) => _Days(agenda: agenda),
        );
      },
    );
  }
}

class _Days extends StatelessWidget {
  const _Days({required this.agenda});

  final Agenda agenda;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (agenda.isEmpty) return Text(l10n.homeAgendaEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (agenda.today.isNotEmpty)
          _Day(heading: l10n.todosToday, events: agenda.today),
        if (agenda.tomorrow.isNotEmpty)
          _Day(heading: l10n.todosTomorrow, events: agenda.tomorrow),
      ],
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({required this.heading, required this.events});

  final String heading;
  final List<CalendarEvent> events;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final time = DateFormat.Hm(Localizations.localeOf(context).toLanguageTag());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            heading,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        for (final e in events)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Dimens.gapTiny),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: Dimens.tapTarget + Dimens.gap,
                  child: Text(
                    e.allDay ? l10n.calendarAllDay : time.format(e.start),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(e.summary, style: theme.textTheme.bodyLarge),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
