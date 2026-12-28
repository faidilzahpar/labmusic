import 'package:flutter_test/flutter_test.dart';
import 'package:labmusic/utils/lrc_parser.dart';

void main() {
  group('LrcParser.parse', () {
    test('returns empty list for null or blank input', () {
      expect(LrcParser.parse(null), isEmpty);
      expect(LrcParser.parse('   '), isEmpty);
    });

    test('parses [mm:ss.xx] and [mm:ss.xxx] timestamps sorted ascending', () {
      const lrc = '''
[00:12.50] Baris kedua
[00:05.125] Baris pertama
[01:02.00] Baris ketiga
''';
      final lines = LrcParser.parse(lrc);
      expect(lines.length, 3);
      expect(lines[0].timestamp, const Duration(seconds: 5, milliseconds: 125));
      expect(lines[0].text, 'Baris pertama');
      expect(lines[1].timestamp, const Duration(seconds: 12, milliseconds: 500));
      expect(lines[1].text, 'Baris kedua');
      expect(lines[2].timestamp, const Duration(minutes: 1, seconds: 2));
      expect(lines[2].text, 'Baris ketiga');
    });

    test('expands multiple timestamps on one line', () {
      const lrc = '[00:10.00][00:40.50]Chorus ulang';
      final lines = LrcParser.parse(lrc);
      expect(lines.length, 2);
      expect(lines[0].timestamp, const Duration(seconds: 10));
      expect(lines[1].timestamp, const Duration(seconds: 40, milliseconds: 500));
      expect(lines[0].text, 'Chorus ulang');
      expect(lines[1].text, 'Chorus ulang');
    });

    test('ignores non-timestamp metadata lines', () {
      const lrc = '''
[ar:Tiara Andini]
[ti:Janji Setia]
[00:08.00] Pembuka
''';
      final lines = LrcParser.parse(lrc);
      expect(lines.length, 1);
      expect(lines.first.text, 'Pembuka');
    });
  });

  group('LrcParser.findActiveIndex', () {
    final sample = LrcParser.parse('''
[00:05.00] Line 0
[00:12.00] Line 1
[00:20.00] Line 2
''');

    test('returns -1 before first lyric or when empty', () {
      expect(LrcParser.findActiveIndex(const [], const Duration(seconds: 5)), -1);
      expect(LrcParser.findActiveIndex(sample, const Duration(seconds: 4)), -1);
    });

    test('returns correct active line across timestamps', () {
      expect(LrcParser.findActiveIndex(sample, const Duration(seconds: 5)), 0);
      expect(LrcParser.findActiveIndex(sample, const Duration(seconds: 11, milliseconds: 999)), 0);
      expect(LrcParser.findActiveIndex(sample, const Duration(seconds: 12)), 1);
      expect(LrcParser.findActiveIndex(sample, const Duration(seconds: 45)), 2);
    });
  });
}
