import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../config/app_theme.dart';
import '../../models/playlist_model.dart';
import '../../models/track_model.dart';
import '../../providers/playlist_provider.dart';
import '../../services/api_exception.dart';
import '../screen/playlist_form_view.dart';
import 'app_cover_image.dart';

class AddToPlaylistSheet extends ConsumerWidget {
  final TrackModel track;

  const AddToPlaylistSheet({super.key, required this.track});

  static void show(BuildContext context, TrackModel track) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (_) => AddToPlaylistSheet(track: track),
    );
  }

  Future<void> _addTrack(
    BuildContext context,
    WidgetRef ref,
    PlaylistModel playlist,
  ) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    try {
      await ref.read(playlistServiceProvider).addTrackToPlaylist(
            playlistId: playlist.id,
            trackId: track.id,
          );
      ref.invalidate(playlistsProvider);
      ref.invalidate(playlistDetailProvider(playlist.id));

      navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text('Ditambahkan ke "${playlist.name}"'),
          backgroundColor: AppColors.success,
        ),
      );
    } on ApiException catch (e) {
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor:
              e.statusCode == 409 ? AppColors.warning : AppColors.error,
        ),
      );
    } catch (_) {
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Gagal menambahkan lagu ke playlist.'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final state = ref.watch(playlistsProvider);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.65,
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
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(
                    width: double.infinity,
                    child: Text(
                      'Tambahkan ke Playlist',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${track.title} • ${track.artist}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),

            // Pintasan Buat Playlist Baru
            ListTile(
              leading: CircleAvatar(
                backgroundColor: cs.primary.withValues(alpha: 0.14),
                child: Icon(Icons.add_rounded, color: cs.primary),
              ),
              title: const Text(
                'Buat Playlist Baru',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const PlaylistFormView(),
                  ),
                );
              },
            ),
            const Divider(height: 1),

            if (state.isLoading && state.playlists.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            else if (state.playlists.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Belum ada playlist. Buat playlist baru di atas.',
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: state.playlists.length,
                  itemBuilder: (_, index) {
                    final playlist = state.playlists[index];
                    return ListTile(
                      leading: AppCoverImage(
                        imageUrl: playlist.coverUrl,
                        size: 44,
                        borderRadius: 8,
                        fallbackColor: parseHexColor(playlist.coverColor),
                        fallbackIcon: Icons.queue_music_rounded,
                      ),
                      title: Text(
                        playlist.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text('${playlist.trackCount} lagu'),
                      onTap: () => _addTrack(context, ref, playlist),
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