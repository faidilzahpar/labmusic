import 'dart:io';
import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../config/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/player_provider.dart';
import '../../providers/track_provider.dart';
import '../../services/api_exception.dart';
import '../../services/lrclib_service.dart';
import '../../utils/file_picker_helper.dart';
import '../../utils/formatters.dart';
import '../../utils/lrc_parser.dart';
import '../../utils/validators.dart';
import '../widget/enrich_apply_sheet.dart';
import '../widget/enrich_picker_sheet.dart';

class UploadView extends ConsumerStatefulWidget {
  final VoidCallback? onUploadSuccess;

  const UploadView({super.key, this.onUploadSuccess});

  @override
  ConsumerState<UploadView> createState() => _UploadViewState();
}

class _UploadViewState extends ConsumerState<UploadView> {
  static const int _maxAudioBytes = 50 * 1024 * 1024; // 50 MB
  static const List<String> _allowedAudioExts = ['mp3', 'm4a', 'flac', 'wav'];

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _artistController = TextEditingController();
  final _albumController = TextEditingController();
  final _genreController = TextEditingController();
  final _yearController = TextEditingController(
    text: DateTime.now().year.toString(),
  );

  // Data file audio & metadata teknis yang terbaca
  String? _audioPath;
  String? _audioFileName;
  int _audioFileSize = 0;
  String _codec = '';
  int _bitrate = 0;
  int _sampleRate = 0;
  int _durationSec = 0;

  // Data cover opsional (file manual, ekstrak bawaan, atau hasil Re-enrich)
  String? _coverPath;
  Uint8List? _embeddedCoverBytes;
  String? _embeddedCoverMimeType;
  String? _coverFileName;
  String? _coverSourceLabel;
  bool _yearFromFile = false;

  bool get _isCoverAuto => _coverSourceLabel != null;

  bool get _hasCover =>
      _coverPath != null ||
      (_embeddedCoverBytes != null && _embeddedCoverBytes!.isNotEmpty);

  // Data lirik opsional (bawaan metadata file audio atau dari LRCLIB)
  String? _lyricsSynced;
  String? _lyricsPlain;
  String? _lyricsSourceLabel;
  bool _isSearchingLyrics = false;
  bool _isEnriching = false;

  bool get _hasLyrics =>
      (_lyricsSynced != null && _lyricsSynced!.trim().isNotEmpty) ||
      (_lyricsPlain != null && _lyricsPlain!.trim().isNotEmpty);

  // State upload
  bool _isUploading = false;
  double? _uploadProgress;
  String? _errorMessage;

  @override
  void dispose() {
    _titleController.dispose();
    _artistController.dispose();
    _albumController.dispose();
    _genreController.dispose();
    _yearController.dispose();
    super.dispose();
  }

  Future<void> _pickAudioFile() async {
    if (_isUploading) return;

    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: _allowedAudioExts,
    );
    if (picked == null) return;

    final path = picked.path;
    if (path == null || path.isEmpty) {
      _showSnack('Gagal membaca lokasi file audio.', isError: true);
      return;
    }

    final ext = (picked.extension ?? '').toLowerCase();
    if (!_allowedAudioExts.contains(ext)) {
      _showSnack(
        'Format audio harus MP3, M4A, FLAC, atau WAV.',
        isError: true,
      );
      return;
    }

    final size =
        picked.lengthSync() ?? await picked.length() ?? await File(path).length();
    if (size <= 0) {
      _showSnack('File audio kosong atau rusak.', isError: true);
      return;
    }
    if (size > _maxAudioBytes) {
      _showSnack('Ukuran file audio maksimal 50 MB.', isError: true);
      return;
    }

    // Fallback judul dari nama file tanpa ekstensi
    final fallbackTitle = picked.name.replaceFirst(RegExp(r'\.[^.]+$'), '');
    String codec = ext.toUpperCase();
    int bitrate = 0;
    int sampleRate = 0;
    int durationSec = 0;

    String title = fallbackTitle;
    String artist = '';
    String album = 'Single';
    String genre = '';
    int releaseYear = DateTime.now().year;
    bool yearFromFile = false;

    Uint8List? embeddedCoverBytes;
    String? embeddedCoverMimeType;
    String? embeddedCoverFileName;
    String? coverWarning;
    String? extractedSyncedLyrics;
    String? extractedPlainLyrics;
    String? extractedLyricsSource;

