import 'package:flutter_test/flutter_test.dart';
import 'package:labmusic/utils/validators.dart';

void main() {
  group('Validators', () {
    test('validateName checks empty, min, max', () {
      expect(Validators.validateName(''), isNotNull);
      expect(Validators.validateName('ab'), isNotNull);
      expect(Validators.validateName('Faidil Zahpar'), isNull);
    });

    test('validateEmail validates standard email format', () {
      expect(Validators.validateEmail(''), isNotNull);
      expect(Validators.validateEmail('bukan-email'), isNotNull);
      expect(Validators.validateEmail('demo@labmusic.app'), isNull);
    });

    test('validateRegisterPassword and confirmPassword', () {
      expect(Validators.validateRegisterPassword('12345'), isNotNull);
      expect(Validators.validateRegisterPassword('password123'), isNull);
      expect(Validators.validateConfirmPassword('lain', 'password123'), isNotNull);
      expect(Validators.validateConfirmPassword('password123', 'password123'), isNull);
    });

    test('validateTrack fields and releaseYear bounds', () {
      expect(Validators.validateTrackTitle('A'), isNotNull);
      expect(Validators.validateTrackTitle('Janji Setia'), isNull);
      expect(Validators.validateTrackArtist('X'), isNotNull);
      expect(Validators.validateTrackArtist('Tiara Andini'), isNull);
      expect(Validators.validateTrackGenre(''), isNotNull);
      expect(Validators.validateTrackGenre('Pop'), isNull);
      expect(Validators.validateReleaseYear('1899'), isNotNull);
      expect(Validators.validateReleaseYear('abc'), isNotNull);
      expect(Validators.validateReleaseYear('2024'), isNull);
      expect(Validators.validateReleaseYear('${DateTime.now().year + 2}'), isNotNull);
    });

    test('validatePlaylist fields', () {
      expect(Validators.validatePlaylistName('ab'), isNotNull);
      expect(Validators.validatePlaylistName('Playlist Malam'), isNull);
      expect(Validators.validatePlaylistDescription(''), isNotNull);
      expect(Validators.validatePlaylistDescription('Lagu santai'), isNull);
    });
  });
}
