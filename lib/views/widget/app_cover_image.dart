import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

class AppCoverImage extends StatelessWidget {
  final String? imageUrl;
  final double size;
  final double borderRadius;
  final Color? fallbackColor;
  final IconData fallbackIcon;

  const AppCoverImage({
    super.key,
    required this.imageUrl,
    this.size = 56,
    this.borderRadius = 10,
    this.fallbackColor,
    this.fallbackIcon = Icons.music_note_rounded,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = fallbackColor ?? cs.surfaceContainerHighest;

    Widget fallback() => Container(
          width: size,
          height: size,
          color: bg,
          alignment: Alignment.center,
          child: Icon(
            fallbackIcon,
            size: size * 0.45,
            color: fallbackColor != null ? Colors.white : cs.onSurfaceVariant,
          ),
        );

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: (imageUrl == null || imageUrl!.trim().isEmpty)
          ? fallback()
          : CachedNetworkImage(
              imageUrl: imageUrl!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              placeholder: (_, __) => fallback(),
              errorWidget: (_, __, ___) => fallback(),
            ),
    );
  }
}