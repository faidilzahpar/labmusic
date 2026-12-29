import 'dart:async';
import 'dart:io';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import '../models/track_model.dart';
import 'audio_effects_channel.dart';

class LabMusicAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  final AndroidEqualizer equalizer = AndroidEqualizer();
  final AndroidLoudnessEnhancer loudnessEnhancer = AndroidLoudnessEnhancer();

  late final AudioPlayer player;

  final _currentTrackController = StreamController<TrackModel?>.broadcast();
  final _queueTracksController = StreamController<List<TrackModel>>.broadcast();
  final _currentIndexController = StreamController<int?>.broadcast();
  final _effectsSupportController =
      StreamController<AudioEffectsSupport>.broadcast();

  StreamSubscription<PlaybackEvent>? _playbackEventSub;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<ProcessingState>? _processingStateSub;
  StreamSubscription<int?>? _currentIndexSub;
  StreamSubscription<int?>? _audioSessionSub;
  StreamSubscription<bool>? _shuffleSub;
  StreamSubscription<LoopMode>? _loopModeSub;

  List<TrackModel> _tracks = [];
  TrackModel? _currentTrack;
  AudioEffectsSupport _effectsSupport = const AudioEffectsSupport();
  int _bassBoostStrength = 0;
  int _virtualizerStrength = 0;
  bool _equalizerEnabled = false;
  int? _currentSessionId;
  int? _attachedEffectsSessionId;

  LabMusicAudioHandler() {
    if (!kIsWeb && Platform.isAndroid) {
      player = AudioPlayer(
        audioPipeline: AudioPipeline(
          androidAudioEffects: [equalizer, loudnessEnhancer],
        ),
        audioLoadConfiguration: const AudioLoadConfiguration(
          androidLoadControl: AndroidLoadControl(
            minBufferDuration: Duration(seconds: 30),
            maxBufferDuration: Duration(seconds: 60),
            bufferForPlaybackDuration: Duration(milliseconds: 2500),
            bufferForPlaybackAfterRebufferDuration: Duration(seconds: 5),
            backBufferDuration: Duration(seconds: 15),
          ),
        ),
      );
    } else {
      player = AudioPlayer();
    }

    _listenToPlayer();
  }

  TrackModel? get currentTrack => _currentTrack;
  int? get currentIndex => player.currentIndex;
  List<TrackModel> get queueTracks => List.unmodifiable(_tracks);
  AudioEffectsSupport get effectsSupport => _effectsSupport;
  int get bassBoostStrength => _bassBoostStrength;
  int get virtualizerStrength => _virtualizerStrength;
  bool get equalizerEnabled => _equalizerEnabled;

  Stream<TrackModel?> get currentTrackStream => _currentTrackController.stream;
  Stream<int?> get currentIndexStream => _currentIndexController.stream;
  Stream<List<TrackModel>> get queueTracksStream =>
      _queueTracksController.stream;
  Stream<AudioEffectsSupport> get effectsSupportStream =>
      _effectsSupportController.stream;

  void _listenToPlayer() {
    _playbackEventSub = player.playbackEventStream.listen(
      _broadcastState,
      onError: (Object error, StackTrace stackTrace) {
        // Error streaming akan ditangani oleh UI saat playQueue dipanggil
      },
    );

    // Pastikan setiap perubahan playing & processingState segera terkirim ke
    // AudioService / MediaSessionCompat (penting untuk Media Panel & Now Bar Samsung).
    _playingSub = player.playingStream.listen((_) {
      _broadcastState(player.playbackEvent);
    });

    _processingStateSub = player.processingStateStream.listen((_) {
      _broadcastState(player.playbackEvent);
    });

    _currentIndexSub = player.currentIndexStream.listen((index) {
      _currentIndexController.add(index);
      if (index != null && index >= 0 && index < _tracks.length) {
        final track = _tracks[index];
        _currentTrack = track;
        _currentTrackController.add(track);
        mediaItem.add(_trackToMediaItem(track));
      } else if (_tracks.isEmpty) {
        _currentTrack = null;
        _currentTrackController.add(null);
        mediaItem.add(null);
      }
      _broadcastState(player.playbackEvent);
    });

    _shuffleSub = player.shuffleModeEnabledStream.listen((_) {
      _broadcastState(player.playbackEvent);
    });

    _loopModeSub = player.loopModeStream.listen((_) {
      _broadcastState(player.playbackEvent);
    });

    if (!kIsWeb && Platform.isAndroid) {
      _audioSessionSub = player.androidAudioSessionIdStream.listen((sessionId) {
        if (sessionId != null && sessionId > 0) {
          _currentSessionId = sessionId;
          // Lazy-attach: hanya buat BassBoost/Virtualizer jika Equalizer sedang aktif
          // agar menghindari beban HAL & bunyi pop/click saat playback normal.
          if (_equalizerEnabled && _attachedEffectsSessionId != sessionId) {
            _attachNativeEffects(sessionId);
          }
        }
      });
    }
  }

  Future<void> _attachNativeEffects(int sessionId) async {
    if (_attachedEffectsSessionId == sessionId) return;
    final support = await AudioEffectsChannel.initEffects(sessionId);
    _attachedEffectsSessionId = sessionId;
    _effectsSupport = support;
    _effectsSupportController.add(support);

    if (_equalizerEnabled) {
      if (support.bassBoostSupported && _bassBoostStrength > 0) {
        await AudioEffectsChannel.setBassBoost(_bassBoostStrength);
      }
      if (support.virtualizerSupported && _virtualizerStrength > 0) {
        await AudioEffectsChannel.setVirtualizer(_virtualizerStrength);
      }
    }
  }

  void _broadcastState(PlaybackEvent event) {
    final playing = player.playing;
    final processingState = switch (player.processingState) {
      ProcessingState.idle => AudioProcessingState.idle,
      ProcessingState.loading => AudioProcessingState.loading,
      ProcessingState.buffering => AudioProcessingState.buffering,
      ProcessingState.ready => AudioProcessingState.ready,
      ProcessingState.completed => AudioProcessingState.completed,
    };

    final shuffleEnabled = player.shuffleModeEnabled;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.custom(
            androidIcon: shuffleEnabled
                ? 'drawable/ic_notif_shuffle_on'
                : 'drawable/ic_notif_shuffle_off',
            label: shuffleEnabled ? 'Acak Aktif' : 'Acak Nonaktif',
            name: 'toggle_shuffle',
          ),
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.custom(
            androidIcon: 'drawable/ic_notif_close',
            label: 'Hentikan',
            name: 'stop_playback',
          ),
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [1, 2, 3],
        processingState: processingState,
        playing: playing,
        updatePosition: player.position,
        bufferedPosition: player.bufferedPosition,
        speed: player.speed,
        queueIndex: event.currentIndex,
        repeatMode: switch (player.loopMode) {
          LoopMode.off => AudioServiceRepeatMode.none,
          LoopMode.all => AudioServiceRepeatMode.all,
          LoopMode.one => AudioServiceRepeatMode.one,
        },
        shuffleMode: player.shuffleModeEnabled
            ? AudioServiceShuffleMode.all
            : AudioServiceShuffleMode.none,
      ),
    );
  }

  MediaItem _trackToMediaItem(TrackModel track) {
    return MediaItem(
      id: track.id,
      title: track.title,
      artist: track.artist,
      album: track.album,
      duration: track.durationSec > 0
          ? Duration(seconds: track.durationSec)
          : null,
      artUri: (track.coverUrl != null && track.coverUrl!.trim().isNotEmpty)
          ? Uri.tryParse(track.coverUrl!)
          : null,
    );
  }

  Future<void> playQueue(List<TrackModel> tracks, int initialIndex) async {
    if (tracks.isEmpty) return;

    final safeIndex = initialIndex.clamp(0, tracks.length - 1);
    _tracks = List<TrackModel>.from(tracks);
    _queueTracksController.add(queueTracks);

    final mediaItems = _tracks.map(_trackToMediaItem).toList();
    queue.add(mediaItems);

    _currentTrack = _tracks[safeIndex];
    _currentTrackController.add(_currentTrack);
    _currentIndexController.add(safeIndex);
    mediaItem.add(mediaItems[safeIndex]);

    final sources = _tracks.map((track) {
      return AudioSource.uri(
        Uri.parse(track.audioUrl),
        tag: _trackToMediaItem(track),
      );
    }).toList();

    // Redam sejenak sebelum mengganti source saat lagu sedang berbunyi untuk mencegah DC-offset pop
    final wasPlaying = player.playing;
    if (wasPlaying) {
      await player.setVolume(0.0);
      await player.pause();
    }

    try {
      await player.setAudioSources(
        sources,
        initialIndex: safeIndex,
        initialPosition: Duration.zero,
      );
      await player.setVolume(1.0);
      await player.play();
    } catch (e) {
      await player.setVolume(1.0);
      rethrow;
    }
  }

  /// Tambahkan lagu ke bagian akhir antrian (atau putar langsung jika kosong).
  Future<void> addToQueue(TrackModel track) async {
    if (_tracks.isEmpty || _currentTrack == null) {
      await playQueue([track], 0);
      return;
    }

    final item = _trackToMediaItem(track);
    final source = AudioSource.uri(Uri.parse(track.audioUrl), tag: item);
    _tracks = [..._tracks, track];
    await player.addAudioSource(source);
    _queueTracksController.add(queueTracks);
    queue.add(_tracks.map(_trackToMediaItem).toList());
  }

  /// Sisipkan lagu tepat setelah lagu yang sedang diputar.
  Future<void> playNext(TrackModel track) async {
    if (_tracks.isEmpty || _currentTrack == null) {
      await playQueue([track], 0);
      return;
    }

    final currentIdx = (player.currentIndex ?? 0).clamp(0, _tracks.length - 1);
    final insertIdx = (currentIdx + 1).clamp(0, _tracks.length);

    final item = _trackToMediaItem(track);
    final source = AudioSource.uri(Uri.parse(track.audioUrl), tag: item);

    final nextTracks = List<TrackModel>.from(_tracks)..insert(insertIdx, track);
    _tracks = nextTracks;
    await player.insertAudioSource(insertIdx, source);
    _queueTracksController.add(queueTracks);
    queue.add(_tracks.map(_trackToMediaItem).toList());
  }

  /// Hapus satu item antrian berdasarkan indeksnya.
  @override
  Future<void> removeQueueItemAt(int index) async {
    if (index < 0 || index >= _tracks.length) return;
    if (_tracks.length == 1) {
      await stop();
      return;
    }

    final nextTracks = List<TrackModel>.from(_tracks)..removeAt(index);
    _tracks = nextTracks;
    await player.removeAudioSourceAt(index);
    _queueTracksController.add(queueTracks);
    queue.add(_tracks.map(_trackToMediaItem).toList());
    final newIdx = player.currentIndex;
    _currentIndexController.add(newIdx);
    if (newIdx != null && newIdx >= 0 && newIdx < _tracks.length) {
      _currentTrack = _tracks[newIdx];
      _currentTrackController.add(_currentTrack);
      mediaItem.add(_trackToMediaItem(_currentTrack!));
    }
  }

  /// Pindahkan urutan lagu di dalam antrian (untuk drag & drop).
  Future<void> moveQueueItem(int oldIndex, int newIndex) async {
    if (oldIndex < 0 || oldIndex >= _tracks.length) return;
    var targetIndex = newIndex;
    if (targetIndex > oldIndex) {
      targetIndex -= 1;
    }
    targetIndex = targetIndex.clamp(0, _tracks.length - 1);
    if (oldIndex == targetIndex) return;

    final nextTracks = List<TrackModel>.from(_tracks);
    final moved = nextTracks.removeAt(oldIndex);
    nextTracks.insert(targetIndex, moved);
    _tracks = nextTracks;

    await player.moveAudioSource(oldIndex, targetIndex);
    _queueTracksController.add(queueTracks);
    queue.add(_tracks.map(_trackToMediaItem).toList());
    _currentIndexController.add(player.currentIndex);
  }

  /// Kosongkan seluruh antrian dan hentikan pemutaran.
  Future<void> clearQueue() => stop();

  /// Sinkronisasi metadata track di antrean & notifikasi jika track baru diedit.
  void updateTrackMetadata(TrackModel updated) {
    bool changed = false;
    final nextTracks = List<TrackModel>.from(_tracks);
    for (int i = 0; i < nextTracks.length; i++) {
      if (nextTracks[i].id == updated.id) {
        nextTracks[i] = updated;
        changed = true;
      }
    }
    if (!changed) return;

    _tracks = nextTracks;
    _queueTracksController.add(queueTracks);
    queue.add(_tracks.map(_trackToMediaItem).toList());

    if (_currentTrack?.id == updated.id) {
      _currentTrack = updated;
      _currentTrackController.add(updated);
      mediaItem.add(_trackToMediaItem(updated));
    }
  }

  /// Bersihkan track jika baru dihapus dari cloud.
  Future<void> removeTrackById(String trackId) async {
    if (_tracks.isEmpty) return;
    if (_currentTrack?.id == trackId && _tracks.length == 1) {
      await stop();
      return;
    }

    final idx = _tracks.indexWhere((t) => t.id == trackId);
    if (idx == -1) return;

    if (_currentTrack?.id == trackId) {
      if (player.hasNext) {
        await player.seekToNext();
      } else {
        await stop();
      }
    }
  }

  Future<void> toggleShuffle() async {
    final next = !player.shuffleModeEnabled;
    if (next) {
      await player.shuffle();
    }
    await player.setShuffleModeEnabled(next);
  }

  Future<void> cycleLoopMode() async {
    final next = switch (player.loopMode) {
      LoopMode.off => LoopMode.all,
      LoopMode.all => LoopMode.one,
      LoopMode.one => LoopMode.off,
    };
    await player.setLoopMode(next);
  }

  // --- Equalizer & Efek Audio Android ---

  Future<void> setEqualizerEnabled(bool enabled) async {
    if (_equalizerEnabled == enabled) return;
    _equalizerEnabled = enabled;
    if (!kIsWeb && Platform.isAndroid) {
      await equalizer.setEnabled(enabled);
      await loudnessEnhancer.setEnabled(enabled);
      if (enabled) {
        final sid = _currentSessionId;
        if (sid != null && sid > 0 && _attachedEffectsSessionId != sid) {
          await _attachNativeEffects(sid);
        } else if (_attachedEffectsSessionId != null) {
          await AudioEffectsChannel.setBassBoost(_bassBoostStrength);
          await AudioEffectsChannel.setVirtualizer(_virtualizerStrength);
        }
      } else if (_attachedEffectsSessionId != null) {
        await AudioEffectsChannel.setBassBoost(0);
        await AudioEffectsChannel.setVirtualizer(0);
      }
    }
  }

  Future<void> setLoudnessGainDb(double db) async {
    if (!kIsWeb && Platform.isAndroid) {
      await loudnessEnhancer.setTargetGain(db.clamp(0.0, 15.0));
    }
  }

  Future<void> setBassBoost(int strength) async {
    _bassBoostStrength = strength.clamp(0, 1000);
    if (_equalizerEnabled && !kIsWeb && Platform.isAndroid) {
      await AudioEffectsChannel.setBassBoost(_bassBoostStrength);
    }
  }

  Future<void> setVirtualizer(int strength) async {
    _virtualizerStrength = strength.clamp(0, 1000);
    if (_equalizerEnabled && !kIsWeb && Platform.isAndroid) {
      await AudioEffectsChannel.setVirtualizer(_virtualizerStrength);
    }
  }

  // --- Kontrol Media (audio_service / notifikasi / lockscreen) ---

  @override
  Future<void> play() => player.play();

  @override
  Future<void> pause() => player.pause();

  @override
  Future<void> seek(Duration position) => player.seek(position);

  @override
  Future<void> skipToNext() async {
    if (player.hasNext) {
      await player.seekToNext();
    } else if (_tracks.isNotEmpty) {
      await player.seek(Duration.zero, index: 0);
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (player.position > const Duration(seconds: 3)) {
      await player.seek(Duration.zero);
    } else if (player.hasPrevious) {
      await player.seekToPrevious();
    } else if (_tracks.isNotEmpty) {
      await player.seek(Duration.zero);
    }
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= _tracks.length) return;
    await player.seek(Duration.zero, index: index);
    await player.play();
  }

  @override
  Future<dynamic> customAction(
    String name, [
    Map<String, dynamic>? extras,
  ]) async {
    switch (name) {
      case 'toggle_shuffle':
        await toggleShuffle();
        return null;
      case 'stop_playback':
        await stop();
        return null;
      default:
        return super.customAction(name, extras);
    }
  }

  @override
  Future<void> stop() async {
    await player.stop();
    // Jangan release efek native di stop() karena player belum di-dispose
    // dan masih memegang audioSessionId yang sama (mencegah pop / efek terputus).
    _tracks = [];
    _currentTrack = null;
    _currentTrackController.add(null);
    _currentIndexController.add(null);
    _queueTracksController.add(const []);
    queue.add(const []);
    mediaItem.add(null);
    await super.stop();
  }

  @override
  Future<void> onTaskRemoved() async {
    // Jika musik sedang diputar, biarkan ForegroundService tetap hidup
    // agar pemutaran berlanjut di background & tetap tampil di Active Apps / Media Panel.
    if (player.playing) return;

    // Jika sedang dijeda/idle, bersihkan notifikasi & hentikan service
    // tanpa men-dispose player agar aman bila aplikasi dibuka kembali.
    await stop();
  }

  Future<void> disposeHandler() async {
    await stop();
    await AudioEffectsChannel.releaseEffects();
    _attachedEffectsSessionId = null;
    await _playbackEventSub?.cancel();
    await _playingSub?.cancel();
    await _processingStateSub?.cancel();
    await _currentIndexSub?.cancel();
    await _audioSessionSub?.cancel();
    await _shuffleSub?.cancel();
    await _loopModeSub?.cancel();
    await _currentTrackController.close();
    await _currentIndexController.close();
    await _queueTracksController.close();
    await _effectsSupportController.close();
    await player.dispose();
  }
}
