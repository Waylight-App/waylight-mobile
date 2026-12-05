import 'package:flutter_test/flutter_test.dart';
import 'package:waylight_mobile/ui/widgets/common/widget_rows.dart';

void main() {
  test('formats bytes in binary units like the web interface (#374)', () {
    expect(formatBytes(512), '512 B');
    expect(formatBytes(512 * 1024 * 1024), '512 MiB');
    expect(formatBytes(8 * 1024 * 1024 * 1024), '8.0 GiB');
    expect(formatBytes(138 * 1024 * 1024 * 1024), '138 GiB');
    expect(formatBytes((5.1 * 1024 * 1024 * 1024 * 1024).round()), '5.1 TiB');
  });
}
