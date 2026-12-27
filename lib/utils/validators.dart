class Validators {
  Validators._();

  static final RegExp _emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}$',
  );

  static String? validateName(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Nama lengkap wajib diisi';
    if (v.length < 3) return 'Nama minimal 3 karakter';
    if (v.length > 100) return 'Nama maksimal 100 karakter';
    return null;
  }

  static String? validateEmail(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Email wajib diisi';
    if (!_emailRegex.hasMatch(v)) return 'Format email tidak valid';
    if (v.length > 150) return 'Email maksimal 150 karakter';
    return null;
  }

  static String? validateLoginPassword(String? value) {
    if (value == null || value.isEmpty) return 'Password wajib diisi';
    return null;
  }

  static String? validateRegisterPassword(String? value) {
    if (value == null || value.isEmpty) return 'Password wajib diisi';
    if (value.length < 6) return 'Password minimal 6 karakter';
    if (value.length > 72) return 'Password maksimal 72 karakter';
    return null;
  }

  static String? validateConfirmPassword(String? value, String password) {
    if (value == null || value.isEmpty) return 'Konfirmasi password wajib diisi';
    if (value != password) return 'Konfirmasi password tidak cocok';
    return null;
  }

    static String? validateTrackTitle(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Judul lagu wajib diisi';
    if (v.length < 2) return 'Judul lagu minimal 2 karakter';
    if (v.length > 150) return 'Judul lagu maksimal 150 karakter';
    return null;
  }

  static String? validateTrackArtist(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Nama artis wajib diisi';
    if (v.length < 2) return 'Nama artis minimal 2 karakter';
    if (v.length > 120) return 'Nama artis maksimal 120 karakter';
    return null;
  }

  static String? validateTrackAlbum(String? value) {
    final v = (value ?? '').trim();
    if (v.length > 120) return 'Nama album maksimal 120 karakter';
    return null;
  }

  static String? validateTrackGenre(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Genre wajib diisi';
    if (v.length < 2) return 'Genre minimal 2 karakter';
    if (v.length > 60) return 'Genre maksimal 60 karakter';
    return null;
  }

  static String? validateReleaseYear(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Tahun rilis wajib diisi';
    final year = int.tryParse(v);
    final maxYear = DateTime.now().year + 1;
    if (year == null || year < 1900 || year > maxYear) {
      return 'Tahun rilis harus antara 1900 hingga $maxYear';
    }
    return null;
  }

  static String? validatePlaylistName(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Nama playlist wajib diisi';
    if (v.length < 3) return 'Nama playlist minimal 3 karakter';
    if (v.length > 120) return 'Nama playlist maksimal 120 karakter';
    return null;
  }

  static String? validatePlaylistDescription(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Deskripsi playlist wajib diisi';
    if (v.length > 500) return 'Deskripsi maksimal 500 karakter';
    return null;
  }
}