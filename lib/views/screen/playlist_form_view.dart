import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../config/app_theme.dart';
import '../../models/playlist_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/playlist_provider.dart';
import '../../services/api_exception.dart';
import '../../utils/validators.dart';
import '../widget/app_cover_image.dart';

class PlaylistFormView extends ConsumerStatefulWidget {
  final PlaylistModel? playlist;

  const PlaylistFormView({super.key, this.playlist});

  @override
  ConsumerState<PlaylistFormView> createState() => _PlaylistFormViewState();
}

class _PlaylistFormViewState extends ConsumerState<PlaylistFormView> {
  static const int _maxCoverBytes = 5 * 1024 * 1024; // 5 MB
  static const List<String> _allowedCoverExts = ['jpg', 'jpeg', 'png', 'webp'];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descController;
  late Color _currentColor;

  String get _hexColor => colorToHex(
        _currentColor,
        includeHashSign: true,
        enableAlpha: false,
      );

  String? _newCoverPath;
  String? _newCoverFileName;
  bool _removeCover = false;
  bool _isSaving = false;
  String? _errorMessage;

  bool get _isEdit => widget.playlist != null;

  bool get _hasCloudCover =>
      widget.playlist?.coverUrl != null &&
      widget.playlist!.coverUrl!.trim().isNotEmpty;

  bool get _hasVisibleCover =>
      _newCoverPath != null || (!_removeCover && _hasCloudCover);

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.playlist?.name ?? '');
    _descController = TextEditingController(
      text: widget.playlist?.description ?? '',
    );
    _currentColor = parseHexColor(
      widget.playlist?.coverColor ?? kDefaultPlaylistColor,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _openColorPicker() {
    if (_isSaving) return;
    showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Pilih Warna Sampul'),
          content: SingleChildScrollView(
            child: ColorPicker(
              pickerColor: _currentColor,
              onColorChanged: (color) {
                setState(() {
                  _currentColor = color;
                });
              },
              enableAlpha: false,
              labelTypes: const [],
              hexInputBar: true,
              pickerAreaHeightPercent: 0.7,
              pickerAreaBorderRadius: const BorderRadius.all(Radius.circular(10)),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    );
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

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final service = ref.read(playlistServiceProvider);
      if (_isEdit) {
        await service.updatePlaylist(
          id: widget.playlist!.id,
          name: _nameController.text,
          description: _descController.text,
          coverColor: _hexColor,
          coverPath: _newCoverPath,
          coverFileName: _newCoverFileName,
          removeCover: _removeCover,
        );
        ref.invalidate(playlistDetailProvider(widget.playlist!.id));
      } else {
        await service.createPlaylist(
          name: _nameController.text,
          description: _descController.text,
          coverColor: _hexColor,
          coverPath: _newCoverPath,
          coverFileName: _newCoverFileName,
        );
      }

      if (!mounted) return;
      ref.invalidate(playlistsProvider);
      ref.read(authProvider.notifier).refreshProfile();

      _showSnack(
        _isEdit ? 'Playlist berhasil diperbarui' : 'Playlist berhasil dibuat',
      );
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
        _errorMessage = 'Gagal menyimpan playlist. Silakan coba lagi.';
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

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit Playlist' : 'Buat Playlist'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Preview & Pilih Cover Playlist
            _buildCoverCard(cs),
            const SizedBox(height: 12),

            // Pilih Warna Sampul (ColorPicker gradasi bebas)
            _buildColorPickerCard(cs),
            const SizedBox(height: 20),

            // Nama Playlist
            TextFormField(
              controller: _nameController,
              enabled: !_isSaving,
              textInputAction: TextInputAction.next,
              validator: Validators.validatePlaylistName,
              decoration: const InputDecoration(
                labelText: 'Nama Playlist',
                hintText: 'Masukan nama playlist',
              ),
            ),
            const SizedBox(height: 14),

            // Deskripsi Playlist
            TextFormField(
              controller: _descController,
              enabled: !_isSaving,
              maxLines: 3,
              textInputAction: TextInputAction.done,
              validator: Validators.validatePlaylistDescription,
              decoration: const InputDecoration(
                labelText: 'Deskripsi',
                hintText: 'Ceritakan suasana atau isi playlist ini',
                alignLabelWithHint: true,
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
              onPressed: _isSaving ? null : _submit,
              icon: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(_isEdit ? Icons.save_rounded : Icons.add_rounded),
              label: Text(
                _isSaving
                    ? 'Menyimpan...'
                    : (_isEdit ? 'Simpan Perubahan' : 'Buat Playlist'),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildColorPickerCard(ColorScheme cs) {
    return Card(
      child: InkWell(
        onTap: _isSaving ? null : _openColorPicker,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _currentColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: cs.outline, width: 1.5),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Warna Sampul',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$_hexColor • Ketuk untuk ganti warna',
                      style: TextStyle(
                        fontSize: 13,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.palette_outlined, color: cs.onSurfaceVariant),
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
          width: 64,
          height: 64,
          fit: BoxFit.cover,
        ),
      );
    } else if (!_removeCover && _hasCloudCover) {
      preview = AppCoverImage(
        imageUrl: widget.playlist!.coverUrl,
        size: 64,
        fallbackColor: _currentColor,
        fallbackIcon: Icons.queue_music_rounded,
      );
    } else {
      preview = AppCoverImage(
        imageUrl: null,
        size: 64,
        fallbackColor: _currentColor,
        fallbackIcon: Icons.queue_music_rounded,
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
                              ? 'Cover Playlist'
                              : 'Cover Playlist (Opsional)',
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