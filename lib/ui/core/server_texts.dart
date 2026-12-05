import 'package:waylight_mobile/l10n/server_messages_de.g.dart';

/// [text] from the server in the app's language [languageCode] (#379).
///
/// The server words its messages in English; German has a catalogue taken
/// from the web interface. Messages with values (`At most {max} …`) match by
/// their template. Unknown texts and other languages keep the server's text.
String serverText(String text, String languageCode) {
  if (languageCode != 'de' || text.isEmpty) return text;
  if (serverMessagesDe[text] case final german?) return german;
  for (final template in _templates) {
    final match = template.pattern.firstMatch(text);
    if (match == null) continue;
    var german = template.german;
    for (final (i, name) in template.names.indexed) {
      german = german.replaceAll('{$name}', match.group(i + 1)!);
    }
    return german;
  }
  return text;
}

final _placeholder = RegExp(r'\{(\w+)\}');

/// The catalogue entries with values, as patterns over the English text.
final List<({RegExp pattern, List<String> names, String german})> _templates = [
  for (final MapEntry(key: english, value: german) in serverMessagesDe.entries)
    if (_placeholder.hasMatch(english))
      (
        pattern: RegExp(
          '^${english.split(_placeholder).map(RegExp.escape).join('(.+?)')}\$',
        ),
        names: [for (final m in _placeholder.allMatches(english)) m.group(1)!],
        german: german,
      ),
];
