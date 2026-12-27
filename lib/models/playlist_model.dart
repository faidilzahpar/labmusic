import 'track_model.dart';

class PlaylistModel {
  final String id;
  final String userId;
  final String name;
  final String description;
  final String? coverUrl;
  final String coverColor;
  final int trackCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const PlaylistModel({
    required this.id,
    required this.userId,
    required this.name,
    required this.description,
    this.coverUrl,
    required this.coverColor,
    required this.trackCount,
    this.createdAt,
    this.updatedAt,
  });

  factory PlaylistModel.fromJson(Map<String, dynamic> json) {
    return PlaylistModel(
      id: (json['id'] ?? '').toString(),
      userId: (json['user_id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      coverUrl: json['cover_url']?.toString(),
      coverColor: (json['cover_color'] ?? '#FF5500').toString(),
      trackCount: (json['track_count'] as num?)?.toInt() ?? 0,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())
          : null,
    );
  }
}

class PlaylistTrackItem {
  final String playlistTrackId;
  final int position;
  final DateTime? addedAt;
  final TrackModel track;

  const PlaylistTrackItem({
    required this.playlistTrackId,
    required this.position,
    this.addedAt,
    required this.track,
  });

  factory PlaylistTrackItem.fromJson(Map<String, dynamic> json) {
    return PlaylistTrackItem(
      playlistTrackId: (json['playlist_track_id'] ?? '').toString(),
      position: (json['position'] as num?)?.toInt() ?? 0,
      addedAt: json['added_at'] != null
          ? DateTime.tryParse(json['added_at'].toString())
          : null,
      track: TrackModel.fromJson(json['track'] as Map<String, dynamic>),
    );
  }
}

class PlaylistDetailModel {
  final String id;
  final String userId;
  final String name;
  final String description;
  final String? coverUrl;
  final String coverColor;
  final int trackCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final List<PlaylistTrackItem> tracks;

  const PlaylistDetailModel({
    required this.id,
    required this.userId,
    required this.name,
    required this.description,
    this.coverUrl,
    required this.coverColor,
    required this.trackCount,
    this.createdAt,
    this.updatedAt,
    this.tracks = const [],
  });

  PlaylistModel toPlaylistModel() {
    return PlaylistModel(
      id: id,
      userId: userId,
      name: name,
      description: description,
      coverUrl: coverUrl,
      coverColor: coverColor,
      trackCount: trackCount,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  factory PlaylistDetailModel.fromJson(Map<String, dynamic> json) {
    final rawTracks = (json['tracks'] as List<dynamic>?) ?? [];
    return PlaylistDetailModel(
      id: (json['id'] ?? '').toString(),
      userId: (json['user_id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      coverUrl: json['cover_url']?.toString(),
      coverColor: (json['cover_color'] ?? '#FF5500').toString(),
      trackCount: (json['track_count'] as num?)?.toInt() ?? rawTracks.length,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())
          : null,
      tracks: rawTracks
          .map((e) => PlaylistTrackItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}