    // Ekstrak metadata & cover bawaan otomatis (aman bila file tidak punya tag ID3)
    try {
      final meta = readMetadata(File(path), getImage: true);

      if (meta.title != null && meta.title!.trim().isNotEmpty) {
        title = meta.title!.trim();
      }
      if (meta.artist != null && meta.artist!.trim().isNotEmpty) {
        artist = meta.artist!.trim();
      }
      if (meta.album != null && meta.album!.trim().isNotEmpty) {
        album = meta.album!.trim();
      }
      if (meta.genres.isNotEmpty && meta.genres.first.trim().isNotEmpty) {
        genre = meta.genres.first.trim();
      }

      final parsedYear = meta.year?.year;
      final maxYear = DateTime.now().year + 1;
      if (parsedYear != null && parsedYear >= 1900 && parsedYear <= maxYear) {
        releaseYear = parsedYear;
        yearFromFile = true;
      }

      // audio_metadata_reader mengembalikan bitrate dalam bps -> ubah ke kbps
      final rawBitrate = meta.bitrate ?? 0;
      bitrate = rawBitrate > 10000 ? (rawBitrate / 1000).round() : rawBitrate;
      sampleRate = meta.sampleRate ?? 0;
      durationSec = meta.duration?.inSeconds ?? 0;

      // Ekstrak cover art bawaan (prioritaskan coverFront)
      if (meta.pictures.isNotEmpty) {
        final pic = meta.pictures.cast<Picture?>().firstWhere(
              (p) => p?.pictureType == PictureType.coverFront,
              orElse: () => meta.pictures.first,
            );
        if (pic != null && pic.bytes.isNotEmpty) {
          final detected = _detectCoverFormat(pic);
          if (detected == null) {
            coverWarning =
                'Cover bawaan file audio dilewati (format harus JPG, PNG, atau WEBP).';
          } else if (pic.bytes.length > FilePickerHelper.maxCoverBytes) {
            coverWarning =
                'Cover bawaan file audio dilewati (ukuran melebihi 5 MB).';
          } else {
            embeddedCoverBytes = pic.bytes;
            embeddedCoverMimeType = detected.mimeType;
            embeddedCoverFileName = 'embedded_cover.${detected.ext}';
          }
        }
      }

      // Ekstrak lirik bawaan dari metadata file audio (jika ada)
      final rawLyrics = meta.lyrics?.trim();
      if (rawLyrics != null && rawLyrics.isNotEmpty) {
        if (LrcParser.parse(rawLyrics).isNotEmpty) {
          extractedSyncedLyrics = rawLyrics;
          extractedLyricsSource = 'Synced Lyrics dari metadata file';
        } else {
          extractedPlainLyrics = rawLyrics;
          extractedLyricsSource = 'Plain Lyrics dari metadata file';
        }
      }
    } catch (_) {
      // Tetap lanjut menggunakan fallback nama file jika parser gagal
    }

    if (!mounted) return;
    setState(() {
      _audioPath = path;
      _audioFileName = picked.name;
      _audioFileSize = size;
      _codec = codec;
      _bitrate = bitrate;
      _sampleRate = sampleRate;
      _durationSec = durationSec;
      _errorMessage = null;

      // Jika file audio baru memiliki cover bawaan, otomatis pakai & preview
      if (embeddedCoverBytes != null) {
        _coverPath = null;
        _embeddedCoverBytes = embeddedCoverBytes;
        _embeddedCoverMimeType = embeddedCoverMimeType;
        _coverFileName = embeddedCoverFileName;
        _coverSourceLabel = 'Otomatis dari metadata';
      } else if (_isCoverAuto) {
        // Jika sebelumnya cover berasal dari audio lama/enrich & audio baru tanpa cover, bersihkan
        _embeddedCoverBytes = null;
        _embeddedCoverMimeType = null;
        _coverFileName = null;
        _coverSourceLabel = null;
      }

      _titleController.text = title;
      if (artist.isNotEmpty) _artistController.text = artist;
      _albumController.text = album;
      if (genre.isNotEmpty) _genreController.text = genre;
      _yearController.text = releaseYear.toString();
      _yearFromFile = yearFromFile;

      // Update lirik bawaan dari file audio baru
      _lyricsSynced = extractedSyncedLyrics;
      _lyricsPlain = extractedPlainLyrics;
      _lyricsSourceLabel = extractedLyricsSource;
    });

