import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waylight_mobile/domain/models/dashboard.dart';
import 'package:waylight_mobile/l10n/generated/app_localizations.dart';
import 'package:waylight_mobile/ui/core/widget_titles.dart';

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final de = lookupAppLocalizations(const Locale('de'));

  test('names a widget like its header (#369)', () {
    const todos = WidgetPlacement(id: '1', kind: 'todos');
    expect(widgetTitle(en, todos), 'To-dos');
    expect(
      widgetTitle(en, const WidgetPlacement(id: '2', kind: 'diskhealth')),
      'Disk health',
    );
    expect(
      widgetTitle(de, const WidgetPlacement(id: '3', kind: 'wireguard')),
      'WireGuard',
    );
  });

  test('keeps a title of its own and falls back to the kind', () {
    expect(
      widgetTitle(
        en,
        const WidgetPlacement(id: '1', kind: 'todos', title: 'Errands'),
      ),
      'Errands',
    );
    expect(
      widgetTitle(en, const WidgetPlacement(id: '2', kind: 'new-thing')),
      'New thing',
    );
  });

  test('counts in the singular (#371)', () {
    expect(en.habitsStreak(1, 3), '1 day in a row · best 3');
    expect(de.habitsStreak(1, 3), '1 Tag in Folge · Rekord 3');
    expect(en.focusToday(25, 1), 'Today: 25 min in 1 session');
  });
}
