import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../config/app_theme.dart';
import '../../models/track_model.dart';
import '../../providers/player_provider.dart';
import '../../providers/track_provider.dart';
import '../../services/api_exception.dart';
import '../../services/lrclib_service.dart';
import '../../utils/file_picker_helper.dart';
import '../../utils/validators.dart';
import '../widget/app_cover_image.dart';
import '../widget/enrich_apply_sheet.dart';
import '../widget/enrich_picker_sheet.dart';

class EditTrackView extends ConsumerStatefulWidget {
  final TrackModel track;

  const EditTrackView({super.key, required this.track});

  @override
  ConsumerState<EditTrackView> createState() => _EditTrackViewState();
}

class _EditTrackViewState extends ConsumerState<EditTrackView> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _artistController;
  late final TextEditingController _albumController;
  late final TextEditingController _genreController;
  late final TextEditingController _yearController;
  late final TextEditingController _lyricsSyncedController;
  late final TextEditingController _lyricsPlainController;

  String? _newCoverPath;
  Uint8List? _newCoverBytes;
  String? _newCoverMimeType;
  String? _newCoverFileName;
  String? _newCoverSourceLabel;
  bool _removeCover = false;
  bool _isSaving = false;
  bool _isLoadingDetail = false;
  bool _isSearchingLyrics = false;
  bool _isEnriching = false;
  String? _lyricsStatus;
  bool _lyricsFound = false;
  String? _errorMessage;

  bool get _hasCloudCover =>
      widget.track.coverUrl != null && widget.track.coverUrl!.trim().isNotEmpty;

  bool get _hasVisibleCover =>
      _newCoverPath != null ||
      (_newCoverBytes != null && _newCoverBytes!.isNotEmpty) ||
      (!_removeCover && _hasCloudCover);

  bool get _hasLyrics =>
      _lyricsSyncedController.text.trim().isNotEmpty ||
      _lyricsPlainController.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.track.title);
    _artistController = TextEditingController(text: widget.track.artist);
    _albumController = TextEditingController(text: widget.track.album);
    _genreController = TextEditingController(text: widget.track.genre);
    _yearController = TextEditingController(
      text: widget.track.releaseYear > 0
          ? widget.track.releaseYear.toString()
          : DateTime.now().year.toString(),
    );
    _lyricsSyncedController =
        TextEditingController(text: widget.track.lyricsSynced ?? '');
    _lyricsPlainController =
        TextEditingController(text: widget.track.lyricsPlain ?? '');

    Future.microtask(_loadTrackDetail);
  }

  Future<void> _loadTrackDetail() async {
    setState(() => _isLoadingDetail = true);
    try {
      final detail =
          await ref.read(trackServiceProvider).getTrackById(widget.track.id);
      if (!mounted) return;
      _titleController.text = detail.title;
      _artistController.text = detail.artist;
      _albumController.text = detail.album;
      _genreController.text = detail.genre;
      if (detail.releaseYear > 0) {
        _yearController.text = detail.releaseYear.toString();
      }
      _lyricsSyncedController.text = detail.lyricsSynced ?? '';
      _lyricsPlainController.text = detail.lyricsPlain ?? '';
    } catch (_) {
      // Tetap gunakan data awal dari daftar jika fetch detail gagal
    } finally {
      if (mounted) {
        setState(() => _isLoadingDetail = false);
      }
    }
  }

  Future<void> _reEnrichMetadata() async {
    if (_isEnriching || _isSaving) return;
    final queryTitle = _titleController.text.trim();
    final queryArtist = _artistController.text.trim();
    if (queryTitle.isEmpty && queryArtist.isEmpty) {
      _showSnack('Isi judul lagu atau artis terlebih dahulu.', isError: true);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isEnriching = true);

    try {
      final enrichService = ref.read(metadataEnrichServiceProvider);
      final initialQuery =
          [queryTitle, queryArtist].where((s) => s.isNotEmpty).join(' ');
      final candidates = await enrichService.searchCandidates(
        title: queryTitle,
        artist: queryArtist,
      );
      if (!mounted) return;

      final selectedRaw = await EnrichPickerSheet.show(
        context,
        candidates: candidates,
        initialQuery: initialQuery,
        onSearch: (term) => enrichService.searchByTerm(term),
      );
      if (!mounted || selectedRaw == null) return;

      final chosen = await enrichService.hydrateCandidate(selectedRaw);
      if (!mounted) return;

      final effectiveTitle =
          chosen.title.isNotEmpty ? chosen.title : queryTitle;
      final effectiveArtist =
          chosen.artist.isNotEmpty ? chosen.artist : queryArtist;
      final effectiveAlbum = chosen.album.isNotEmpty
          ? chosen.album
          : _albumController.text.trim();
      final effectiveDuration = widget.track.durationSec > 0
          ? widget.track.durationSec
          : chosen.durationSec;

      LrclibResult lyricResult = LrclibResult.empty;
      if (effectiveTitle.isNotEmpty || effectiveArtist.isNotEmpty) {
        try {
          lyricResult = await ref.read(lrclibServiceProvider).fetchLyrics(
                title: effectiveTitle,
                artist: effectiveArtist,
                album: effectiveAlbum,
                durationSec: effectiveDuration,
              );
        } catch (_) {
          // Tetap lanjut meski LRCLIB gagal
        }
      }
      if (!mounted) return;

      final diffs = <EnrichFieldDiff>[];
      final currentTitle = _titleController.text.trim();
      if (chosen.title.isNotEmpty && chosen.title != currentTitle) {
        diffs.add(EnrichFieldDiff(
          field: EnrichField.title,
          label: 'Judul Lagu',
          currentValue: currentTitle,
          proposedValue: chosen.title,
          isEmptyOrDefault: currentTitle.isEmpty,
        ));
      }

      final currentArtist = _artistController.text.trim();
      if (chosen.artist.isNotEmpty && chosen.artist != currentArtist) {
        diffs.add(EnrichFieldDiff(
          field: EnrichField.artist,
          label: 'Artis',
          currentValue: currentArtist,
          proposedValue: chosen.artist,
          isEmptyOrDefault: currentArtist.isEmpty,
        ));
      }

      final currentAlbum = _albumController.text.trim();
      if (chosen.album.isNotEmpty && chosen.album != currentAlbum) {
        diffs.add(EnrichFieldDiff(
          field: EnrichField.album,
          label: 'Album',
          currentValue: currentAlbum,
          proposedValue: chosen.album,
          isEmptyOrDefault:
              currentAlbum.isEmpty || currentAlbum.toLowerCase() == 'single',
        ));
      }

      final currentGenre = _genreController.text.trim();
      if (chosen.genre.isNotEmpty &&
          chosen.genre.toLowerCase() != currentGenre.toLowerCase()) {
        diffs.add(EnrichFieldDiff(
          field: EnrichField.genre,
          label: 'Genre',
          currentValue: currentGenre,
          proposedValue: chosen.genre,
          isEmptyOrDefault: currentGenre.isEmpty,
        ));
      }

      final currentYear = _yearController.text.trim();
      final parsedYear = int.tryParse(currentYear) ?? 0;
      if (chosen.releaseYear != null &&
          chosen.releaseYear.toString() != currentYear) {
        diffs.add(EnrichFieldDiff(
          field: EnrichField.releaseYear,
          label: 'Tahun Rilis',
          currentValue: currentYear,
          proposedValue: chosen.releaseYear.toString(),
          isEmptyOrDefault: parsedYear <= 0,
        ));
      }

      if (chosen.coverUrl != null && chosen.coverUrl!.isNotEmpty) {
        diffs.add(EnrichFieldDiff(
          field: EnrichField.cover,
          label: 'Cover Lagu',
          currentValue: _hasVisibleCover ? 'Cover saat ini' : '',
          proposedValue: 'Cover dari ${chosen.source}',
          isEmptyOrDefault: !_hasVisibleCover,
          previewCoverUrl: chosen.coverUrl,
        ));
      }

      if (!lyricResult.isEmpty) {
        diffs.add(EnrichFieldDiff(
          field: EnrichField.lyrics,
          label: 'Lirik',
          currentValue: _hasLyrics ? 'Lirik saat ini' : '',
          proposedValue: lyricResult.hasSynced
              ? 'Synced Lyrics dari LRCLIB'
              : 'Plain Lyrics dari LRCLIB',
          isEmptyOrDefault: !_hasLyrics,
        ));
      }

      if (diffs.isEmpty) {
        _showSnack(
          'Semua metadata sudah sama dengan hasil ${chosen.source}.',
          isWarning: true,
        );
        return;
      }

      final pickedFields = await EnrichApplySheet.show(
        context,
        candidate: chosen,
        diffs: diffs,
      );
      if (!mounted || pickedFields == null || pickedFields.isEmpty) return;

      final applied = <String>[];
      if (pickedFields.contains(EnrichField.title)) {
        _titleController.text = chosen.title;
        applied.add('Judul');
      }
      if (pickedFields.contains(EnrichField.artist)) {
        _artistController.text = chosen.artist;
        applied.add('Artis');
      }
      if (pickedFields.contains(EnrichField.album)) {
        _albumController.text = chosen.album;
        applied.add('Album');
      }
      if (pickedFields.contains(EnrichField.genre)) {
        _genreController.text = chosen.genre;
        applied.add('Genre');
      }
      if (pickedFields.contains(EnrichField.releaseYear) &&
          chosen.releaseYear != null) {
        _yearController.text = chosen.releaseYear.toString();
        applied.add('Tahun');
      }
      if (pickedFields.contains(EnrichField.cover) &&
          chosen.coverUrl != null) {
        final downloaded =
            await enrichService.downloadCoverBytes(chosen.coverUrl!);
        if (!mounted) return;
        if (downloaded != null) {
          _newCoverPath = null;
          _newCoverBytes = downloaded.bytes;
          _newCoverMimeType = downloaded.mimeType;
          _newCoverFileName = downloaded.fileName;
          _newCoverSourceLabel = 'Otomatis dari ${chosen.source} (Re-enrich)';
          _removeCover = false;
          applied.add('Cover');
        } else {
          _showSnack(
            'Cover dari ${chosen.source} tidak tersedia atau melebihi 5 MB.',
            isWarning: true,
          );
        }
      }
      if (pickedFields.contains(EnrichField.lyrics) && !lyricResult.isEmpty) {
        if (lyricResult.hasSynced) {
          _lyricsSyncedController.text = lyricResult.syncedLyrics!;
        }
        if (lyricResult.hasPlain) {
          _lyricsPlainController.text = lyricResult.plainLyrics!;
        }
        _lyricsFound = true;
        _lyricsStatus = lyricResult.hasSynced
            ? 'Synced Lyrics ditemukan!'
            : 'Hanya Plain Lyrics tersedia';
        applied.add('Lirik');
      }

      if (!mounted) return;
      setState(() {});
      if (applied.isNotEmpty) {
        _showSnack('Metadata diperbarui: ${applied.join(', ')}');
      }
    } catch (_) {
      if (!mounted) return;
      _showSnack('Gagal mengambil metadata. Periksa koneksi internet.',
          isError: true);
    } finally {
      if (mounted) {
        setState(() => _isEnriching = false);
      }
    }
  }

  Future<void> _searchLyricsLrclib() async {
    if (_isSearchingLyrics || _isSaving) return;

    final title = _titleController.text.trim();
    final artist = _artistController.text.trim();
    if (title.isEmpty) {
      _showSnack('Isi judul lagu terlebih dahulu untuk mencari lirik.',
          isError: true);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isSearchingLyrics = true;
      _lyricsStatus = null;
      _lyricsFound = false;
    });

    try {
      final result = await ref.read(lrclibServiceProvider).fetchLyrics(
            title: title,
            artist: artist,
            album: _albumController.text.trim(),
            durationSec: widget.track.durationSec,
          );
      if (!mounted) return;

      if (result.isEmpty) {
        setState(() {
          _lyricsStatus = 'Lirik tidak ditemukan di LRCLIB';
          _lyricsFound = false;
        });
      } else {
        setState(() {
          if (result.hasSynced) {
            _lyricsSyncedController.text = result.syncedLyrics!;
          }
          if (result.hasPlain) {
            _lyricsPlainController.text = result.plainLyrics!;
          }
          _lyricsFound = true;
          _lyricsStatus = result.hasSynced
              ? 'Synced Lyrics ditemukan!'
              : 'Hanya Plain Lyrics tersedia';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _lyricsStatus = 'Gagal menghubungi LRCLIB. Periksa koneksi internet.';
        _lyricsFound = false;
      });
    } finally {
      if (mounted) {
        setState(() => _isSearchingLyrics = false);
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _artistController.dispose();
    _albumController.dispose();
    _genreController.dispose();
    _yearController.dispose();
    _lyricsSyncedController.dispose();
    _lyricsPlainController.dispose();
    super.dispose();
  }

  Future<void> _pickCoverImage() async {
    if (_isSaving) return;

    final result = await FilePickerHelper.pickCoverImage();
    if (!mounted || result == null) return;

    if (result.hasError) {
      _showSnack(result.errorMessage!, isError: true);
      return;
    }

    setState(() {
      _newCoverPath = result.path;
      _newCoverBytes = null;
      _newCoverMimeType = null;
      _newCoverFileName = result.fileName;
      _newCoverSourceLabel = null;
      _removeCover = false;
    });
  }

  void _clearOrRemoveCover() {
    if (_isSaving) return;
    setState(() {
      if (_newCoverPath != null || _newCoverBytes != null) {
        _newCoverPath = null;
        _newCoverBytes = null;
        _newCoverMimeType = null;
        _newCoverFileName = null;
        _newCoverSourceLabel = null;
      } else if (_hasCloudCover) {
        _removeCover = true;
      }
    });
  }

  Future<void> _submitUpdate() async {
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final updated = await ref.read(trackServiceProvider).updateTrack(
            id: widget.track.id,
            title: _titleController.text,
            artist: _artistController.text,
            album: _albumController.text,
            genre: _genreController.text,
            releaseYear: int.parse(_yearController.text.trim()),
            coverPath: _newCoverPath,
            coverBytes: _newCoverBytes,
            coverFileName: _newCoverFileName,
            coverMimeType: _newCoverMimeType,
            removeCover: _removeCover,
            lyricsSynced: _lyricsSyncedController.text,
            lyricsPlain: _lyricsPlainController.text,
          );

      if (!mounted) return;
      // Sinkronisasi metadata track yang sedang diputar (jika ada)
      ref.read(audioHandlerProvider).updateTrackMetadata(updated);
      // Refresh otomatis daftar lagu di Home & Lagu Saya
      ref.invalidate(homeFeedProvider);
      ref.invalidate(myTracksProvider);

      _showSnack('Lagu berhasil diperbarui');
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      final detail = e.fieldErrors.isNotEmpty
          ? e.fieldErrors.values.first
          : e.message;
      setState(() => _errorMessage = detail);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memperbarui lagu. Silakan coba lagi.';
      });
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _showSnack(
    String message, {
    bool isError = false,
    bool isWarning = false,
  }) {
    final color = isError
        ? AppColors.error
        : isWarning
            ? AppColors.warning
            : AppColors.success;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final genrePresets = kMusicGenres.where((g) => g != 'Semua').toList();

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Edit Lagu'),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(16),
          children: [
            _buildCoverCard(cs),
            const SizedBox(height: 12),

            OutlinedButton.icon(
              onPressed: (_isSaving || _isEnriching) ? null : _reEnrichMetadata,
              icon: _isEnriching
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_fix_high_rounded, size: 19),
              label: Text(
                _isEnriching
                    ? 'Mencari metadata...'
                    : 'Re-enrich Metadata & Lirik',
              ),
            ),
            const SizedBox(height: 20),

            TextFormField(
              controller: _titleController,
              enabled: !_isSaving,
              textInputAction: TextInputAction.next,
              validator: Validators.validateTrackTitle,
              decoration: const InputDecoration(
                labelText: 'Judul Lagu',
              ),
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _artistController,
              enabled: !_isSaving,
              textInputAction: TextInputAction.next,
              validator: Validators.validateTrackArtist,
              decoration: const InputDecoration(
                labelText: 'Artis',
              ),
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _albumController,
              enabled: !_isSaving,
              textInputAction: TextInputAction.next,
              validator: Validators.validateTrackAlbum,
              decoration: const InputDecoration(
                labelText: 'Album',
                hintText: 'Kosongkan untuk default Single',
              ),
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _genreController,
              enabled: !_isSaving,
              textInputAction: TextInputAction.next,
              validator: Validators.validateTrackGenre,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Genre',
              ),
            ),
            const SizedBox(height: 8),

            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: genrePresets.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, index) {
                  final genre = genrePresets[index];
                  final selected = _genreController.text.trim().toLowerCase() ==
                      genre.toLowerCase();
                  return ChoiceChip(
                    label: Text(genre),
                    selected: selected,
                    showCheckmark: false,
                    onSelected: _isSaving
                        ? null
                        : (_) => setState(() => _genreController.text = genre),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _yearController,
              enabled: !_isSaving,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
              ],
              textInputAction: TextInputAction.done,
              validator: Validators.validateReleaseYear,
              decoration: const InputDecoration(
                labelText: 'Tahun Rilis',
              ),
            ),
            const SizedBox(height: 22),

            // Bagian Re-enrich Lirik Otomatis (LRCLIB)
            _buildLyricsSection(cs),

            if (_errorMessage != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.error.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: AppColors.error,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(
                          color: AppColors.error,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 22),

            ElevatedButton.icon(
              onPressed: _isSaving ? null : _submitUpdate,
              icon: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_rounded),
              label: Text(_isSaving ? 'Menyimpan...' : 'Simpan Perubahan'),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildCoverCard(ColorScheme cs) {
    Widget preview;
    if (_newCoverPath != null) {
      preview = ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.file(
          File(_newCoverPath!),
          width: 60,
          height: 60,
          fit: BoxFit.cover,
        ),
      );
    } else if (_newCoverBytes != null && _newCoverBytes!.isNotEmpty) {
      preview = ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.memory(
          _newCoverBytes!,
          width: 60,
          height: 60,
          fit: BoxFit.cover,
        ),
      );
    } else if (!_removeCover && _hasCloudCover) {
      preview = AppCoverImage(imageUrl: widget.track.coverUrl, size: 60);
    } else {
      preview = Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(Icons.image_outlined, color: cs.onSurfaceVariant),
      );
    }

    return Card(
      child: InkWell(
        onTap: _isSaving ? null : _pickCoverImage,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              preview,
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _newCoverPath != null
                          ? (_newCoverFileName ?? 'Cover baru dipilih')
                          : _newCoverBytes != null
                              ? (_newCoverSourceLabel?.replaceFirst(
                                      'Otomatis dari ', 'Cover dari ') ??
                                  'Cover dari Re-enrich')
                              : _hasVisibleCover
                                  ? 'Cover Lagu'
                                  : 'Tambah Cover (Opsional)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _hasVisibleCover
                          ? 'Ketuk untuk ganti gambar'
                          : 'JPG, PNG, atau WEBP (Maks. 5 MB)',
                      style: TextStyle(
                        fontSize: 13,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    if (_newCoverSourceLabel != null) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: cs.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          _newCoverSourceLabel!,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: cs.primary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (_hasVisibleCover)
                IconButton(
                  tooltip: 'Hapus Cover',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: _isSaving ? null : _clearOrRemoveCover,
                )
              else
                Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLyricsSection(ColorScheme cs) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Lirik Lagu (LRCLIB)',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
                if (_isLoadingDetail)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Cari lirik otomatis dari LRCLIB atau sunting secara manual.',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: (_isSaving || _isSearchingLyrics)
                  ? null
                  : _searchLyricsLrclib,
              icon: _isSearchingLyrics
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.lyrics_outlined, size: 18),
              label: Text(
                _isSearchingLyrics
                    ? 'Mencari lirik...'
                    : 'Cari Lirik Otomatis (LRCLIB)',
              ),
            ),
            if (_lyricsStatus != null) ...[
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: (_lyricsFound ? AppColors.success : AppColors.warning)
                      .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _lyricsFound
                          ? Icons.check_circle_outline_rounded
                          : Icons.info_outline_rounded,
                      size: 16,
                      color:
                          _lyricsFound ? AppColors.success : AppColors.warning,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        _lyricsStatus!,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _lyricsFound
                              ? AppColors.success
                              : AppColors.warning,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            TextFormField(
              controller: _lyricsSyncedController,
              enabled: !_isSaving,
              maxLines: 5,
              minLines: 3,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              decoration: const InputDecoration(
                labelText: 'Synced Lyrics (LRC)',
                hintText: '[00:12.50] Baris lirik pertama...',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _lyricsPlainController,
              enabled: !_isSaving,
              maxLines: 5,
              minLines: 3,
              decoration: const InputDecoration(
                labelText: 'Plain Lyrics',
                hintText: 'Lirik teks biasa (fallback)...',
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}