import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../config/app_theme.dart';
import '../../models/playlist_model.dart';
import '../../models/track_model.dart';
import '../../providers/player_provider.dart';
import '../../providers/playlist_provider.dart';
import '../../services/api_exception.dart';
import '../widget/app_cover_image.dart';
import '../widget/app_empty_view.dart';
import '../widget/app_error_view.dart';
import '../widget/app_shimmer_list.dart';
import '../widget/technical_metadata_sheet.dart';
import '../widget/track_tile.dart';
import 'playlist_form_view.dart';

class PlaylistDetailView extends ConsumerWidget {
  final String playlistId;
  final String initialTitle;

  const PlaylistDetailView({
    super.key,
    required this.playlistId,
    required this.initialTitle,
  });

  Future<void> _removeTrack(
    BuildContext context,
    WidgetRef ref,
    TrackModel track,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(playlistServiceProvider).removeTrackFromPlaylist(
            playlistId: playlistId,
            trackId: track.id,
          );
      ref.invalidate(playlistDetailProvider(playlistId));
      ref.invalidate(playlistsProvider);
      messenger.showSnackBar(
        SnackBar(
          content: Text('"${track.title}" dikeluarkan dari playlist'),
          backgroundColor: AppColors.success,
        ),
      );
    } on ApiException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Gagal mengeluarkan lagu dari playlist.'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  void _showTrackMenu(
    BuildContext context,
    WidgetRef ref,
    TrackModel track,
  ) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.info_outline_rounded),
              title: const Text('Detail Lagu'),
              onTap: () {
                Navigator.of(ctx).pop();
                TechnicalMetadataSheet.show(context, track);
              },
            ),
            ListTile(
              leading: const Icon(Icons.playlist_play_rounded),
              title: const Text('Putar Berikutnya'),
              onTap: () async {
                Navigator.of(ctx).pop();
                final messenger = ScaffoldMessenger.of(context);
                try {
                  await ref.read(audioHandlerProvider).playNext(track);
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text('"${track.title}" akan diputar berikutnya'),
                      backgroundColor: AppColors.success,
                    ),
                  );
                } catch (_) {
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('Gagal menambahkan ke antrian.'),
                      backgroundColor: AppColors.error,
                    ),
                  );
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.add_to_queue_rounded),
              title: const Text('Tambahkan ke Antrian'),
              onTap: () async {
                Navigator.of(ctx).pop();
                final messenger = ScaffoldMessenger.of(context);
                try {
                  await ref.read(audioHandlerProvider).addToQueue(track);
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text('"${track.title}" ditambahkan ke antrian'),
                      backgroundColor: AppColors.success,
                    ),
                  );
                } catch (_) {
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('Gagal menambahkan ke antrian.'),
                      backgroundColor: AppColors.error,
                    ),
                  );
                }
              },
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(
                Icons.remove_circle_outline_rounded,
                color: AppColors.error,
              ),
              title: const Text(
                'Keluarkan dari Playlist',
                style: TextStyle(color: AppColors.error),
              ),
              onTap: () {
                Navigator.of(ctx).pop();
                _removeTrack(context, ref, track);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(playlistDetailProvider(playlistId));

    return Scaffold(
      appBar: AppBar(
        title: Text(detailAsync.asData?.value.name ?? initialTitle),
        actions: [
          if (detailAsync.asData?.value != null)
            IconButton(
              tooltip: 'Edit Playlist',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () {
                final detail = detailAsync.asData!.value;
                Navigator.of(context, rootNavigator: true).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PlaylistFormView(
                      playlist: detail.toPlaylistModel(),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
      body: detailAsync.when(
        loading: () => const AppShimmerList(),
        error: (err, _) => AppErrorView(
          message: err is ApiException
              ? err.message
              : 'Gagal memuat detail playlist.',
          onRetry: () => ref.invalidate(playlistDetailProvider(playlistId)),
        ),
        data: (detail) => _buildContent(context, ref, detail),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    WidgetRef ref,
    PlaylistDetailModel detail,
  ) {
    final cs = Theme.of(context).colorScheme;
    final coverColor = parseHexColor(detail.coverColor);
    final tracks = detail.tracks.map((e) => e.track).toList();

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(playlistDetailProvider(playlistId));
        await ref.read(playlistDetailProvider(playlistId).future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          // Header Playlist
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppCoverImage(
                imageUrl: detail.coverUrl,
                size: 88,
                borderRadius: 14,
                fallbackColor: coverColor,
                fallbackIcon: Icons.queue_music_rounded,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      detail.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      detail.description,
                      style: TextStyle(
                        fontSize: 14,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${detail.trackCount} lagu',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Tombol Putar Semua
          ElevatedButton.icon(
            onPressed: tracks.isEmpty
                ? null
                : () async {
                    try {
                      await startPlaybackQueue(ref, tracks, 0);
                    } catch (_) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Gagal memutar playlist.'),
                          backgroundColor: AppColors.error,
                        ),
                      );
                    }
                  },
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Putar Semua'),
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 16),

          // Daftar Lagu di dalam Playlist
          if (tracks.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: AppEmptyView(
                icon: Icons.queue_music_outlined,
                title: 'Playlist Masih Kosong',
                subtitle:
                    'Tambahkan lagu lewat menu titik tiga pada lagu mana pun di Home atau Lagu Saya.',
              ),
            )
          else
            ...List.generate(tracks.length, (index) {
              final track = tracks[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TrackTile(
                  track: track,
                  onTap: () async {
                    try {
                      await startPlaybackQueue(ref, tracks, index);
                    } catch (_) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Gagal memutar lagu.'),
                          backgroundColor: AppColors.error,
                        ),
                      );
                    }
                  },
                  onMorePressed: () => _showTrackMenu(context, ref, track),
                ),
              );
            }),
        ],
      ),
    );
  }
}