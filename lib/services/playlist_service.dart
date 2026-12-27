import 'package:dio/dio.dart';
import '../models/playlist_model.dart';
import 'api_exception.dart';

class PlaylistService {
  final Dio _dio;

  const PlaylistService(this._dio);

  Future<List<PlaylistModel>> getPlaylists() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/playlists');
      final rawList = (response.data?['data'] as List<dynamic>?) ?? [];
      return rawList
          .map((e) => PlaylistModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<PlaylistDetailModel> getPlaylistDetail(String id) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/playlists/$id');
      final data = response.data?['data'] as Map<String, dynamic>;
      return PlaylistDetailModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<PlaylistModel> createPlaylist({
    required String name,
    required String description,
    required String coverColor,
    String? coverPath,
    String? coverFileName,
  }) async {
    try {
      final hasCover = coverPath != null && coverPath.isNotEmpty;
      final dynamic payload;

      if (hasCover) {
        payload = FormData.fromMap({
          'name': name.trim(),
          'description': description.trim(),
          'cover_color': coverColor.trim().toUpperCase(),
          'cover': await MultipartFile.fromFile(
            coverPath,
            filename: coverFileName ?? 'cover.jpg',
          ),
        });
      } else {
        payload = {
          'name': name.trim(),
          'description': description.trim(),
          'cover_color': coverColor.trim().toUpperCase(),
        };
      }

      final response = await _dio.post<Map<String, dynamic>>(
        '/playlists',
        data: payload,
      );
      final data = response.data?['data'] as Map<String, dynamic>;
      return PlaylistModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<PlaylistModel> updatePlaylist({
    required String id,
    required String name,
    required String description,
    required String coverColor,
    String? coverPath,
    String? coverFileName,
    bool removeCover = false,
  }) async {
    try {
      final hasNewCover = coverPath != null && coverPath.isNotEmpty;
      final dynamic payload;

      if (hasNewCover) {
        payload = FormData.fromMap({
          'name': name.trim(),
          'description': description.trim(),
          'cover_color': coverColor.trim().toUpperCase(),
          'cover': await MultipartFile.fromFile(
            coverPath,
            filename: coverFileName ?? 'cover.jpg',
          ),
        });
      } else {
        payload = {
          'name': name.trim(),
          'description': description.trim(),
          'cover_color': coverColor.trim().toUpperCase(),
          'remove_cover': removeCover,
        };
      }

      final response = await _dio.put<Map<String, dynamic>>(
        '/playlists/$id',
        data: payload,
      );
      final data = response.data?['data'] as Map<String, dynamic>;
      return PlaylistModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> deletePlaylist(String id) async {
    try {
      await _dio.delete<Map<String, dynamic>>('/playlists/$id');
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> addTrackToPlaylist({
    required String playlistId,
    required String trackId,
  }) async {
    try {
      await _dio.post<Map<String, dynamic>>(
        '/playlists/$playlistId/tracks',
        data: {'track_id': trackId},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> removeTrackFromPlaylist({
    required String playlistId,
    required String trackId,
  }) async {
    try {
      await _dio.delete<Map<String, dynamic>>(
        '/playlists/$playlistId/tracks/$trackId',
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}