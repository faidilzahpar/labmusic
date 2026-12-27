class Formatters {
  Formatters._();

  static String duration(int seconds) {
    if (seconds <= 0) return '0:00';
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  static String fileSize(int bytes) {
    if (bytes <= 0) return '0 KB';
    final mb = bytes / (1024 * 1024);
    if (mb >= 1) return '${mb.toStringAsFixed(2)} MB';
    final kb = bytes / 1024;
    return '${kb.toStringAsFixed(0)} KB';
  }

  static String bitrate(int kbps) {
    if (kbps <= 0) return '-';
    return '$kbps kbps';
  }

  static String sampleRate(int hz) {
    if (hz <= 0) return '-';
    final khz = hz / 1000;
    return '${khz.toStringAsFixed(khz.truncateToDouble() == khz ? 0 : 1)} kHz';
  }
}