import 'package:waylight_mobile/domain/models/dashboard.dart';
import 'package:waylight_mobile/l10n/generated/app_localizations.dart';

/// The names of widget kinds as their headers show them, for places that
/// name a widget without building it (the attention strip, #369).
final Map<String, String Function(AppLocalizations)> _kindTitles = {
  'absences': (l) => l.absencesTitle,
  'adguard': (l) => l.dnsFilterTitle,
  'announcements': (l) => l.announcementsTitle,
  'backup-health': (l) => l.backupHealthTitle,
  'backup-status': (l) => l.backupsTitle,
  'birthdays': (l) => l.birthdaysTitle,
  'board': (l) => l.boardTitle,
  'briefing': (l) => l.briefingTitle,
  'calendar': (l) => l.calendarTitle,
  'chores': (l) => l.choresTitle,
  'contracts': (l) => l.contractsTitle,
  'countdown': (l) => l.countdownTitle,
  'diskhealth': (l) => l.diskHealthTitle,
  'docker': (l) => l.dockerTitle,
  'documents': (l) => l.documentsTitle,
  'drop': (l) => l.dropTitle,
  'electricity': (l) => l.electricityTitle,
  'focus': (l) => l.focusTitle,
  'fritzbox': (_) => 'FRITZ!Box',
  'fritzbox-calls': (l) => l.callsTitle,
  'fuel': (l) => l.fuelTitle,
  'gamedeals': (l) => l.gameDealsTitle,
  'gifts': (l) => l.giftsTitle,
  'grafana-alerts': (l) => l.grafanaAlertsTitle,
  'grafana-panel': (l) => l.grafanaPanelTitle,
  'habits': (l) => l.habitsTitle,
  'holidays': (l) => l.holidaysTitle,
  'mail': (l) => l.mailTitle,
  'markets': (l) => l.marketsTitle,
  'meals': (l) => l.mealsTitle,
  'media': (l) => l.mediaTitle,
  'meters': (l) => l.metersTitle,
  'notes': (l) => l.notesTitle,
  'parcels': (l) => l.parcelsTitle,
  'phonelist': (l) => l.phoneListTitle,
  'photo-frame': (l) => l.photoFrameTitle,
  'presence': (l) => l.presenceTitle,
  'proxmox': (_) => 'Proxmox VE',
  'quicklinks': (l) => l.quickLinksTitle,
  'radar': (l) => l.radarTitle,
  'readlater': (l) => l.readLaterTitle,
  'releases': (l) => l.releasesTitle,
  'rss': (l) => l.rssTitle,
  'services': (l) => l.servicesTitle,
  'shopping': (l) => l.shoppingTitle,
  'smarthome': (l) => l.smartHomeTitle,
  'space': (l) => l.spaceTitle,
  'speedtest': (l) => l.speedtestTitle,
  'sports': (l) => l.sportsTitle,
  'status-overview': (l) => l.statusOverviewTitle,
  'study': (l) => l.studyTitle,
  'system': (l) => l.systemTitle,
  'timeline': (l) => l.timelineTitle,
  'todos': (l) => l.todosTitle,
  'transit': (l) => l.transitTitle,
  'waste': (l) => l.wasteTitle,
  'wireguard': (_) => 'WireGuard',
};

/// The title of [widget]: its own title, else the name of its kind in the
/// interface language, else the kind as words.
String widgetTitle(AppLocalizations l10n, WidgetPlacement widget) {
  if (widget.title.isNotEmpty) return widget.title;
  return _kindTitles[widget.kind]?.call(l10n) ?? widget.displayTitle;
}
