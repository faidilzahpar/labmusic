import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import '../../providers/player_provider.dart';
import '../screen/now_playing_view.dart';
import 'app_cover_image.dart';

class PersistentMiniPlayer extends ConsumerWidget {
  const PersistentMiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final track = ref.watch(currentTrackProvider).asData?.value;
    if (track == null) return const SizedBox.shrink();

    final cs = Theme.of(context).colorScheme;
    final playing = ref.watch(playingProvider).asData?.value ?? false;
    final processing = ref.watch(processingStateProvider).asData?.value ??
        ProcessingState.idle;
    final isBuffering = processing == ProcessingState.loading ||
        processing == ProcessingState.buffering;

    return Material(
      color: cs.surfaceContainerHighest,
      child: InkWell(
        onTap: () => NowPlayingView.open(context),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Progress bar diisolasi agar tick posisi tidak me-rebuild seluruh mini player
            _MiniPlayerProgressBar(
              durationSec: track.durationSec,
              isBuffering: isBuffering,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  AppCoverImage(
                    imageUrl: track.coverUrl,
                    size: 44,
                    borderRadius: 8,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          track.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: playing ? 'Jeda' : 'Putar',
                    onPressed: isBuffering
                        ? null
                        : () {
                            final handler = ref.read(audioHandlerProvider);
                            if (playing) {
                              handler.pause();
                            } else {
                              handler.play();
                            }
                          },
                    icon: isBuffering
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: cs.primary,
                            ),
                          )
                        : Icon(
                            playing
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: 28,
                          ),
                  ),
                  IconButton(
                    tooltip: 'Berikutnya',
                    onPressed: () =>
                        ref.read(audioHandlerProvider).skipToNext(),
                    icon: const Icon(Icons.skip_next_rounded, size: 26),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: cs.outline.withValues(alpha: 0.6)),
          ],
        ),
      ),
    );
  }
}

class _MiniPlayerProgressBar extends ConsumerWidget {
  final int durationSec;
  final bool isBuffering;

  const _MiniPlayerProgressBar({
    required this.durationSec,
    required this.isBuffering,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final position = ref.watch(positionProvider).asData?.value ?? Duration.zero;
    final duration = ref.watch(durationProvider).asData?.value ??
        Duration(seconds: durationSec);

    final progress = duration.inMilliseconds > 0
        ? (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    return RepaintBoundary(
      child: LinearProgressIndicator(
        value: isBuffering && progress == 0 ? null : progress,
        minHeight: 2.5,
        backgroundColor: cs.outline.withValues(alpha: 0.5),
        valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
      ),
    );
  }
}
