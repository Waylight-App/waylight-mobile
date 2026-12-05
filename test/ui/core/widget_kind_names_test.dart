import 'package:flutter_test/flutter_test.dart';

import 'package:waylight_mobile/ui/core/widget_kind_names.dart';

import '../../testing/pump_app.dart';

void main() {
  test('known kinds use the names of the web interface', () {
    expect(widgetKindName(l10nEn, 'adguard'), contains('Pi-hole'));
    expect(widgetKindName(l10nEn, 'clock'), 'Clock');
  });

  test('unknown kinds fall back to a name from the identifier', () {
    expect(widgetKindName(l10nEn, 'new-thing'), 'New thing');
  });
}
