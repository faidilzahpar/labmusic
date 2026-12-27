import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../config/app_theme.dart';
import '../../models/track_model.dart';
import '../../providers/track_provider.dart';
import '../../services/api_exception.dart';
import '../../utils/validators.dart';
import '../widget/app_cover_image.dart';

class EditTrackView extends ConsumerStatefulWidget {
  final TrackModel track;

  const EditTrackView({super.key, required this.track});

  @override
  ConsumerState<EditTrackView> createState() => _EditTrackViewState();
}

class _EditTrackViewState extends ConsumerState<EditTrackView> {
  static const int _maxCoverBytes = 5 * 1024 * 1024; // 5 MB
  static const List<String> _allowedCoverExts = ['jpg', 'jpeg', 'png', 'webp'];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _artistController;
  late final TextEditingController _albumController;
  late final TextEditingController _genreController;
  late final TextEditingController _yearController;

  String? _newCoverPath;
  String? _newCoverFileName;
  bool _removeCover = false;
  bool _isSaving = false;
  String? _errorMessage;

  bool get _hasCloudCover =>
      widget.track.coverUrl != null && widget.track.coverUrl!.trim().isNotEmpty;

  bool get _hasVisibleCover =>
      _newCoverPath != null || (!_removeCover && _hasCloudCover);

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
  }

  @override
  void dispose() {
    _titleController.dispose();
    _artistController.dispose();
    _albumController.dispose();
    _genreController.dispose();
    _yearController.dispose();
    super.dispose();
  }

  Future<void> _pickCoverImage() async {
    if (_isSaving) return;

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
      _newCoverPath = path;
      _newCoverFileName = picked.name;
      _removeCover = false;
    });
  }

  void _clearOrRemoveCover() {
    if (_isSaving) return;
    setState(() {
      if (_newCoverPath != null) {
        _newCoverPath = null;
        _newCoverFileName = null;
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
      await ref.read(trackServiceProvider).updateTrack(
            id: widget.track.id,
            title: _titleController.text,
            artist: _artistController.text,
            album: _albumController.text,
            genre: _genreController.text,
            releaseYear: int.parse(_yearController.text.trim()),
            coverPath: _newCoverPath,
            coverFileName: _newCoverFileName,
            removeCover: _removeCover,
          );

      if (!mounted) return;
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
        title: const Text('Edit Lagu'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildCoverCard(cs),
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
}