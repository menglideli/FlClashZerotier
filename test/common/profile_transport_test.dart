import 'package:fl_clash/common/request.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('profile downloads reject unsafe URLs before opening a socket', () async {
    final client = Request();
    for (final url in [
      'http://example.invalid/config',
      'file:///profile.yaml',
      'https:///profile.yaml',
      'https://user:secret@example.invalid/config',
    ]) {
      await expectLater(client.getFileResponseForUrl(url), throwsFormatException);
      await expectLater(client.getTextResponseForUrl(url), throwsFormatException);
    }
  });
}
