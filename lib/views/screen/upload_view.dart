import 'dart:io';
import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../config/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/track_provider.dart';
import '../../services/api_exception.dart';
import '../../utils/formatters.dart';
import '../../utils/validators.dart';

class UploadView extends ConsumerStatefulWidget {
  final VoidCallback? onUploadSuccess;

  const UploadView({super.key, this.onUploadSuccess});

  @override
  ConsumerState<UploadView> createState() => _UploadViewState();
}

class _UploadViewState extends ConsumerState<UploadView> {
  static const int _maxAudioBytes = 50 * 1024 * 1024; // 50 MB
  static const int _maxCoverBytes = 5 * 1024 * 1024; // 5 MB
  static const List<String> _allowedAudioExts = ['mp3', 'm4a', 'flac', 'wav'];
  static const List<String> _allowedCoverExts = ['jpg', 'jpeg', 'png', 'webp'];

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

  // Data cover opsional
  String? _coverPath;
  String? _coverFileName;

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

    // Ekstrak metadata otomatis (aman bila file tidak punya tag ID3)
    try {
      final meta = readMetadata(File(path), getImage: false);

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
      }

      // audio_metadata_reader mengembalikan bitrate dalam bps -> ubah ke kbps
      final rawBitrate = meta.bitrate ?? 0;
      bitrate = rawBitrate > 10000 ? (rawBitrate / 1000).round() : rawBitrate;
      sampleRate = meta.sampleRate ?? 0;
      durationSec = meta.duration?.inSeconds ?? 0;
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

      _titleController.text = title;
      if (artist.isNotEmpty) _artistController.text = artist;
      _albumController.text = album;
      if (genre.isNotEmpty) _genreController.text = genre;
      _yearController.text = releaseYear.toString();
    });
  }

  Future<void> _pickCoverImage() async {
    if (_isUploading) return;

    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: _allowedCoverExts,
    );
    if (picked == null) return;

    final path = picked.path;
    if (path == null || path.isEmpty) {
      _showSnack('Gagal membaca lokasi gambar cover.', isError: true);
      return;
    }

    final ext = (picked.extension ?? '').toLowerCase();
    if (!_allowedCoverExts.contains(ext)) {
      _showSnack(
        'Format gambar cover harus JPG, JPEG, PNG, atau WEBP.',
        isError: true,
      );
      return;
    }

    final size =
        picked.lengthSync() ?? await picked.length() ?? await File(path).length();
    if (size > _maxCoverBytes) {
      _showSnack('Ukuran gambar cover maksimal 5 MB.', isError: true);
      return;
    }

    if (!mounted) return;
    setState(() {
      _coverPath = path;
      _coverFileName = picked.name;
    });
  }

  void _removeCover() {
    if (_isUploading) return;
    setState(() {
      _coverPath = null;
      _coverFileName = null;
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
      _coverFileName = null;
      _uploadProgress = null;
      _errorMessage = null;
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
            coverFileName: _coverFileName,
            title: _titleController.text,
            artist: _artistController.text,
            album: _albumController.text,
            genre: _genreController.text,
            releaseYear: int.parse(_yearController.text.trim()),
            codec: _codec,
            bitrate: _bitrate,
            sampleRate: _sampleRate,
            durationSec: _durationSec,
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

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.error : AppColors.success,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final genrePresets = kMusicGenres.where((g) => g != 'Semua').toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Upload Lagu'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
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
    final hasCover = _coverPath != null;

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
                child: hasCover
                    ? Image.file(
                        File(_coverPath!),
                        width: 60,
                        height: 60,
                        fit: BoxFit.cover,
                      )
                    : Container(
                        width: 60,
                        height: 60,
                        color: cs.surfaceContainerHighest,
                        child: Icon(
                          Icons.image_outlined,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasCover ? (_coverFileName ?? 'Cover dipilih') : 'Cover Lagu (Opsional)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasCover
                          ? 'Ketuk untuk ganti gambar'
                          : 'JPG, PNG, atau WEBP (Maks. 5 MB)',
                      style: TextStyle(
                        fontSize: 13,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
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
}