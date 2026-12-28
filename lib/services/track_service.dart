import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../models/track_model.dart';
import 'api_exception.dart';

class TrackService {
  final Dio _dio;

  const TrackService(this._dio);

  Future<PaginatedTracksResult> getTracks({
    String? search,
    String? genre,
    bool mine = false,
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final params = <String, dynamic>{'page': page, 'limit': limit};
      if (mine) params['mine'] = true;
      if (search != null && search.trim().isNotEmpty) {
        params['search'] = search.trim();
      }
      if (genre != null && genre.trim().isNotEmpty && genre != 'Semua') {
        params['genre'] = genre.trim();
      }

      final response = await _dio.get<Map<String, dynamic>>(
        '/tracks',
        queryParameters: params,
      );

      final rawList = (response.data?['data'] as List<dynamic>?) ?? [];
      final tracks = rawList
          .map((e) => TrackModel.fromJson(e as Map<String, dynamic>))
          .toList();

      final rawMeta = response.data?['meta'];
      final meta = rawMeta is Map<String, dynamic>
          ? PaginationMeta.fromJson(rawMeta)
          : const PaginationMeta();

      return PaginatedTracksResult(tracks: tracks, meta: meta);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<TrackModel> getTrackById(String id) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/tracks/$id');
      final data = response.data?['data'] as Map<String, dynamic>;
      return TrackModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<TrackModel> createTrack({
    required String audioPath,
    required String audioFileName,
    String? coverPath,
    Uint8List? coverBytes,
    String? coverFileName,
    String? coverMimeType,
    required String title,
    required String artist,
    required String album,
    required String genre,
    required int releaseYear,
    required String codec,
    required int bitrate,
    required int sampleRate,
    required int durationSec,
    String? lyricsSynced,
    String? lyricsPlain,
    ProgressCallback? onSendProgress,
  }) async {
    try {
      final map = <String, dynamic>{
        'audio': await MultipartFile.fromFile(
          audioPath,
          filename: audioFileName,
        ),
        'title': title.trim(),
        'artist': artist.trim(),
        'album': album.trim().isEmpty ? 'Single' : album.trim(),
        'genre': genre.trim(),
        'release_year': releaseYear.toString(),
        'codec': codec.trim().toUpperCase(),
        'bitrate': bitrate.toString(),
        'sample_rate': sampleRate.toString(),
        'duration_sec': durationSec.toString(),
      };

      if (lyricsSynced != null && lyricsSynced.trim().isNotEmpty) {
        map['lyrics_synced'] = lyricsSynced.trim();
      }
      if (lyricsPlain != null && lyricsPlain.trim().isNotEmpty) {
        map['lyrics_plain'] = lyricsPlain.trim();
      }

      if (coverPath != null && coverPath.isNotEmpty) {
        map['cover'] = await MultipartFile.fromFile(
          coverPath,
          filename: coverFileName ?? 'cover.jpg',
        );
      } else if (coverBytes != null && coverBytes.isNotEmpty) {
        map['cover'] = MultipartFile.fromBytes(
          coverBytes,
          filename: coverFileName ?? 'cover.jpg',
          contentType: coverMimeType != null
              ? DioMediaType.parse(coverMimeType)
              : MultipartFile.lookupMediaType(coverFileName ?? 'cover.jpg'),
        );
      }

      final formData = FormData.fromMap(map);
      final response = await _dio.post<Map<String, dynamic>>(
        '/tracks',
        data: formData,
        onSendProgress: onSendProgress,
      );

      final data = response.data?['data'] as Map<String, dynamic>;
      return TrackModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<TrackModel> updateTrack({
    required String id,
    required String title,
    required String artist,
    required String album,
    required String genre,
    required int releaseYear,
    String? coverPath,
    Uint8List? coverBytes,
    String? coverFileName,
    String? coverMimeType,
    bool removeCover = false,
    String? lyricsSynced,
    String? lyricsPlain,
  }) async {
    try {
      final hasNewCoverFile = coverPath != null && coverPath.isNotEmpty;
      final hasNewCoverBytes = coverBytes != null && coverBytes.isNotEmpty;
      final dynamic payload;

      if (hasNewCoverFile || hasNewCoverBytes) {
        final map = <String, dynamic>{
          'title': title.trim(),
          'artist': artist.trim(),
          'album': album.trim().isEmpty ? 'Single' : album.trim(),
          'genre': genre.trim(),
          'release_year': releaseYear.toString(),
          'cover': hasNewCoverFile
              ? await MultipartFile.fromFile(
                  coverPath,
                  filename: coverFileName ?? 'cover.jpg',
                )
              : MultipartFile.fromBytes(
                  coverBytes!,
                  filename: coverFileName ?? 'cover.jpg',
                  contentType: coverMimeType != null
                      ? DioMediaType.parse(coverMimeType)
                      : MultipartFile.lookupMediaType(
                          coverFileName ?? 'cover.jpg',
                        ),
                ),
        };
        if (lyricsSynced != null) map['lyrics_synced'] = lyricsSynced;
        if (lyricsPlain != null) map['lyrics_plain'] = lyricsPlain;
        payload = FormData.fromMap(map);
      } else {
        final map = <String, dynamic>{
          'title': title.trim(),
          'artist': artist.trim(),
          'album': album.trim().isEmpty ? 'Single' : album.trim(),
          'genre': genre.trim(),
          'release_year': releaseYear,
          'remove_cover': removeCover,
        };
        if (lyricsSynced != null) map['lyrics_synced'] = lyricsSynced;
        if (lyricsPlain != null) map['lyrics_plain'] = lyricsPlain;
        payload = map;
      }

      final response = await _dio.put<Map<String, dynamic>>(
        '/tracks/$id',
        data: payload,
      );

      final data = response.data?['data'] as Map<String, dynamic>;
      return TrackModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> deleteTrack(String id) async {
    try {
      await _dio.delete<Map<String, dynamic>>('/tracks/$id');
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}
