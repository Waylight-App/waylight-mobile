import 'package:flutter_test/flutter_test.dart';

import 'package:waylight_mobile/ui/core/server_texts.dart';

void main() {
  test('German shows the catalogue text of a known message', () {
    expect(
      serverText('Speedtest Tracker is not configured yet.', 'de'),
      'Speedtest Tracker ist noch nicht eingerichtet.',
    );
  });

  test('messages with values match by their template', () {
    expect(
      serverText('At most 3 calendar subscriptions are supported.', 'de'),
      contains('3'),
    );
    expect(
      serverText('At most 3 calendar subscriptions are supported.', 'de'),
      isNot(startsWith('At most')),
    );
  });

  test('English and unknown texts keep the server text', () {
    const known = 'Speedtest Tracker is not configured yet.';
    expect(serverText(known, 'en'), known);
    expect(serverText('Something new.', 'de'), 'Something new.');
  });
}
