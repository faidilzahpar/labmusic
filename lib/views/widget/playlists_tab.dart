import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../config/app_theme.dart';
import '../../models/playlist_model.dart';
import '../../providers/playlist_provider.dart';
import '../screen/playlist_detail_view.dart';
import '../screen/playlist_form_view.dart';
import 'app_cover_image.dart';
import 'app_empty_view.dart';
import 'app_error_view.dart';
import 'app_shimmer_list.dart';

class PlaylistsTab extends ConsumerWidget {
  const PlaylistsTab({super.key});

  void _openForm(BuildContext context, {PlaylistModel? playlist}) {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => PlaylistFormView(playlist: playlist),
      ),
    );
  }

  void _showMenu(BuildContext context, WidgetRef ref, PlaylistModel playlist) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit Playlist'),
              onTap: () {
                Navigator.of(ctx).pop();
                _openForm(context, playlist: playlist);
              },
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.error,
              ),
              title: const Text(
                'Hapus Playlist',
                style: TextStyle(color: AppColors.error),
              ),
              onTap: () {
                Navigator.of(ctx).pop();
                _confirmDelete(context, ref, playlist);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    PlaylistModel playlist,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Playlist?'),
        content: Text('Playlist "${playlist.name}" akan dihapus permanen.'),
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
    final messenger = ScaffoldMessenger.of(context);
    final err =
        await ref.read(playlistsProvider.notifier).deletePlaylist(playlist.id);

    messenger.showSnackBar(
      SnackBar(
        content: Text(err ?? 'Playlist berhasil dihapus'),
        backgroundColor: err == null ? AppColors.success : AppColors.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(playlistsProvider);

    return Scaffold(
      body: _buildBody(context, ref, state),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context),
        backgroundColor: AppColors.accentPrimary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Buat Playlist'),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    WidgetRef ref,
    PlaylistsState state,
  ) {
    final cs = Theme.of(context).colorScheme;

    if (state.isLoading && state.playlists.isEmpty) {
      return const AppShimmerList();
    }

    if (state.errorMessage != null && state.playlists.isEmpty) {
      return AppErrorView(
        message: state.errorMessage!,
        onRetry: () => ref.read(playlistsProvider.notifier).loadPlaylists(),
      );
    }

    if (state.playlists.isEmpty) {
      return AppEmptyView(
        icon: Icons.queue_music_outlined,
        title: 'Belum Ada Playlist',
        subtitle: 'Buat playlist pertamamu untuk mengelompokkan lagu favorit.',
        actionLabel: 'Buat Playlist Baru',
        onAction: () => _openForm(context),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(playlistsProvider.notifier).loadPlaylists(),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
        itemCount: state.playlists.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, index) {
          final playlist = state.playlists[index];
          return Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PlaylistDetailView(
                      playlistId: playlist.id,
                      initialTitle: playlist.name,
                    ),
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    AppCoverImage(
                      imageUrl: playlist.coverUrl,
                      size: 56,
                      fallbackColor: parseHexColor(playlist.coverColor),
                      fallbackIcon: Icons.queue_music_rounded,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            playlist.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${playlist.trackCount} lagu',
                            style: TextStyle(
                              fontSize: 14,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.more_vert_rounded),
                      onPressed: () => _showMenu(context, ref, playlist),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}