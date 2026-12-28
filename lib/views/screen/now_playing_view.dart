import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:palette_generator/palette_generator.dart';
import '../../config/app_theme.dart';
import '../../providers/player_provider.dart';
import '../../utils/formatters.dart';
import '../widget/add_to_playlist_sheet.dart';
import '../widget/app_cover_image.dart';
import '../widget/equalizer_sheet.dart';
import '../widget/lyrics_view.dart';
import '../widget/quality_badge.dart';
import '../widget/queue_sheet.dart';
import '../widget/technical_metadata_sheet.dart';

class NowPlayingView extends ConsumerStatefulWidget {
  const NowPlayingView({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => const NowPlayingView(),
        transitionsBuilder: (_, animation, _, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          );
        },
      ),
    );
  }

  @override
  ConsumerState<NowPlayingView> createState() => _NowPlayingViewState();
}

class _NowPlayingViewState extends ConsumerState<NowPlayingView> {
  static const Color _defaultTopColor = Color(0xFF241712);
  static const Color _bottomColor = Color(0xFF0E0E12);

  final Map<String, Color> _paletteCache = {};
  String? _lastCoverUrl;
  Color _topColor = _defaultTopColor;
  double? _dragSeekMs;

  Future<void> _updatePalette(String? coverUrl) async {
    if (coverUrl == _lastCoverUrl) return;
    _lastCoverUrl = coverUrl;

    if (coverUrl == null || coverUrl.trim().isEmpty) {
      if (mounted) setState(() => _topColor = _defaultTopColor);
      return;
    }

    final cached = _paletteCache[coverUrl];
    if (cached != null) {
      if (mounted) setState(() => _topColor = cached);
      return;
    }

    try {
      final palette = await PaletteGenerator.fromImageProvider(
        CachedNetworkImageProvider(coverUrl),
        maximumColorCount: 16,
      );
      final extracted = palette.darkMutedColor?.color ??
          palette.darkVibrantColor?.color ??
          palette.dominantColor?.color;
      final color = extracted != null
          ? Color.lerp(extracted, _bottomColor, 0.35)!
          : _defaultTopColor;
      _paletteCache[coverUrl] = color;
      if (mounted && _lastCoverUrl == coverUrl) {
        setState(() => _topColor = color);
      }
    } catch (_) {
      if (mounted && _lastCoverUrl == coverUrl) {
        setState(() => _topColor = _defaultTopColor);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final track = ref.watch(currentTrackProvider).asData?.value;
    if (track == null) {
      return Scaffold(
        backgroundColor: _bottomColor,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
        ),
        body: const Center(
          child: Text(
            'Tidak ada lagu yang sedang diputar.',
            style: TextStyle(color: Colors.white70),
          ),
        ),
      );
    }

    if (track.coverUrl != _lastCoverUrl) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _updatePalette(track.coverUrl);
      });
    }

    final handler = ref.read(audioHandlerProvider);
    final playing = ref.watch(playingProvider).asData?.value ?? false;
    final processing = ref.watch(processingStateProvider).asData?.value ??
        ProcessingState.idle;
    final position = ref.watch(positionProvider).asData?.value ?? Duration.zero;
    final buffered =
        ref.watch(bufferedPositionProvider).asData?.value ?? Duration.zero;
    final duration = ref.watch(durationProvider).asData?.value ??
        Duration(seconds: track.durationSec);
    final shuffleEnabled =
        ref.watch(shuffleModeProvider).asData?.value ?? false;
    final loopMode =
        ref.watch(loopModeProvider).asData?.value ?? LoopMode.off;

    final isBuffering = processing == ProcessingState.loading ||
        processing == ProcessingState.buffering;

    final maxMs = duration.inMilliseconds > 0
        ? duration.inMilliseconds.toDouble()
        : 1.0;
    final currentMs = (_dragSeekMs ?? position.inMilliseconds.toDouble())
        .clamp(0.0, maxMs);
    final bufferedFraction = (buffered.inMilliseconds / maxMs).clamp(0.0, 1.0);

    final size = MediaQuery.of(context).size;
    final coverSize = (size.width - 56).clamp(200.0, 340.0);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_topColor, _bottomColor],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          centerTitle: true,
          leading: IconButton(
            tooltip: 'Tutup',
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'SEDANG DIPUTAR',
                style: TextStyle(
                  color: Colors.white60,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.2,
                ),
              ),
              Text(
                track.album,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Tambahkan ke Playlist',
              icon: const Icon(Icons.playlist_add_rounded),
              onPressed: () => AddToPlaylistSheet.show(context, track),
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                const Spacer(),
                // Cover Art Besar
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.45),
                        blurRadius: 28,
                        offset: const Offset(0, 14),
                      ),
                    ],
                  ),
                  child: AppCoverImage(
                    imageUrl: track.coverUrl,
                    size: coverSize,
                    borderRadius: 18,
                  ),
                ),
                const Spacer(),

                // Judul, Artis, Uploader & QualityBadge
                Align(
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${track.artist} • Diunggah oleh ${track.uploader.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          QualityBadge(
                            codec: track.codec,
                            bitrate: track.bitrate,
                          ),
                          if (track.sampleRate > 0)
                            Text(
                              Formatters.sampleRate(track.sampleRate),
                              style: const TextStyle(
                                color: Colors.white60,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Seekbar dengan Buffered Progress
                Stack(
                  alignment: Alignment.center,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: bufferedFraction,
                          minHeight: 4,
                          backgroundColor: Colors.white24,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            Colors.white38,
                          ),
                        ),
                      ),
                    ),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 4,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 7,
                        ),
                        overlayShape: const RoundSliderOverlayShape(
                          overlayRadius: 16,
                        ),
                        activeTrackColor: AppColors.accentPrimary,
                        inactiveTrackColor: Colors.transparent,
                        thumbColor: AppColors.accentPrimary,
                      ),
                      child: Slider(
                        min: 0.0,
                        max: maxMs,
                        value: currentMs,
                        onChanged: (val) => setState(() => _dragSeekMs = val),
                        onChangeEnd: (val) async {
                          await handler.seek(
                            Duration(milliseconds: val.round()),
                          );
                          if (mounted) {
                            setState(() => _dragSeekMs = null);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        Formatters.duration(
                          Duration(milliseconds: currentMs.round()).inSeconds,
                        ),
                        style: const TextStyle(
                          color: Colors.white60,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        Formatters.duration(duration.inSeconds),
                        style: const TextStyle(
                          color: Colors.white60,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Kontrol Pemutaran Lengkap
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      tooltip: 'Acak',
                      onPressed: handler.toggleShuffle,
                      icon: Icon(
                        Icons.shuffle_rounded,
                        color: shuffleEnabled
                            ? AppColors.accentPrimary
                            : Colors.white60,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Sebelumnya',
                      iconSize: 38,
                      color: Colors.white,
                      onPressed: handler.skipToPrevious,
                      icon: const Icon(Icons.skip_previous_rounded),
                    ),
                    SizedBox(
                      width: 68,
                      height: 68,
                      child: FloatingActionButton(
                        elevation: 0,
                        shape: const CircleBorder(),
                        backgroundColor: AppColors.accentPrimary,
                        foregroundColor: Colors.white,
                        onPressed: () {
                          if (playing) {
                            handler.pause();
                          } else {
                            handler.play();
                          }
                        },
                        child: isBuffering
                            ? const SizedBox(
                                width: 26,
                                height: 26,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(
                                playing
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                size: 38,
                              ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Berikutnya',
                      iconSize: 38,
                      color: Colors.white,
                      onPressed: handler.skipToNext,
                      icon: const Icon(Icons.skip_next_rounded),
                    ),
                    IconButton(
                      tooltip: 'Ulangi',
                      onPressed: handler.cycleLoopMode,
                      icon: Icon(
                        loopMode == LoopMode.one
                            ? Icons.repeat_one_rounded
                            : Icons.repeat_rounded,
                        color: loopMode == LoopMode.off
                            ? Colors.white60
                            : AppColors.accentPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Bar Aksi Bawah (Lirik, Info Teknis, Equalizer, Antrian)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _actionButton(
                      icon: Icons.lyrics_outlined,
                      label: 'Lirik',
                      onTap: () => LyricsView.show(context, track),
                    ),
                    _actionButton(
                      icon: Icons.info_outline_rounded,
                      label: 'Info Teknis',
                      onTap: () => TechnicalMetadataSheet.show(context, track),
                    ),
                    _actionButton(
                      icon: Icons.equalizer_rounded,
                      label: 'Equalizer',
                      onTap: () => EqualizerSheet.show(context),
                    ),
                    _actionButton(
                      icon: Icons.queue_music_rounded,
                      label: 'Antrian',
                      onTap: () => QueueSheet.show(context),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white70, size: 22),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
