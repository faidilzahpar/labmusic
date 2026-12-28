class TeamMember {
  final String name;
  final String npm;
  final String role;
  final String program;
  final String? photoAsset;

  const TeamMember({
    required this.name,
    required this.npm,
    required this.role,
    this.program = 'D4 Teknik Informatika — ULBI',
    this.photoAsset,
  });

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty);
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}

/// Data anggota kelompok LabMusic.
/// Untuk menampilkan foto profil, simpan file di `assets/images/`,
/// daftarkan pada bagian `flutter.assets` di `pubspec.yaml`, lalu aktifkan `photoAsset`.
const List<TeamMember> kTeamMembers = [
  TeamMember(
    name: 'Faidil Zahpar',
    npm: '714240007',
    role: 'UI/UX, CRUD Tracks & Playlist, Backend API, Auth',
    photoAsset: 'assets/images/faidil_zahpar.png',
  ),
  TeamMember(
    name: 'Mohammad Isa Widianto',
    npm: '714240013',
    role: 'UI/UX, Audio Engine & Equalizer, Re-enrich Metadata',
    photoAsset: 'assets/images/mohammad_isa.jpg',
  ),
];
