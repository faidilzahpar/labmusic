import 'package:flutter/material.dart';
import '../../models/track_model.dart';
import '../../utils/formatters.dart';
import 'app_cover_image.dart';

class TechnicalMetadataSheet extends StatelessWidget {
  final TrackModel track;

  const TechnicalMetadataSheet({super.key, required this.track});

  static void show(BuildContext context, TrackModel track) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (_) => TechnicalMetadataSheet(track: track),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: cs.outline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                AppCoverImage(imageUrl: track.coverUrl, size: 60),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        track.artist,
                        style: TextStyle(color: cs.onSurfaceVariant, fontSize: 16),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            _infoRow(context, 'Album', track.album),
            _infoRow(context, 'Genre', track.genre),
            _infoRow(context, 'Tahun Rilis', '${track.releaseYear}'),
            _infoRow(context, 'Diunggah Oleh', track.uploader.name),
            _infoRow(context, 'Format / Codec', track.codec.toUpperCase()),
            _infoRow(context, 'Bitrate', Formatters.bitrate(track.bitrate)),
            _infoRow(context, 'Sample Rate', Formatters.sampleRate(track.sampleRate)),
            _infoRow(context, 'Durasi', Formatters.duration(track.durationSec)),
            _infoRow(context, 'Ukuran File', Formatters.fileSize(track.fileSize)),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(BuildContext context, String label, String value) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
          const SizedBox(width: 16),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}