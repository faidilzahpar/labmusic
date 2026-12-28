import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/lrc_line.dart';
import '../../models/track_model.dart';
import '../../providers/player_provider.dart';
import '../../providers/track_provider.dart';
import '../../utils/lrc_parser.dart';

class LyricsView extends ConsumerStatefulWidget {
  final TrackModel track;

  const LyricsView({super.key, required this.track});

  static Future<void> show(BuildContext context, TrackModel track) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF141110),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => LyricsView(track: track),
    );
  }

  @override
  ConsumerState<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends ConsumerState<LyricsView> {
  final ScrollController _scrollController = ScrollController();
  bool _isLoadingDetail = false;
  bool _isSearchingLrclib = false;
  String? _syncedLyrics;
  String? _plainLyrics;
  List<LrcLine> _parsedLines = const [];
  List<GlobalKey> _lineKeys = const [];
  String? _statusMessage;
  int _lastActiveIndex = -1;
  bool _isUserScrolling = false;
  Timer? _resumeAutoScrollTimer;

  @override
  void initState() {
    super.initState();
    _applyLyrics(widget.track.lyricsSynced, widget.track.lyricsPlain);
    // Ambil detail track terbaru agar lirik dari database ikut termuat
    if ((_syncedLyrics == null || _syncedLyrics!.trim().isEmpty) &&
        (_plainLyrics == null || _plainLyrics!.trim().isEmpty)) {
      _loadTrackDetail();
    }
  }

  @override
  void dispose() {
    _resumeAutoScrollTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  void _applyLyrics(String? synced, String? plain) {
    _syncedLyrics = synced?.trim().isEmpty == true ? null : synced;
    _plainLyrics = plain?.trim().isEmpty == true ? null : plain;
    _parsedLines = LrcParser.parse(_syncedLyrics);
    _lineKeys = List.generate(_parsedLines.length, (_) => GlobalKey());
    _lastActiveIndex = -1;
  }

  Future<void> _loadTrackDetail() async {
    setState(() => _isLoadingDetail = true);
    try {
      final detail =
          await ref.read(trackServiceProvider).getTrackById(widget.track.id);
      if (!mounted) return;
      setState(() {
        _applyLyrics(detail.lyricsSynced, detail.lyricsPlain);
      });
    } catch (_) {
      // Biarkan UI menampilkan opsi cari di LRCLIB
    } finally {
      if (mounted) {
        setState(() => _isLoadingDetail = false);
      }
    }
  }

  Future<void> _fetchFromLrclib() async {
    setState(() {
      _isSearchingLrclib = true;
      _statusMessage = null;
    });
    try {
      final result = await ref.read(lrclibServiceProvider).fetchLyrics(
            title: widget.track.title,
            artist: widget.track.artist,
            album: widget.track.album,
            durationSec: widget.track.durationSec,
          );
      if (!mounted) return;
      if (result.isEmpty) {
        setState(() {
          _statusMessage = 'Lirik tidak ditemukan di LRCLIB.';
        });
      } else {
        setState(() {
          _applyLyrics(result.syncedLyrics, result.plainLyrics);
          _statusMessage = result.hasSynced
              ? 'Synced Lyrics dari LRCLIB'
              : 'Plain Lyrics dari LRCLIB';
        });

        // Simpan otomatis ke database cloud jika user adalah pemilik lagu
        // agar tidak perlu mencari ulang saat pemutaran berikutnya.
        if (widget.track.isOwner) {
          try {
            final updated = await ref.read(trackServiceProvider).updateTrack(
                  id: widget.track.id,
                  title: widget.track.title,
                  artist: widget.track.artist,
                  album: widget.track.album,
                  genre: widget.track.genre,
                  releaseYear: widget.track.releaseYear,
                  lyricsSynced: result.syncedLyrics,
                  lyricsPlain: result.plainLyrics,
                );
            ref.read(audioHandlerProvider).updateTrackMetadata(updated);
            ref.invalidate(homeFeedProvider);
            ref.invalidate(myTracksProvider);
            if (!mounted) return;
            setState(() {
              _statusMessage = result.hasSynced
                  ? 'Synced Lyrics ditemukan & disimpan otomatis!'
                  : 'Plain Lyrics ditemukan & disimpan otomatis!';
            });
          } catch (_) {
            if (!mounted) return;
            setState(() {
              _statusMessage =
                  'Lirik ditemukan (gagal menyimpan otomatis ke server).';
            });
          }
        } else {
          setState(() {
            _statusMessage = result.hasSynced
                ? 'Synced Lyrics dari LRCLIB (hanya pemilik yang dapat menyimpan)'
                : 'Plain Lyrics dari LRCLIB (hanya pemilik yang dapat menyimpan)';
          });
        }
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Gagal menghubungi LRCLIB. Periksa koneksi internet.';
      });
    } finally {
      if (mounted) {
        setState(() => _isSearchingLrclib = false);
      }
    }
  }

  void _scrollToActive(int index, {bool force = false}) {
    if (!mounted || index < 0 || index >= _lineKeys.length) return;
    if (!force && (_isUserScrolling || index == _lastActiveIndex)) return;
    _lastActiveIndex = index;

    final ctx = _lineKeys[index].currentContext;
    if (ctx == null) return;

    Scrollable.ensureVisible(
      ctx,
      alignment: 0.45,
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );
  }

  void _pauseAutoScrollTemporarily() {
    _isUserScrolling = true;
    _resumeAutoScrollTimer?.cancel();
    _resumeAutoScrollTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      _isUserScrolling = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final position = ref.watch(positionProvider).asData?.value ?? Duration.zero;
    final currentTrack = ref.watch(currentTrackProvider).asData?.value;
    final isSameTrack = currentTrack?.id == widget.track.id;

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.78,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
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
                          'Lirik',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${widget.track.title} • ${widget.track.artist}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white60,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_parsedLines.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: cs.primary.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Synced',
                        style: TextStyle(
                          color: cs.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white70),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            if (_statusMessage != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _statusMessage!,
                    style: TextStyle(
                      color: _parsedLines.isNotEmpty || _plainLyrics != null
                          ? cs.primary
                          : Colors.white60,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            const Divider(height: 1, color: Colors.white12),
            Expanded(
              child: _buildBody(cs, position, isSameTrack),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(ColorScheme cs, Duration position, bool isSameTrack) {
    if (_isLoadingDetail) {
      return Center(
        child: CircularProgressIndicator(color: cs.primary),
      );
    }

    // Mode Synced LRC
    if (_parsedLines.isNotEmpty) {
      final activeIndex =
          isSameTrack ? LrcParser.findActiveIndex(_parsedLines, position) : -1;

      if (activeIndex != _lastActiveIndex && activeIndex >= 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _scrollToActive(activeIndex);
        });
      }

      return LayoutBuilder(
        builder: (context, constraints) {
          final bottomPad = constraints.maxHeight * 0.45;
          return NotificationListener<UserScrollNotification>(
            onNotification: (notification) {
              if (notification.direction != ScrollDirection.idle) {
                _pauseAutoScrollTemporarily();
              }
              return false;
            },
            child: ShaderMask(
              shaderCallback: (bounds) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.white,
                  Colors.white,
                  Colors.transparent,
                ],
                stops: [0.0, 0.08, 0.9, 1.0],
              ).createShader(bounds),
              blendMode: BlendMode.dstIn,
              child: SingleChildScrollView(
                controller: _scrollController,
                padding: EdgeInsets.fromLTRB(24, 24, 24, bottomPad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: List.generate(_parsedLines.length, (index) {
                    final line = _parsedLines[index];
                    final isActive = index == activeIndex;
                    final display = line.text.isEmpty ? '♪' : line.text;

                    return InkWell(
                      key: _lineKeys[index],
                      borderRadius: BorderRadius.circular(10),
                      onTap: isSameTrack
                          ? () {
                              _resumeAutoScrollTimer?.cancel();
                              _isUserScrolling = false;
                              ref
                                  .read(audioHandlerProvider)
                                  .seek(line.timestamp);
                              _scrollToActive(index, force: true);
                            }
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 10,
                          horizontal: 6,
                        ),
                        child: AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 220),
                          style: TextStyle(
                            color: isActive ? Colors.white : Colors.white54,
                            fontSize: isActive ? 22 : 17,
                            fontWeight:
                                isActive ? FontWeight.w800 : FontWeight.w500,
                            height: 1.35,
                          ),
                          child: Text(display),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ),
          );
        },
      );
    }

    // Mode Plain Fallback
    if (_plainLyrics != null && _plainLyrics!.trim().isNotEmpty) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Text(
          _plainLyrics!,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            height: 1.7,
          ),
        ),
      );
    }

    // Mode Empty -> On-Demand LRCLIB Fallback
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.lyrics_outlined,
              size: 52,
              color: Colors.white38,
            ),
            const SizedBox(height: 14),
            const Text(
              'Belum Ada Lirik',
              style: TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Lirik belum tersimpan untuk lagu ini. Kamu bisa mencari langsung di LRCLIB.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white60, fontSize: 13),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _isSearchingLrclib ? null : _fetchFromLrclib,
              icon: _isSearchingLrclib
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.search_rounded),
              label: Text(
                _isSearchingLrclib ? 'Mencari...' : 'Cari Lirik di LRCLIB',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
