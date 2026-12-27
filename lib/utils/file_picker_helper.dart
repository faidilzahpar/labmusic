import 'dart:io';
import 'package:file_picker/file_picker.dart';

class PickedFileResult {
  final String? path;
  final String? fileName;
  final String? errorMessage;

  const PickedFileResult({
    this.path,
    this.fileName,
    this.errorMessage,
  });

  bool get hasError => errorMessage != null;
}

class FilePickerHelper {
  FilePickerHelper._();

  static const int maxCoverBytes = 5 * 1024 * 1024; // 5 MB
  static const List<String> allowedCoverExts = ['jpg', 'jpeg', 'png', 'webp'];

  static Future<PickedFileResult?> pickCoverImage() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: allowedCoverExts,
    );
    if (file == null) return null;

    final path = file.path;
    if (path == null || path.isEmpty) {
      return const PickedFileResult(
        errorMessage: 'Gagal membaca lokasi gambar cover.',
      );
    }

    final ext = (file.extension ?? '').toLowerCase();
    if (!allowedCoverExts.contains(ext)) {
      return const PickedFileResult(
        errorMessage: 'Format gambar cover harus JPG, JPEG, PNG, atau WEBP.',
      );
    }

    final size =
        file.lengthSync() ?? await file.length() ?? await File(path).length();
    if (size > maxCoverBytes) {
      return const PickedFileResult(
        errorMessage: 'Ukuran gambar cover maksimal 5 MB.',
      );
    }

    return PickedFileResult(
      path: path,
      fileName: file.name,
    );
  }
}
