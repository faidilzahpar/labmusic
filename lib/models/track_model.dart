class UploaderModel {
  final String id;
  final String name;

  const UploaderModel({required this.id, required this.name});

  factory UploaderModel.fromJson(Map<String, dynamic> json) {
    return UploaderModel(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Unknown').toString(),
    );
  }
}

class TrackModel {
  final String id;
  final String uploaderId;
  final UploaderModel uploader;
  final bool isOwner;
  final String title;
  final String artist;
  final String album;
  final String genre;
  final int releaseYear;
  final String audioUrl;
  final String? coverUrl;
  final String codec;
  final int bitrate;
  final int sampleRate;
  final int durationSec;
  final int fileSize;
  final bool hasLyrics;
  final String? lyricsSynced;
  final String? lyricsPlain;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const TrackModel({
    required this.id,
    required this.uploaderId,
    required this.uploader,
    required this.isOwner,
    required this.title,
    required this.artist,
    required this.album,
    required this.genre,
    required this.releaseYear,
    required this.audioUrl,
    this.coverUrl,
    required this.codec,
    required this.bitrate,
    required this.sampleRate,
    required this.durationSec,
    required this.fileSize,
    required this.hasLyrics,
    this.lyricsSynced,
    this.lyricsPlain,
    this.createdAt,
    this.updatedAt,
  });

  factory TrackModel.fromJson(Map<String, dynamic> json) {
    return TrackModel(
      id: (json['id'] ?? '').toString(),
      uploaderId: (json['uploader_id'] ?? '').toString(),
      uploader: json['uploader'] is Map<String, dynamic>
          ? UploaderModel.fromJson(json['uploader'] as Map<String, dynamic>)
          : UploaderModel(
              id: (json['uploader_id'] ?? '').toString(),
              name: 'Unknown',
            ),
      isOwner: json['is_owner'] == true,
      title: (json['title'] ?? '').toString(),
      artist: (json['artist'] ?? '').toString(),
      album: (json['album'] ?? 'Single').toString(),
      genre: (json['genre'] ?? '').toString(),
      releaseYear: (json['release_year'] as num?)?.toInt() ?? 0,
      audioUrl: (json['audio_url'] ?? '').toString(),
      coverUrl: json['cover_url']?.toString(),
      codec: (json['codec'] ?? 'MP3').toString(),
      bitrate: (json['bitrate'] as num?)?.toInt() ?? 0,
      sampleRate: (json['sample_rate'] as num?)?.toInt() ?? 0,
      durationSec: (json['duration_sec'] as num?)?.toInt() ?? 0,
      fileSize: (json['file_size'] as num?)?.toInt() ?? 0,
      hasLyrics: json['has_lyrics'] == true,
      lyricsSynced: json['lyrics_synced']?.toString(),
      lyricsPlain: json['lyrics_plain']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())
          : null,
    );
  }
}

class PaginationMeta {
  final int page;
  final int limit;
  final int totalItems;
  final int totalPages;
  final bool hasNext;
  final bool hasPrev;

  const PaginationMeta({
    this.page = 1,
    this.limit = 20,
    this.totalItems = 0,
    this.totalPages = 0,
    this.hasNext = false,
    this.hasPrev = false,
  });

  factory PaginationMeta.fromJson(Map<String, dynamic> json) {
    return PaginationMeta(
      page: (json['page'] as num?)?.toInt() ?? 1,
      limit: (json['limit'] as num?)?.toInt() ?? 20,
      totalItems: (json['total_items'] as num?)?.toInt() ?? 0,
      totalPages: (json['total_pages'] as num?)?.toInt() ?? 0,
      hasNext: json['has_next'] == true,
      hasPrev: json['has_prev'] == true,
    );
  }
}

class PaginatedTracksResult {
  final List<TrackModel> tracks;
  final PaginationMeta meta;

  const PaginatedTracksResult({
    required this.tracks,
    required this.meta,
  });
}