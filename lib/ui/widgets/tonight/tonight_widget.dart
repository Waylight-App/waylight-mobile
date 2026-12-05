import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:waylight_mobile/data/repositories/dashboard/dashboard_repository.dart';
import 'package:waylight_mobile/data/repositories/places/places_repository.dart';
import 'package:waylight_mobile/domain/models/dashboard.dart';
import 'package:waylight_mobile/domain/models/tonight.dart';
import 'package:waylight_mobile/domain/models/weather.dart';
import 'package:waylight_mobile/ui/core/localization.dart';
import 'package:waylight_mobile/ui/core/themes/dimens.dart';
import 'package:waylight_mobile/ui/core/widgets/view_model_host.dart';
import 'package:waylight_mobile/ui/core/widgets/widget_frame.dart';
import 'package:waylight_mobile/ui/core/widgets/widget_preview.dart';
import 'package:waylight_mobile/ui/widgets/tonight/tonight_clock.dart';
import 'package:waylight_mobile/ui/widgets/weather/weather_example.dart';
import 'package:waylight_mobile/ui/widgets/weather/weather_view_model.dart';
import 'package:waylight_mobile/ui/widgets/weather/weather_widget.dart';

/// The native Tonight card (#370): the time, the weather now and the
/// outlook for this evening and tomorrow morning. It reads the same
/// configuration (place) as the weather widget; appointments are on the
/// home tab's agenda (#350).
class TonightWidget extends StatelessWidget {
  /// Creates the card for [widget].
  const TonightWidget({required this.widget, super.key});

  /// The placement with the card's configuration.
  final WidgetPlacement widget;

  /// The builder for the widget registry.
  static Widget forPlacement(BuildContext context, WidgetPlacement widget) =>
      TonightWidget(widget: widget, key: ValueKey(widget.id));

  /// The gallery preview from example data.
  static Widget preview(BuildContext context, String title, WidgetSize size) {
    final now = DateTime.now();
    final weather = exampleWeather(now);
    return WidgetPreview(
      title: title,
      size: size,
      compact: (context) => _TonightCompact(weather: weather, now: now),
      full: (context) => _TonightContent(weather: weather, now: now),
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = WeatherConfig.fromJson(widget.config);
    final l10n = context.l10n;
    final title = widget.title.isNotEmpty
        ? widget.title
        : config.label.isNotEmpty
        ? l10n.tonightTitleIn(config.label)
        : l10n.tonightTitle;
    return ViewModelHost(
      create: (context) => TonightClock(),
      builder: (context, clock) => ViewModelHost(
        create: (context) => WeatherViewModel(
          config: config,
          serverRepository: context.read(),
          weatherRepository: context.read(),
          dashboardRepository: context.read<DashboardRepository?>(),
          placesRepository: context.read<PlacesRepository?>(),
          widgetId: widget.id,
          widgetConfig: widget.config,
        ),
        builder: (context, viewModel) => ListenableBuilder(
          listenable: Listenable.merge([viewModel, clock]),
          builder: (context, _) => WidgetFrame(
            title: title,
            load: viewModel.load,
            interval: const Duration(minutes: 15),
            errorText: (error) =>
                error is NoPlaceException ? l10n.weatherNoPlace : null,
            compact: (context, weather, size) =>
                _TonightCompact(weather: weather, now: clock.now),
            builder: (context, weather) =>
                _TonightContent(weather: weather, now: clock.now),
          ),
        ),
      ),
    );
  }
}

/// A time of day in the phone's clock format.
String _time(BuildContext context, DateTime at) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(at),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );

/// The time and the temperature in a small tile or a strip.
class _TonightCompact extends StatelessWidget {
  const _TonightCompact({required this.weather, required this.now});

  final Weather weather;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Text(
      '${_time(context, now)} · '
      '${l10n.weatherDegrees(weather.temperature.round())} · '
      '${labelOf(l10n, weather.condition)}',
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _TonightContent extends StatelessWidget {
  const _TonightContent({required this.weather, required this.now});

  final Weather weather;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final outlook = TonightOutlook.of(weather, now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text(
                _time(context, now),
                key: const ValueKey('tonight.time'),
                style: theme.textTheme.displaySmall,
              ),
            ),
            Text(
              l10n.tonightDegrees(weather.temperature.round()),
              style: theme.textTheme.displaySmall,
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                DateFormat.MMMMEEEEd(locale).format(now),
                style: muted,
              ),
            ),
            Flexible(
              child: Text(
                '${labelOf(l10n, weather.condition)} · '
                '${l10n.tonightFeels(weather.apparentTemperature.round())}',
                style: muted,
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
        if (!outlook.isEmpty) ...[
          const SizedBox(height: Dimens.gapCard),
          if (outlook.evening case final evening?)
            _Line(
              icon: Icons.nights_stay_outlined,
              text: switch (evening.rainFrom) {
                final at? => l10n.tonightEveningRain(
                  evening.from.round(),
                  evening.to.round(),
                  _time(context, at),
                ),
                null => l10n.tonightEveningDry(
                  evening.from.round(),
                  evening.to.round(),
                ),
              },
            ),
          if (outlook.morning case final morning?)
            _Line(
              icon: Icons.wb_twilight_outlined,
              text: outlook.frost
                  ? l10n.tonightMorningFrost(morning.round())
                  : l10n.tonightMorning(morning.round()),
            ),
          if (outlook.sunset case final sunset?)
            _Line(
              icon: Icons.wb_sunny_outlined,
              text: l10n.tonightSunset(_time(context, sunset)),
            ),
        ],
      ],
    );
  }
}

/// One outlook line: a line icon and its text.
class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Dimens.gapTiny),
    child: Row(
      children: [
        ExcludeSemantics(
          child: Icon(
            icon,
            size: Dimens.iconSmall,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: Dimens.gapSmall),
        Expanded(child: Text(text)),
      ],
    ),
  );
}
