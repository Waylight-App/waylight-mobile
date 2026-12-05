import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:waylight_mobile/ui/core/localization.dart';

export 'package:waylight_mobile/ui/core/widgets/rows.dart';

/// "Today", "Tomorrow" or "in N days".
String daysText(BuildContext context, int days) => switch (days) {
  0 => context.l10n.todosToday,
  1 => context.l10n.todosTomorrow,
  _ => context.l10n.wasteInDays(days),
};

/// A date as "Mon, 23 Nov" in the app's language.
String shortDate(BuildContext context, DateTime date) =>
    DateFormat.MMMEd(Localizations.localeOf(context).toLanguageTag())
        .format(date);

/// Bytes in binary units as "1.2 TiB", as the web interface shows them.
String formatBytes(int bytes) {
  const step = 1024;
  const units = ['B', 'KiB', 'MiB', 'GiB', 'TiB', 'PiB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= step && unit < units.length - 1) {
    value /= step;
    unit++;
  }
  return '${value.toStringAsFixed(value >= 10 || unit == 0 ? 0 : 1)} ${units[unit]}';
}
