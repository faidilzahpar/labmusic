import 'package:flutter_test/flutter_test.dart';
import 'package:labmusic/models/playlist_model.dart';
import 'package:labmusic/models/track_model.dart';

void main() {
  group('Models JSON parsing', () {
    test('TrackModel.fromJson parses full TrackDetail payload', () {
      final track = TrackModel.fromJson({
        'id': 'trk-1',
        'uploader_id': 'usr-1',
        'uploader': {'id': 'usr-1', 'name': 'Demo User'},
        'is_owner': true,
        'title': 'Janji Setia',
        'artist': 'Tiara Andini',
        'album': 'Single',
        'genre': 'Pop',
        'release_year': 2022,
        'audio_url': 'https://example.com/audio.flac',
        'cover_url': 'https://example.com/cover.jpg',
        'codec': 'FLAC',
        'bitrate': 1411,
        'sample_rate': 44100,
        'duration_sec': 240,
        'file_size': 25000000,
        'has_lyrics': true,
        'lyrics_synced': '[00:05.00] Hello',
        'lyrics_plain': 'Hello',
        'created_at': '2026-12-27T10:00:00Z',
      });

      expect(track.id, 'trk-1');
      expect(track.uploader.name, 'Demo User');
      expect(track.isOwner, isTrue);
      expect(track.codec, 'FLAC');
      expect(track.sampleRate, 44100);
      expect(track.lyricsSynced, '[00:05.00] Hello');
      expect(track.createdAt, isNotNull);
    });

    test('PaginationMeta.fromJson parses pagination flags', () {
      final meta = PaginationMeta.fromJson({
        'page': 2,
        'limit': 20,
        'total_items': 45,
        'total_pages': 3,
        'has_next': true,
        'has_prev': true,
      });

      expect(meta.page, 2);
      expect(meta.totalItems, 45);
      expect(meta.totalPages, 3);
      expect(meta.hasNext, isTrue);
      expect(meta.hasPrev, isTrue);
    });

    test('PlaylistModel and PlaylistDetailModel parse nested tracks', () {
      final detail = PlaylistDetailModel.fromJson({
        'id': 'pl-1',
        'user_id': 'usr-1',
        'name': 'Santai Malam',
        'description': 'Koleksi lagu tenang',
        'cover_url': null,
        'cover_color': '#FF5500',
        'track_count': 1,
        'tracks': [
          {
            'playlist_track_id': 'pt-1',
            'position': 1,
            'added_at': '2026-12-28T08:00:00Z',
            'track': {
              'id': 'trk-2',
              'uploader_id': 'usr-1',
              'title': 'Terhebat',
              'artist': 'Coboy Junior',
              'album': 'Single',
              'genre': 'Pop',
              'release_year': 2013,
              'audio_url': 'https://example.com/2.mp3',
              'codec': 'MP3',
              'bitrate': 320,
              'sample_rate': 44100,
              'duration_sec': 210,
              'file_size': 8000000,
              'has_lyrics': false,
            },
          },
        ],
      });

      expect(detail.id, 'pl-1');
      expect(detail.tracks.length, 1);
      expect(detail.tracks.first.position, 1);
      expect(detail.tracks.first.track.title, 'Terhebat');

      final summary = detail.toPlaylistModel();
      expect(summary.name, 'Santai Malam');
      expect(summary.coverColor, '#FF5500');
    });
  });
}
