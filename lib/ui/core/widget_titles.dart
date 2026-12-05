import 'package:waylight_mobile/domain/models/dashboard.dart';
import 'package:waylight_mobile/l10n/generated/app_localizations.dart';
import 'package:waylight_mobile/ui/core/widget_kind_names.dart';

/// The title of [widget] where it is named without being built (the
/// attention strip, #369): its own title, else the name of its kind.
String widgetTitle(AppLocalizations l10n, WidgetPlacement widget) =>
    widget.title.isNotEmpty ? widget.title : widgetKindName(l10n, widget.kind);
