import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../config/app_theme.dart';
import '../../models/track_model.dart';
import '../../providers/player_provider.dart';
import '../../providers/track_provider.dart';
import '../screen/edit_track_view.dart';
import 'app_empty_view.dart';
import 'app_error_view.dart';
import 'app_shimmer_list.dart';
import 'technical_metadata_sheet.dart';
import 'track_tile.dart';
import 'add_to_playlist_sheet.dart';

class MyTracksTab extends ConsumerStatefulWidget {
  final VoidCallback? onNavigateToUpload;

  const MyTracksTab({super.key, this.onNavigateToUpload});

  @override
  ConsumerState<MyTracksTab> createState() => _MyTracksTabState();
}

class _MyTracksTabState extends ConsumerState<MyTracksTab> {
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 200) {
      ref.read(myTracksProvider.notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _openEdit(TrackModel track) {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => EditTrackView(track: track),
      ),
    );
  }

  void _showTrackMenu(TrackModel track) {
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
                  if (!mounted) return;
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text('"${track.title}" akan diputar berikutnya'),
                      backgroundColor: AppColors.success,
                    ),
                  );
                } catch (_) {
                  if (!mounted) return;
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
                  if (!mounted) return;
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text('"${track.title}" ditambahkan ke antrian'),
                      backgroundColor: AppColors.success,
                    ),
                  );
                } catch (_) {
                  if (!mounted) return;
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
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit Lagu'),
              onTap: () {
                Navigator.of(ctx).pop();
                _openEdit(track);
              },
            ),
            ListTile(
              leading: const Icon(Icons.playlist_add_rounded),
              title: const Text('Tambahkan ke Playlist'),
              onTap: () {
                Navigator.of(ctx).pop();
                AddToPlaylistSheet.show(context, track);
              },
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.error,
              ),
              title: const Text(
                'Hapus Lagu',
                style: TextStyle(color: AppColors.error),
              ),
              onTap: () {
                Navigator.of(ctx).pop();
                _confirmDelete(track);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(TrackModel track) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Lagu?'),
        content: Text('Lagu "${track.title}" akan dihapus permanen dari cloud.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    final err = await ref.read(myTracksProvider.notifier).deleteTrack(track.id);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(err ?? 'Lagu berhasil dihapus'),
        backgroundColor: err == null ? AppColors.success : AppColors.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(myTracksProvider);

    if (state.isLoading && state.tracks.isEmpty) {
      return const AppShimmerList();
    }

    if (state.errorMessage != null && state.tracks.isEmpty) {
      return AppErrorView(
        message: state.errorMessage!,
        onRetry: () => ref.read(myTracksProvider.notifier).loadInitial(),
      );
    }

    if (state.tracks.isEmpty) {
      return AppEmptyView(
        title: 'Belum Ada Lagu yang Diunggah',
        subtitle: 'Unggah lagu pertamamu agar muncul di sini.',
        actionLabel: 'Upload Lagu Pertama',
        onAction: widget.onNavigateToUpload,
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(myTracksProvider.notifier).loadInitial(),
      child: ListView.separated(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: state.tracks.length + (state.isLoadingMore ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, index) {
          if (index >= state.tracks.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
            );
          }

          final track = state.tracks[index];
          return TrackTile(
            track: track,
            onTap: () async {
              final messenger = ScaffoldMessenger.of(context);
              try {
                await startPlaybackQueue(ref, state.tracks, index);
              } catch (_) {
                if (!mounted) return;
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text('Gagal memutar lagu. Periksa koneksi internet.'),
                    backgroundColor: AppColors.error,
                  ),
                );
              }
            },
            onMorePressed: () => _showTrackMenu(track),
          );
        },
      ),
    );
  }
}