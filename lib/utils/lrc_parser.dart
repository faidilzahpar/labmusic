import '../models/lrc_line.dart';

class LrcParser {
  LrcParser._();

  static final RegExp _tagRegex = RegExp(r'\[(\d{2}):(\d{2})(?:\.(\d{2,3}))?\]');

  /// Mengubah string lirik LRC menjadi daftar [LrcLine] terurut berdasarkan waktu.
  static List<LrcLine> parse(String? rawLrc) {
    if (rawLrc == null || rawLrc.trim().isEmpty) return const [];

    final lines = <LrcLine>[];
    final rawLines = rawLrc.split(RegExp(r'\r?\n'));

    for (final rawLine in rawLines) {
      final matches = _tagRegex.allMatches(rawLine).toList();
      if (matches.isEmpty) continue;

      final text = rawLine.replaceAll(_tagRegex, '').trim();
      for (final match in matches) {
        final minutes = int.tryParse(match.group(1) ?? '') ?? 0;
        final seconds = int.tryParse(match.group(2) ?? '') ?? 0;
        final fractionStr = match.group(3);
        int milliseconds = 0;
        if (fractionStr != null) {
          final parsed = int.tryParse(fractionStr) ?? 0;
          milliseconds = fractionStr.length == 2 ? parsed * 10 : parsed;
        }

        lines.add(
          LrcLine(
            timestamp: Duration(
              minutes: minutes,
              seconds: seconds,
              milliseconds: milliseconds,
            ),
            text: text,
          ),
        );
      }
    }

    lines.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return lines;
  }

  /// Mengembalikan indeks baris lirik aktif untuk [position] saat ini.
  /// Mengembalikan `-1` jika daftar kosong atau posisi sebelum baris pertama.
  static int findActiveIndex(List<LrcLine> lines, Duration position) {
    if (lines.isEmpty) return -1;
    if (position < lines.first.timestamp) return -1;

    int low = 0;
    int high = lines.length - 1;
    int result = 0;

    while (low <= high) {
      final mid = (low + high) >> 1;
      if (lines[mid].timestamp <= position) {
        result = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return result;
  }
}
