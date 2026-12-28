import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../config/app_theme.dart';
import '../../models/track_model.dart';
import '../../providers/player_provider.dart';
import '../../providers/theme_provider.dart';
import '../../providers/track_provider.dart';
import '../widget/app_empty_view.dart';
import '../widget/app_error_view.dart';
import '../widget/app_shimmer_list.dart';
import '../widget/technical_metadata_sheet.dart';
import '../widget/track_tile.dart';
import 'edit_track_view.dart';
import '../widget/add_to_playlist_sheet.dart';

class HomeView extends ConsumerStatefulWidget {
  final VoidCallback? onNavigateToUpload;

  const HomeView({super.key, this.onNavigateToUpload});

  @override
  ConsumerState<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends ConsumerState<HomeView> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 200) {
      ref.read(homeFeedProvider.notifier).loadMore();
    }
  }

  void _onSearchChanged(String value) {
    setState(() {}); // Untuk menampilkan/menyembunyikan tombol clear (X)
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      ref.read(homeFeedProvider.notifier).search(value);
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _searchController.clear();
    setState(() {});
    ref.read(homeFeedProvider.notifier).search('');
  }

  void _resetAll() {
    _debounce?.cancel();
    _searchController.clear();
    setState(() {});
    ref.read(homeFeedProvider.notifier).resetFilters();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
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
              leading: const Icon(Icons.playlist_add_rounded),
              title: const Text('Tambahkan ke Playlist'),
              onTap: () {
                Navigator.of(ctx).pop();
                AddToPlaylistSheet.show(context, track);
              },
            ),
            if (track.isOwner) ...[
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit Lagu'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => EditTrackView(track: track),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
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
    final err = await ref.read(homeFeedProvider.notifier).deleteTrack(track.id);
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
    final feed = ref.watch(homeFeedProvider);
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('LabMusic'),
        actions: [
          IconButton(
            tooltip: 'Muat Ulang',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.read(homeFeedProvider.notifier).loadInitial(),
          ),
          IconButton(
            tooltip: isDark ? 'Mode Terang' : 'Mode Gelap',
            icon: Icon(isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded),
            onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
          ),
        ],
      ),
      body: Column(
        children: [
          // Kolom Pencarian
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onTapOutside: (_) => FocusScope.of(context).unfocus(),
              onChanged: _onSearchChanged,
              onSubmitted: (val) {
                _debounce?.cancel();
                ref.read(homeFeedProvider.notifier).search(val);
              },
              decoration: InputDecoration(
                hintText: 'Cari lagu, artis, atau album...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: _clearSearch,
                      )
                    : null,
              ),
            ),
          ),

          // Scrollable Filter Genre Horizontal
          SizedBox(
            height: 48,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              itemCount: kMusicGenres.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, index) {
                final genre = kMusicGenres[index];
                final selected = feed.selectedGenre == genre;
                return ChoiceChip(
                  label: Text(genre),
                  selected: selected,
                  showCheckmark: false,
                  onSelected: (_) =>
                      ref.read(homeFeedProvider.notifier).selectGenre(genre),
                );
              },
            ),
          ),
          const Divider(height: 1),

          // Konten Utama (Loading / Error / Empty / List)
          Expanded(
            child: _buildBody(feed),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(HomeFeedState feed) {
    if (feed.isLoading && feed.tracks.isEmpty) {
      return const AppShimmerList();
    }

    if (feed.errorMessage != null && feed.tracks.isEmpty) {
      return AppErrorView(
        message: feed.errorMessage!,
        onRetry: () => ref.read(homeFeedProvider.notifier).loadInitial(),
      );
    }

    if (feed.tracks.isEmpty) {
      if (feed.hasActiveFilter) {
        final keyword = feed.query.trim();
        return AppEmptyView(
          icon: Icons.search_off_rounded,
          title: 'Lagu Tidak Ditemukan',
          subtitle: keyword.isNotEmpty
              ? 'Tidak ada lagu yang cocok dengan "$keyword".'
              : 'Belum ada lagu untuk genre ${feed.selectedGenre}.',
          actionLabel: 'Reset Filter',
          onAction: _resetAll,
        );
      }
      return AppEmptyView(
        title: 'Belum Ada Lagu di Feed',
        subtitle: 'Unggah lagu pertamamu agar muncul di katalog cloud LabMusic.',
        actionLabel: 'Upload Lagu Pertama',
        onAction: widget.onNavigateToUpload,
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(homeFeedProvider.notifier).loadInitial(),
      child: ListView.separated(
        controller: _scrollController,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: feed.tracks.length + (feed.isLoadingMore ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, index) {
          if (index >= feed.tracks.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
            );
          }

          final track = feed.tracks[index];
          return TrackTile(
            track: track,
            onTap: () async {
              try {
                await startPlaybackQueue(ref, feed.tracks, index);
              } catch (_) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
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