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
      final params = <String, dynamic>{
        'page': page,
        'limit': limit,
      };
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

  Future<void> deleteTrack(String id) async {
    try {
      await _dio.delete<Map<String, dynamic>>('/tracks/$id');
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}