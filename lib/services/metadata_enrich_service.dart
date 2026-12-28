import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../utils/file_picker_helper.dart';

class EnrichCandidate {
  final String source; // 'iTunes' | 'Deezer' | 'MusicBrainz'
  final String title;
  final String artist;
  final String album;
  final String genre;
  final int? releaseYear;
  final String? coverUrl;
  final int durationSec;
  final String? deezerAlbumId;
  final String? musicBrainzReleaseId;

  const EnrichCandidate({
    required this.source,
    required this.title,
    required this.artist,
    required this.album,
    required this.genre,
    this.releaseYear,
    this.coverUrl,
    this.durationSec = 0,
    this.deezerAlbumId,
    this.musicBrainzReleaseId,
  });

  EnrichCandidate copyWith({
    String? source,
    String? title,
    String? artist,
    String? album,
    String? genre,
    int? releaseYear,
    String? coverUrl,
    int? durationSec,
  }) {
    return EnrichCandidate(
      source: source ?? this.source,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      genre: genre ?? this.genre,
      releaseYear: releaseYear ?? this.releaseYear,
      coverUrl: coverUrl ?? this.coverUrl,
      durationSec: durationSec ?? this.durationSec,
      deezerAlbumId: deezerAlbumId,
      musicBrainzReleaseId: musicBrainzReleaseId,
    );
  }
}

class DownloadedCover {
  final Uint8List bytes;
  final String mimeType;
  final String fileName;

  const DownloadedCover({
    required this.bytes,
    required this.mimeType,
    required this.fileName,
  });
}

/// Service multi-sumber publik gratis tanpa API key:
/// - iTunes Search API (global & cover HD 600x600)
/// - Deezer Public API (Indonesia/Asia/global & cover HD)
/// - MusicBrainz + Cover Art Archive (Jepang/idol/indie/rilis fisik)
class MetadataEnrichService {
  static const String _userAgent =
      'LabMusic/1.0.0 (https://github.com/faidilzahpar/labmusic-backend)';

  final Dio _dio;

