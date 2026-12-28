import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../config/app_theme.dart';
import '../../providers/player_provider.dart';
import 'app_cover_image.dart';

class QueueSheet extends ConsumerWidget {
  const QueueSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (_) => const QueueSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final tracks = ref.watch(queueTracksProvider).asData?.value ?? const [];
    final activeIndex =
        ref.watch(currentQueueIndexProvider).asData?.value ?? -1;
    final handler = ref.read(audioHandlerProvider);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.78,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: cs.outline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Antrian Putar',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${tracks.length} lagu • Tekan & geser untuk ubah urutan',
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (tracks.isNotEmpty)
                    TextButton(
                      onPressed: () async {
                        await handler.clearQueue();
                        if (context.mounted) {
                          Navigator.of(context).pop();
                        }
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.error,
                      ),
                      child: const Text('Kosongkan'),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            if (tracks.isEmpty)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.queue_music_outlined,
                      size: 46,
                      color: cs.onSurfaceVariant,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Antrian Masih Kosong',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Putar lagu atau pilih "Tambahkan ke Antrian" dari menu titik tiga.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              )
            else
              Flexible(
                child: ReorderableListView.builder(
                  shrinkWrap: true,
                  buildDefaultDragHandles: false,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  itemCount: tracks.length,
                  onReorder: (oldIndex, newIndex) {
                    handler.moveQueueItem(oldIndex, newIndex);
                  },
                  itemBuilder: (context, index) {
                    final track = tracks[index];
                    final isCurrent = index == activeIndex;

                    return Material(
                      key: ValueKey('queue_${track.id}_$index'),
                      color: isCurrent
                          ? cs.primary.withValues(alpha: 0.12)
                          : Colors.transparent,
                      child: ListTile(
                        contentPadding: const EdgeInsets.only(left: 14, right: 6),
                        onTap: () => handler.skipToQueueItem(index),
                        leading: Stack(
                          alignment: Alignment.center,
                          children: [
                            AppCoverImage(
                              imageUrl: track.coverUrl,
                              size: 46,
                              borderRadius: 8,
                            ),
                            if (isCurrent)
                              Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.graphic_eq_rounded,
                                  color: Colors.white,
                                  size: 22,
                                ),
                              ),
                          ],
                        ),
                        title: Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight:
                                isCurrent ? FontWeight.w700 : FontWeight.w600,
                            color: isCurrent ? cs.primary : cs.onSurface,
                          ),
                        ),
                        subtitle: Text(
                          track.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Hapus dari Antrian',
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                Icons.close_rounded,
                                size: 20,
                                color: cs.onSurfaceVariant,
                              ),
                              onPressed: () =>
                                  handler.removeQueueItemAt(index),
                            ),
                            ReorderableDragStartListener(
                              index: index,
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Icon(
                                  Icons.drag_handle_rounded,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
