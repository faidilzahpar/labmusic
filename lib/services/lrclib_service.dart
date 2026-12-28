import 'package:dio/dio.dart';
import '../config/api_config.dart';

class LrclibResult {
  final String? syncedLyrics;
  final String? plainLyrics;
  final String? trackName;
  final String? artistName;

  const LrclibResult({
    this.syncedLyrics,
    this.plainLyrics,
    this.trackName,
    this.artistName,
  });

  bool get hasSynced => syncedLyrics != null && syncedLyrics!.trim().isNotEmpty;
  bool get hasPlain => plainLyrics != null && plainLyrics!.trim().isNotEmpty;
  bool get isEmpty => !hasSynced && !hasPlain;

  static const LrclibResult empty = LrclibResult();
}

class LrclibService {
  final Dio _dio;

  LrclibService({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: ApiConfig.lrclibBaseUrl,
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 15),
                headers: const {
                  'User-Agent':
                      'LabMusic/1.0.0 (https://github.com/faidilzahpar/labmusic-backend)',
                  'Accept': 'application/json',
                },
              ),
            );

  /// Pencarian lirik 2 tahap: exact match (/get), lalu fallback (/search).
  Future<LrclibResult> fetchLyrics({
    required String title,
    required String artist,
    String? album,
    int durationSec = 0,
  }) async {
    final cleanTitle = title.trim();
    final cleanArtist = artist.trim();
    final cleanAlbum = (album ?? '').trim();

    if (cleanTitle.isEmpty && cleanArtist.isEmpty) {
      return LrclibResult.empty;
    }

    // Tahap 1: Exact match via /get
    final exactResult = await _tryExactMatch(
      title: cleanTitle,
      artist: cleanArtist,
      album: cleanAlbum,
      durationSec: durationSec,
    );
    if (exactResult != null && !exactResult.isEmpty) {
      return exactResult;
    }

    // Tahap 2a: Fallback search terstruktur
    final structuredResult = await _trySearch({
      if (cleanTitle.isNotEmpty) 'track_name': cleanTitle,
      if (cleanArtist.isNotEmpty) 'artist_name': cleanArtist,
    });
    if (structuredResult != null && !structuredResult.isEmpty) {
      return structuredResult;
    }

    // Tahap 2b: Fallback search query bebas
    final q = [cleanTitle, cleanArtist].where((e) => e.isNotEmpty).join(' ');
    if (q.isNotEmpty) {
      final freeResult = await _trySearch({'q': q});
      if (freeResult != null && !freeResult.isEmpty) {
        return freeResult;
      }
    }

    return LrclibResult.empty;
  }

  Future<LrclibResult?> _tryExactMatch({
    required String title,
    required String artist,
    required String album,
    required int durationSec,
  }) async {
    if (title.isEmpty || artist.isEmpty) return null;

    try {
      final params = <String, dynamic>{
        'track_name': title,
        'artist_name': artist,
      };
      if (album.isNotEmpty && album.toLowerCase() != 'single') {
        params['album_name'] = album;
      }
      if (durationSec > 0) {
        params['duration'] = durationSec;
      }

      final response = await _dio.get<Map<String, dynamic>>(
        '/get',
        queryParameters: params,
      );
      final data = response.data;
      if (data == null) return null;
      return _fromMap(data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<LrclibResult?> _trySearch(Map<String, dynamic> params) async {
    if (params.isEmpty) return null;

    try {
      final response = await _dio.get<List<dynamic>>(
        '/search',
        queryParameters: params,
      );
      final list = response.data;
      if (list == null || list.isEmpty) return null;

      LrclibResult? plainFallback;
      for (final raw in list) {
        if (raw is! Map<String, dynamic>) continue;
        final item = _fromMap(raw);
        if (item.hasSynced) {
          return item;
        }
        if (plainFallback == null && item.hasPlain) {
          plainFallback = item;
        }
      }
      return plainFallback;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  LrclibResult _fromMap(Map<String, dynamic> map) {
    final synced = map['syncedLyrics']?.toString();
    final plain = map['plainLyrics']?.toString();
    return LrclibResult(
      syncedLyrics: (synced != null && synced.trim().isNotEmpty) ? synced : null,
      plainLyrics: (plain != null && plain.trim().isNotEmpty) ? plain : null,
      trackName: map['trackName']?.toString(),
      artistName: map['artistName']?.toString(),
    );
  }
}
