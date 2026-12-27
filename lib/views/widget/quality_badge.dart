import 'package:flutter/material.dart';
import '../../config/app_theme.dart';

class QualityBadge extends StatelessWidget {
  final String codec;
  final int bitrate;

  const QualityBadge({
    super.key,
    required this.codec,
    this.bitrate = 0,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final upper = codec.toUpperCase();
    final isLossless = upper == 'FLAC' || upper == 'WAV';
    final label = bitrate > 0 ? '$upper • $bitrate kbps' : upper;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: isLossless
            ? AppColors.accentPrimary.withValues(alpha: 0.16)
            : cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isLossless
              ? AppColors.accentPrimary.withValues(alpha: 0.45)
              : cs.outline,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: isLossless ? AppColors.accentPrimary : cs.onSurfaceVariant,
        ),
      ),
    );
  }
}