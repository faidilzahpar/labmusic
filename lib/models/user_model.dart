class UserModel {
  final String id;
  final String name;
  final String email;
  final DateTime? createdAt;

  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    this.createdAt,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }
}

class UserStats {
  final int uploadedTracksCount;
  final int playlistsCount;

  const UserStats({
    this.uploadedTracksCount = 0,
    this.playlistsCount = 0,
  });

  factory UserStats.fromJson(Map<String, dynamic> json) {
    return UserStats(
      uploadedTracksCount: (json['uploaded_tracks_count'] as num?)?.toInt() ?? 0,
      playlistsCount: (json['playlists_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class UserProfileModel {
  final UserModel user;
  final UserStats stats;

  const UserProfileModel({
    required this.user,
    required this.stats,
  });

  factory UserProfileModel.fromJson(Map<String, dynamic> json) {
    return UserProfileModel(
      user: UserModel.fromJson(json),
      stats: json['stats'] is Map<String, dynamic>
          ? UserStats.fromJson(json['stats'] as Map<String, dynamic>)
          : const UserStats(),
    );
  }
}

class AuthResult {
  final String token;
  final UserModel user;

  const AuthResult({
    required this.token,
    required this.user,
  });

  factory AuthResult.fromJson(Map<String, dynamic> json) {
    return AuthResult(
      token: (json['token'] ?? '').toString(),
      user: UserModel.fromJson(json['user'] as Map<String, dynamic>),
    );
  }
}