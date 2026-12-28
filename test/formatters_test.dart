import 'package:flutter_test/flutter_test.dart';
import 'package:labmusic/utils/formatters.dart';

void main() {
  group('Formatters', () {
    test('duration formats seconds to m:ss', () {
      expect(Formatters.duration(0), '0:00');
      expect(Formatters.duration(-5), '0:00');
      expect(Formatters.duration(65), '1:05');
      expect(Formatters.duration(243), '4:03');
    });

    test('fileSize formats bytes to KB and MB', () {
      expect(Formatters.fileSize(0), '0 KB');
      expect(Formatters.fileSize(512 * 1024), '512 KB');
      expect(Formatters.fileSize(5 * 1024 * 1024), '5.00 MB');
    });

    test('bitrate formats kbps cleanly', () {
      expect(Formatters.bitrate(0), '-');
      expect(Formatters.bitrate(320), '320 kbps');
    });

    test('sampleRate formats Hz to kHz', () {
      expect(Formatters.sampleRate(0), '-');
      expect(Formatters.sampleRate(44100), '44.1 kHz');
      expect(Formatters.sampleRate(48000), '48 kHz');
    });
  });
}