  MetadataEnrichService({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 12),
                receiveTimeout: const Duration(seconds: 12),
                headers: const {
                  'Accept': 'application/json',
                  'User-Agent': _userAgent,
                },
              ),
            );

  /// Membersihkan judul dari subjudul, kurung, atau embel-embel feat.
  static String cleanQueryTitle(String raw) {
    var s = raw.trim();
    // Hapus isi kurung (...) dan [...]
    s = s.replaceAll(RegExp(r'\s*[\(\[][^\)\]]*[\)\]]'), ' ');
    // Hapus bagian setelah " - " / " – " / " — " / " | "
    final splitMatch = RegExp(r'\s+[-–—|]\s+').firstMatch(s);
    if (splitMatch != null && splitMatch.start >= 3) {
      s = s.substring(0, splitMatch.start);
    }
    // Hapus embel-embel feat./ft.
    s = s.replaceAll(
      RegExp(r'\s+(feat\.?|ft\.?|featuring)\s+.*$', caseSensitive: false),
      '',
    );
    return s.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Mencari kandidat dari iTunes, Deezer, dan MusicBrainz secara paralel.
  /// Jika query utama tidak menghasilkan hasil, otomatis fallback ke judul bersih.
  Future<List<EnrichCandidate>> searchCandidates({
    required String title,
    String? artist,
    int limitPerSource = 5,
  }) async {
    final cleanTitle = title.trim();
    final cleanArtist = (artist ?? '').trim();
    final fullTerm =
        [cleanTitle, cleanArtist].where((s) => s.isNotEmpty).join(' ');
    if (fullTerm.isEmpty) return const [];

    var results = await _searchAllSources(
      term: fullTerm,
      title: cleanTitle,
      artist: cleanArtist,
      limit: limitPerSource,
    );

    if (results.isEmpty) {
      final simplifiedTitle = cleanQueryTitle(cleanTitle);
      final simplifiedTerm =
          [simplifiedTitle, cleanArtist].where((s) => s.isNotEmpty).join(' ');
      if (simplifiedTerm.isNotEmpty &&
          simplifiedTerm.toLowerCase() != fullTerm.toLowerCase()) {
        results = await _searchAllSources(
          term: simplifiedTerm,
          title: simplifiedTitle,
          artist: cleanArtist,
          limit: limitPerSource,
        );
      }
    }

    return results;
  }

  /// Pencarian manual menggunakan string query bebas dari user.
  Future<List<EnrichCandidate>> searchByTerm(
    String term, {
    int limitPerSource = 5,
  }) async {
    final clean = term.trim();
    if (clean.isEmpty) return const [];
    return _searchAllSources(
      term: clean,
      title: clean,
      artist: '',
      limit: limitPerSource,
    );
  }

  Future<List<EnrichCandidate>> _searchAllSources({
    required String term,
    required String title,
    required String artist,
    required int limit,
  }) async {
    final futures = await Future.wait<List<EnrichCandidate>>([
      _searchItunes(term, limit),
      _searchDeezer(term, limit),
      _searchMusicBrainz(title: title, artist: artist, rawTerm: term, limit: limit),
    ]);

    final merged = <EnrichCandidate>[];
    final seen = <String>{};

    // Urutan interleave ringan supaya semua sumber terlihat di atas
    final maxLen = futures
        .map((list) => list.length)
        .fold<int>(0, (prev, len) => len > prev ? len : prev);
    for (int i = 0; i < maxLen; i++) {
      for (final list in futures) {
        if (i >= list.length) continue;
        final c = list[i];
        final key =
            '${c.source}|${c.title.toLowerCase()}|${c.artist.toLowerCase()}|${c.album.toLowerCase()}';
        if (seen.add(key)) {
          merged.add(c);
        }
      }
    }
    return merged;
  }

  Future<List<EnrichCandidate>> _searchItunes(String term, int limit) async {
    try {
      // iTunes Search API kadang mengirim Content-Type: text/javascript
      final response = await _dio.get<String>(
        'https://itunes.apple.com/search',
        queryParameters: {
          'term': term,
          'entity': 'song',
          'media': 'music',
          'limit': limit,
        },
        options: Options(responseType: ResponseType.plain),
      );

      final body = response.data;
      if (body == null || body.trim().isEmpty) return const [];

      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return const [];
      final results = decoded['results'];
      if (results is! List) return const [];

      final maxYear = DateTime.now().year + 1;
      final candidates = <EnrichCandidate>[];

      for (final raw in results) {
        if (raw is! Map<String, dynamic>) continue;
        final trackName = (raw['trackName'] ?? '').toString().trim();
        final artistName = (raw['artistName'] ?? '').toString().trim();
        if (trackName.isEmpty && artistName.isEmpty) continue;

        final collectionName = (raw['collectionName'] ?? '').toString().trim();
        final genreName = (raw['primaryGenreName'] ?? '').toString().trim();

        int? year;
        final releaseDateStr = raw['releaseDate']?.toString();
        if (releaseDateStr != null && releaseDateStr.length >= 4) {
          final parsed = DateTime.tryParse(releaseDateStr)?.year ??
              int.tryParse(releaseDateStr.substring(0, 4));
          if (parsed != null && parsed >= 1900 && parsed <= maxYear) {
            year = parsed;
          }
        }

        String? hdCoverUrl;
        final art100 = raw['artworkUrl100']?.toString().trim();
        if (art100 != null && art100.isNotEmpty) {
          hdCoverUrl = art100
              .replaceAll('100x100bb', '600x600bb')
              .replaceAll('100x100', '600x600');
        }

        final durationMs = (raw['trackTimeMillis'] as num?)?.toInt() ?? 0;

        candidates.add(
          EnrichCandidate(
            source: 'iTunes',
            title: trackName,
            artist: artistName,
            album: collectionName,
            genre: genreName,
            releaseYear: year,
            coverUrl: hdCoverUrl,
            durationSec: durationMs > 0 ? (durationMs / 1000).round() : 0,
          ),
        );
      }

      return candidates;
    } catch (_) {
      return const [];
    }
  }

  Future<List<EnrichCandidate>> _searchDeezer(String term, int limit) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        'https://api.deezer.com/search',
        queryParameters: {'q': term, 'limit': limit},
      );
      final data = response.data?['data'];
      if (data is! List) return const [];

      final candidates = <EnrichCandidate>[];
      for (final raw in data) {
        if (raw is! Map<String, dynamic>) continue;
        final trackName = (raw['title'] ?? '').toString().trim();
        final artistMap = raw['artist'] as Map<String, dynamic>?;
        final albumMap = raw['album'] as Map<String, dynamic>?;
        final artistName = (artistMap?['name'] ?? '').toString().trim();
        if (trackName.isEmpty && artistName.isEmpty) continue;

        final albumName = (albumMap?['title'] ?? '').toString().trim();
        final albumId = albumMap?['id']?.toString();
        final coverUrl = (albumMap?['cover_xl'] ??
                albumMap?['cover_big'] ??
                albumMap?['cover_medium'])
            ?.toString()
            .trim();
        final durationSec = (raw['duration'] as num?)?.toInt() ?? 0;

        candidates.add(
          EnrichCandidate(
            source: 'Deezer',
            title: trackName,
            artist: artistName,
            album: albumName,
            genre: '',
            coverUrl:
                (coverUrl != null && coverUrl.isNotEmpty) ? coverUrl : null,
            durationSec: durationSec,
            deezerAlbumId: albumId,
          ),
        );
      }
      return candidates;
    } catch (_) {
      return const [];
    }
  }

  Future<List<EnrichCandidate>> _searchMusicBrainz({
    required String title,
    required String artist,
    required String rawTerm,
    required int limit,
  }) async {
    try {
      final String luceneQuery;
      if (title.isNotEmpty && artist.isNotEmpty) {
        final escapedTitle = title.replaceAll('"', '\\"');
        final escapedArtist = artist.replaceAll('"', '\\"');
        luceneQuery = 'recording:"$escapedTitle" AND artist:"$escapedArtist"';
      } else {
        luceneQuery = rawTerm;
      }

      final response = await _dio.get<Map<String, dynamic>>(
        'https://musicbrainz.org/ws/2/recording',
        queryParameters: {
          'query': luceneQuery,
          'fmt': 'json',
          'limit': limit,
        },
        options: Options(headers: const {'User-Agent': _userAgent}),
      );

      final recordings = response.data?['recordings'];
      if (recordings is! List) return const [];

      final maxYear = DateTime.now().year + 1;
      final candidates = <EnrichCandidate>[];

      for (final raw in recordings) {
        if (raw is! Map<String, dynamic>) continue;
        final trackName = (raw['title'] ?? '').toString().trim();

        String artistName = '';
        final credits = raw['artist-credit'];
        if (credits is List && credits.isNotEmpty) {
          final parts = <String>[];
          for (final credit in credits) {
            if (credit is Map<String, dynamic>) {
              final name = (credit['name'] ?? '').toString();
              final join = (credit['joinphrase'] ?? '').toString();
              parts.add('$name$join');
            }
          }
          artistName = parts.join('').trim();
        }
        if (trackName.isEmpty && artistName.isEmpty) continue;

        String albumName = '';
        int? year;
        String? releaseId;
        final releases = raw['releases'];
        if (releases is List && releases.isNotEmpty) {
          final firstRel = releases.first;
          if (firstRel is Map<String, dynamic>) {
            albumName = (firstRel['title'] ?? '').toString().trim();
            releaseId = firstRel['id']?.toString();
            final dateStr = firstRel['date']?.toString();
            if (dateStr != null && dateStr.length >= 4) {
              final parsed = int.tryParse(dateStr.substring(0, 4));
              if (parsed != null && parsed >= 1900 && parsed <= maxYear) {
                year = parsed;
              }
            }
          }
        }
        if (year == null) {
          final firstRelease = raw['first-release-date']?.toString();
          if (firstRelease != null && firstRelease.length >= 4) {
            final parsed = int.tryParse(firstRelease.substring(0, 4));
            if (parsed != null && parsed >= 1900 && parsed <= maxYear) {
              year = parsed;
            }
          }
        }

        String genreName = '';
        final tags = raw['tags'];
        if (tags is List && tags.isNotEmpty) {
          final firstTag = tags.first;
          if (firstTag is Map<String, dynamic>) {
            final rawGenre = (firstTag['name'] ?? '').toString().trim();
            if (rawGenre.isNotEmpty) {
              genreName = rawGenre
                  .split(' ')
                  .where((w) => w.isNotEmpty)
                  .map((w) => w[0].toUpperCase() + w.substring(1))
                  .join(' ');
            }
          }
        }

        final lengthMs = (raw['length'] as num?)?.toInt() ?? 0;
        final coverUrl = (releaseId != null && releaseId.isNotEmpty)
            ? 'https://coverartarchive.org/release/$releaseId/front-500'
            : null;

        candidates.add(
          EnrichCandidate(
            source: 'MusicBrainz',
            title: trackName,
            artist: artistName,
            album: albumName,
            genre: genreName,
            releaseYear: year,
            coverUrl: coverUrl,
            durationSec: lengthMs > 0 ? (lengthMs / 1000).round() : 0,
            musicBrainzReleaseId: releaseId,
          ),
        );
      }

      return candidates;
    } catch (_) {
      return const [];
    }
  }

  /// Lengkapi detail kandidat terpilih:
  /// - Deezer: ambil `genre` & `releaseYear` dari `/album/{id}`.
  /// - MusicBrainz: cek apakah Cover Art Archive tersedia (null jika 404).
  Future<EnrichCandidate> hydrateCandidate(EnrichCandidate candidate) async {
    if (candidate.source == 'Deezer' &&
        candidate.deezerAlbumId != null &&
        candidate.deezerAlbumId!.isNotEmpty) {
      try {
        final response = await _dio.get<Map<String, dynamic>>(
          'https://api.deezer.com/album/${candidate.deezerAlbumId}',
        );
        final data = response.data;
        if (data != null) {
          String genre = candidate.genre;
          final genres = (data['genres'] as Map<String, dynamic>?)?['data'];
          if (genres is List && genres.isNotEmpty) {
            final first = genres.first;
            if (first is Map<String, dynamic>) {
              final gName = (first['name'] ?? '').toString().trim();
              if (gName.isNotEmpty) genre = gName;
            }
          }

          int? year = candidate.releaseYear;
          final dateStr = data['release_date']?.toString();
          if (year == null && dateStr != null && dateStr.length >= 4) {
            final parsed = int.tryParse(dateStr.substring(0, 4));
            if (parsed != null &&
                parsed >= 1900 &&
                parsed <= DateTime.now().year + 1) {
              year = parsed;
            }
          }

          return candidate.copyWith(genre: genre, releaseYear: year);
        }
      } catch (_) {
        // Biarkan kandidat apa adanya bila detail album gagal dimuat
      }
    }
    return candidate;
  }

  Future<DownloadedCover?> downloadCoverBytes(String url) async {
    try {
      final response = await _dio.get<List<int>>(
        url,
        options: Options(
          responseType: ResponseType.bytes,
          followRedirects: true,
        ),
      );
      final rawBytes = response.data;
      if (rawBytes == null || rawBytes.isEmpty) return null;
      if (rawBytes.length > FilePickerHelper.maxCoverBytes) return null;

      final bytes = Uint8List.fromList(rawBytes);
      final lowerUrl = url.toLowerCase();
      final contentType =
          (response.headers.value('content-type') ?? '').toLowerCase();

      String ext = 'jpg';
      String mime = 'image/jpeg';
      if (contentType.contains('png') || lowerUrl.endsWith('.png')) {
        ext = 'png';
        mime = 'image/png';
      } else if (contentType.contains('webp') || lowerUrl.endsWith('.webp')) {
        ext = 'webp';
        mime = 'image/webp';
      }

      return DownloadedCover(
        bytes: bytes,
        mimeType: mime,
        fileName: 'enriched_cover.$ext',
      );
    } catch (_) {
      return null;
    }
  }
}