    if (coverWarning != null) {
      _showSnack(coverWarning, isWarning: true);
    }
  }

  ({String ext, String mimeType})? _detectCoverFormat(Picture pic) {
    final mime = pic.mimetype.trim().toLowerCase();
    if (mime == 'image/jpeg' || mime == 'image/jpg') {
      return (ext: 'jpg', mimeType: 'image/jpeg');
    }
    if (mime == 'image/png') {
      return (ext: 'png', mimeType: 'image/png');
    }
    if (mime == 'image/webp') {
      return (ext: 'webp', mimeType: 'image/webp');
    }

    // Fallback deteksi magic bytes jika mimetype kosong / generik
    final bytes = pic.bytes;
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return (ext: 'jpg', mimeType: 'image/jpeg');
    }
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return (ext: 'png', mimeType: 'image/png');
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return (ext: 'webp', mimeType: 'image/webp');
    }
    return null;
  }

  Future<void> _pickCoverImage() async {
    if (_isUploading) return;

    final result = await FilePickerHelper.pickCoverImage();
    if (!mounted || result == null) return;

    if (result.hasError) {
      _showSnack(result.errorMessage!, isError: true);
      return;
    }

    setState(() {
      _coverPath = result.path;
      _embeddedCoverBytes = null;
      _embeddedCoverMimeType = null;
      _coverFileName = result.fileName;
      _coverSourceLabel = null;
    });
  }

  void _removeCover() {
    if (_isUploading) return;
    setState(() {
      _coverPath = null;
      _embeddedCoverBytes = null;
      _embeddedCoverMimeType = null;
      _coverFileName = null;
      _coverSourceLabel = null;
    });
  }

  void _resetForm() {
    _formKey.currentState?.reset();
    _titleController.clear();
    _artistController.clear();
    _albumController.clear();
    _genreController.clear();
    _yearController.text = DateTime.now().year.toString();

    setState(() {
      _audioPath = null;
      _audioFileName = null;
      _audioFileSize = 0;
      _codec = '';
      _bitrate = 0;
      _sampleRate = 0;
      _durationSec = 0;
      _coverPath = null;
      _embeddedCoverBytes = null;
      _embeddedCoverMimeType = null;
      _coverFileName = null;
      _coverSourceLabel = null;
      _yearFromFile = false;
      _lyricsSynced = null;
      _lyricsPlain = null;
      _lyricsSourceLabel = null;
      _uploadProgress = null;
      _errorMessage = null;
    });
  }

  Future<void> _reEnrichMetadata() async {
    if (_isEnriching || _isUploading) return;
    final queryTitle = _titleController.text.trim();
    final queryArtist = _artistController.text.trim();
    if (queryTitle.isEmpty && queryArtist.isEmpty) {
      _showSnack('Pilih file audio atau isi judul lagu terlebih dahulu.',
          isError: true);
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

      // Lengkapi detail album (mis. genre & tahun rilis Deezer)
      final chosen = await enrichService.hydrateCandidate(selectedRaw);
      if (!mounted) return;

      final effectiveTitle =
          chosen.title.isNotEmpty ? chosen.title : queryTitle;
      final effectiveArtist =
          chosen.artist.isNotEmpty ? chosen.artist : queryArtist;
      final effectiveAlbum = chosen.album.isNotEmpty
          ? chosen.album
          : _albumController.text.trim();
      final effectiveDuration =
          _durationSec > 0 ? _durationSec : chosen.durationSec;

      // Cari lirik di LRCLIB paralel jika lirik belum ada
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

      // Susun daftar diff per-field (field kosong/default dicentang otomatis)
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
      if (chosen.releaseYear != null &&
          chosen.releaseYear.toString() != currentYear) {
        diffs.add(EnrichFieldDiff(
          field: EnrichField.releaseYear,
          label: 'Tahun Rilis',
          currentValue: currentYear,
          proposedValue: chosen.releaseYear.toString(),
          isEmptyOrDefault: !_yearFromFile || currentYear.isEmpty,
        ));
      }

      if (chosen.coverUrl != null && chosen.coverUrl!.isNotEmpty) {
        diffs.add(EnrichFieldDiff(
          field: EnrichField.cover,
          label: 'Cover Lagu',
          currentValue: _hasCover ? (_coverFileName ?? 'Cover saat ini') : '',
          proposedValue: 'Cover dari ${chosen.source}',
          isEmptyOrDefault: !_hasCover,
          previewCoverUrl: chosen.coverUrl,
        ));
      }

      if (!lyricResult.isEmpty) {
        diffs.add(EnrichFieldDiff(
          field: EnrichField.lyrics,
          label: 'Lirik',
          currentValue: _hasLyrics ? (_lyricsSourceLabel ?? 'Lirik saat ini') : '',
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
        _yearFromFile = true;
        applied.add('Tahun');
      }
      if (pickedFields.contains(EnrichField.cover) &&
          chosen.coverUrl != null) {
        final downloaded =
            await enrichService.downloadCoverBytes(chosen.coverUrl!);
        if (!mounted) return;
        if (downloaded != null) {
          _coverPath = null;
          _embeddedCoverBytes = downloaded.bytes;
          _embeddedCoverMimeType = downloaded.mimeType;
          _coverFileName = downloaded.fileName;
          _coverSourceLabel = 'Otomatis dari ${chosen.source} (Re-enrich)';
          applied.add('Cover');
        } else {
          _showSnack(
            'Cover dari ${chosen.source} tidak tersedia atau melebihi 5 MB.',
            isWarning: true,
          );
        }
      }
      if (pickedFields.contains(EnrichField.lyrics) && !lyricResult.isEmpty) {
        _lyricsSynced = lyricResult.syncedLyrics;
        _lyricsPlain = lyricResult.plainLyrics;
        _lyricsSourceLabel = lyricResult.hasSynced
            ? 'Synced Lyrics dari LRCLIB'
            : 'Plain Lyrics dari LRCLIB';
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
    if (_isSearchingLyrics || _isUploading) return;
    final title = _titleController.text.trim();
    final artist = _artistController.text.trim();
    if (title.isEmpty) {
      _showSnack('Pilih file audio atau isi judul lagu terlebih dahulu.',
          isError: true);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isSearchingLyrics = true);
    try {
      final result = await ref.read(lrclibServiceProvider).fetchLyrics(
            title: title,
            artist: artist,
            album: _albumController.text.trim(),
            durationSec: _durationSec,
          );
      if (!mounted) return;
      if (result.isEmpty) {
        _showSnack('Lirik tidak ditemukan di LRCLIB.', isError: true);
      } else {
        setState(() {
          _lyricsSynced = result.syncedLyrics;
          _lyricsPlain = result.plainLyrics;
          _lyricsSourceLabel = result.hasSynced
              ? 'Synced Lyrics dari LRCLIB'
              : 'Plain Lyrics dari LRCLIB';
        });
        _showSnack('Lirik ditemukan dan siap disimpan saat upload!');
      }
    } catch (_) {
      if (!mounted) return;
      _showSnack('Gagal menghubungi LRCLIB. Periksa koneksi internet.',
          isError: true);
    } finally {
      if (mounted) {
        setState(() => _isSearchingLyrics = false);
      }
    }
  }

  void _clearLyrics() {
    if (_isUploading) return;
    setState(() {
      _lyricsSynced = null;
      _lyricsPlain = null;
      _lyricsSourceLabel = null;
    });
  }

  Future<void> _submitUpload() async {
    if (_audioPath == null || _audioFileName == null) {
      _showSnack('Pilih file audio terlebih dahulu.', isError: true);
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _isUploading = true;
      _uploadProgress = 0;
      _errorMessage = null;
    });

    try {
      await ref.read(trackServiceProvider).createTrack(
            audioPath: _audioPath!,
            audioFileName: _audioFileName!,
            coverPath: _coverPath,
            coverBytes: _embeddedCoverBytes,
            coverFileName: _coverFileName,
            coverMimeType: _embeddedCoverMimeType,
            title: _titleController.text,
            artist: _artistController.text,
            album: _albumController.text,
            genre: _genreController.text,
            releaseYear: int.parse(_yearController.text.trim()),
            codec: _codec,
            bitrate: _bitrate,
            sampleRate: _sampleRate,
            durationSec: _durationSec,
            lyricsSynced: _lyricsSynced,
            lyricsPlain: _lyricsPlain,
            onSendProgress: (sent, total) {
              if (!mounted) return;
              setState(() {
                _uploadProgress = total > 0 ? sent / total : null;
              });
            },
          );

      if (!mounted) return;
      // Segarkan Home feed & statistik akun otomatis
      ref.invalidate(homeFeedProvider);
      ref.invalidate(myTracksProvider);
      ref.read(authProvider.notifier).refreshProfile();

      _resetForm();
      _showSnack('Lagu berhasil diunggah!');
      widget.onUploadSuccess?.call();
    } on ApiException catch (e) {
      if (!mounted) return;
      final detail = e.fieldErrors.isNotEmpty
          ? e.fieldErrors.values.first
          : e.message;
      setState(() => _errorMessage = detail);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal mengunggah lagu. Silakan coba lagi.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
          _uploadProgress = null;
        });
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
          title: const Text('Upload Lagu'),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(16),
          children: [
            // 1. Pemilih File Audio (Wajib)
            _buildAudioPickerCard(cs),

            // Ringkasan Detail File (muncul jika audio sudah dipilih)
            if (_audioPath != null) ...[
              const SizedBox(height: 12),
              _buildAudioMetaCard(cs),
            ],
            const SizedBox(height: 16),

            // 2. Pemilih Cover Lagu (Opsional)
            _buildCoverPickerCard(cs),
            const SizedBox(height: 12),

            // Tombol Re-enrich Metadata & Lirik (mengisi field yang masih kosong)
            OutlinedButton.icon(
              onPressed: (_isUploading || _isEnriching)
                  ? null
                  : _reEnrichMetadata,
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

            // 3. 5 Field Form Metadata
            TextFormField(
              controller: _titleController,
              enabled: !_isUploading,
              textInputAction: TextInputAction.next,
              validator: Validators.validateTrackTitle,
              decoration: const InputDecoration(
                labelText: 'Judul Lagu',
                hintText: 'Masukan judul lagu',
              ),
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _artistController,
              enabled: !_isUploading,
              textInputAction: TextInputAction.next,
              validator: Validators.validateTrackArtist,
              decoration: const InputDecoration(
                labelText: 'Artis',
                hintText: 'Masukan nama penyanyi',
              ),
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _albumController,
              enabled: !_isUploading,
              textInputAction: TextInputAction.next,
              validator: Validators.validateTrackAlbum,
              decoration: const InputDecoration(
                labelText: 'Album',
                hintText: 'Masukan nama album (kosong berarti single)',
              ),
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _genreController,
              enabled: !_isUploading,
              textInputAction: TextInputAction.next,
              validator: Validators.validateTrackGenre,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Genre',
                hintText: 'Pilih di bawah atau ketik sendiri',
              ),
            ),
            const SizedBox(height: 8),

            // Pilihan cepat Genre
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
                    onSelected: _isUploading
                        ? null
                        : (_) => setState(() => _genreController.text = genre),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _yearController,
              enabled: !_isUploading,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
              ],
              textInputAction: TextInputAction.done,
              validator: Validators.validateReleaseYear,
              decoration: const InputDecoration(
                labelText: 'Tahun Rilis',
                hintText: 'Masukan tahun rilis',
              ),
            ),
            const SizedBox(height: 16),

            // 4. Lirik Bawaan Metadata / LRCLIB (Opsional)
            _buildLyricsCard(cs),

            // Banner Error (jika ada gagal validasi server / jaringan)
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

            // Progress Bar saat mengunggah
            if (_isUploading) ...[
              const SizedBox(height: 18),
              LinearProgressIndicator(
                value: _uploadProgress,
                minHeight: 6,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 8),
              Text(
                _uploadProgress != null
                    ? 'Mengunggah... ${(_uploadProgress! * 100).round()}%'
                    : 'Memproses unggahan...',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: cs.onSurfaceVariant,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
            const SizedBox(height: 20),

            // Tombol Submit Upload
            ElevatedButton.icon(
              onPressed: _isUploading ? null : _submitUpload,
              icon: _isUploading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.cloud_upload_rounded),
              label: Text(_isUploading ? 'Mengunggah...' : 'Upload Lagu'),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildAudioPickerCard(ColorScheme cs) {
    final hasAudio = _audioPath != null;

    return Card(
      child: InkWell(
        onTap: _isUploading ? null : _pickAudioFile,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: hasAudio
                      ? cs.primary.withValues(alpha: 0.14)
                      : cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  hasAudio ? Icons.audio_file_rounded : Icons.upload_file_rounded,
                  color: hasAudio ? cs.primary : cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasAudio ? _audioFileName! : 'Pilih File Audio',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasAudio
                          ? '${Formatters.fileSize(_audioFileSize)} • Ketuk untuk ganti'
                          : 'MP3, M4A, FLAC, atau WAV (Maks. 50 MB)',
                      style: TextStyle(
                        fontSize: 13,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: cs.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAudioMetaCard(ColorScheme cs) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Detail File',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            _metaRow(cs, 'Format', _codec),
            _metaRow(cs, 'Bitrate', Formatters.bitrate(_bitrate)),
            _metaRow(cs, 'Sample Rate', Formatters.sampleRate(_sampleRate)),
            _metaRow(cs, 'Durasi', Formatters.duration(_durationSec)),
            _metaRow(cs, 'Ukuran File', Formatters.fileSize(_audioFileSize)),
          ],
        ),
      ),
    );
  }

  Widget _metaRow(ColorScheme cs, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
          Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildCoverPickerCard(ColorScheme cs) {
    final hasCover = _hasCover;
    Widget preview;
    if (_coverPath != null) {
      preview = Image.file(
        File(_coverPath!),
        width: 72,
        height: 72,
        fit: BoxFit.cover,
      );
    } else if (_embeddedCoverBytes != null &&
        _embeddedCoverBytes!.isNotEmpty) {
      preview = Image.memory(
        _embeddedCoverBytes!,
        width: 72,
        height: 72,
        fit: BoxFit.cover,
      );
    } else {
      preview = Container(
        width: 72,
        height: 72,
        color: cs.surfaceContainerHighest,
        child: Icon(
          Icons.image_outlined,
          color: cs.onSurfaceVariant,
          size: 28,
        ),
      );
    }

    final titleText = !hasCover
        ? 'Cover Lagu (Opsional)'
        : _isCoverAuto
            ? (_coverSourceLabel!.contains('Re-enrich')
                ? _coverSourceLabel!.replaceFirst('Otomatis dari ', 'Cover dari ')
                : 'Cover bawaan file audio')
            : (_coverFileName ?? 'Cover dipilih');

    final subtitleText = !hasCover
        ? 'JPG, PNG, atau WEBP (Maks. 5 MB)'
        : _isCoverAuto
            ? '${Formatters.fileSize(_embeddedCoverBytes!.length)} • Ketuk untuk ganti'
            : 'Ketuk untuk ganti gambar';

    return Card(
      child: InkWell(
        onTap: _isUploading ? null : _pickCoverImage,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: preview,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titleText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitleText,
                      style: TextStyle(
                        fontSize: 13,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    if (_isCoverAuto) ...[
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
                          _coverSourceLabel!,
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
              if (hasCover)
                IconButton(
                  tooltip: 'Hapus Cover',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: _isUploading ? null : _removeCover,
                )
              else
                Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLyricsCard(ColorScheme cs) {
    final previewText = (_lyricsSynced != null && _lyricsSynced!.trim().isNotEmpty)
        ? _lyricsSynced!.trim()
        : (_lyricsPlain ?? '').trim();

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
                    'Lirik Lagu (Opsional)',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
                if (_hasLyrics)
                  IconButton(
                    tooltip: 'Hapus Lirik',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: _isUploading ? null : _clearLyrics,
                  ),
              ],
            ),
            if (_hasLyrics) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  _lyricsSourceLabel ?? 'Lirik tersedia',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: cs.primary,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxHeight: 110),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    previewText,
                    style: TextStyle(
                      fontSize: 12,
                      color: cs.onSurfaceVariant,
                      fontFamily:
                          _lyricsSynced != null ? 'monospace' : null,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Lirik akan ikut disimpan ke database saat lagu diunggah.',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
            ] else ...[
              Text(
                'Tidak ada lirik bawaan pada file. Kamu bisa mencarinya otomatis dari LRCLIB sebelum upload.',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: (_isUploading || _isSearchingLyrics)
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
            ],
          ],
        ),
      ),
    );
  }
}