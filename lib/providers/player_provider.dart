import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/track_model.dart';
import '../services/audio_effects_channel.dart';
import '../services/audio_handler.dart';
import '../services/lrclib_service.dart';
import '../services/metadata_enrich_service.dart';

final audioHandlerProvider = Provider<LabMusicAudioHandler>((ref) {
  throw UnimplementedError('audioHandlerProvider must be overridden in main()');
});

final lrclibServiceProvider = Provider<LrclibService>((ref) {
  return LrclibService();
});

final metadataEnrichServiceProvider = Provider<MetadataEnrichService>((ref) {
  return MetadataEnrichService();
});

final currentTrackProvider = StreamProvider<TrackModel?>((ref) async* {
  final handler = ref.watch(audioHandlerProvider);
  yield handler.currentTrack;
  yield* handler.currentTrackStream;
});

final queueTracksProvider = StreamProvider<List<TrackModel>>((ref) async* {
  final handler = ref.watch(audioHandlerProvider);
  yield handler.queueTracks;
  yield* handler.queueTracksStream;
});

final currentQueueIndexProvider = StreamProvider<int?>((ref) async* {
  final handler = ref.watch(audioHandlerProvider);
  yield handler.currentIndex;
  yield* handler.currentIndexStream;
});

final positionProvider = StreamProvider<Duration>((ref) async* {
  final handler = ref.watch(audioHandlerProvider);
  yield handler.player.position;
  yield* handler.player.positionStream;
});

final bufferedPositionProvider = StreamProvider<Duration>((ref) async* {
  final handler = ref.watch(audioHandlerProvider);
  yield handler.player.bufferedPosition;
  yield* handler.player.bufferedPositionStream;
});

final durationProvider = StreamProvider<Duration?>((ref) async* {
  final handler = ref.watch(audioHandlerProvider);
  yield handler.player.duration;
  yield* handler.player.durationStream;
});

final playingProvider = StreamProvider<bool>((ref) async* {
  final handler = ref.watch(audioHandlerProvider);
  yield handler.player.playing;
  yield* handler.player.playingStream;
});

final processingStateProvider = StreamProvider<ProcessingState>((ref) async* {
  final handler = ref.watch(audioHandlerProvider);
  yield handler.player.processingState;
  yield* handler.player.processingStateStream;
});

final shuffleModeProvider = StreamProvider<bool>((ref) async* {
  final handler = ref.watch(audioHandlerProvider);
  yield handler.player.shuffleModeEnabled;
  yield* handler.player.shuffleModeEnabledStream;
});

final loopModeProvider = StreamProvider<LoopMode>((ref) async* {
  final handler = ref.watch(audioHandlerProvider);
  yield handler.player.loopMode;
  yield* handler.player.loopModeStream;
});

final effectsSupportProvider = StreamProvider<AudioEffectsSupport>((ref) async* {
  final handler = ref.watch(audioHandlerProvider);
  yield handler.effectsSupport;
  yield* handler.effectsSupportStream;
});

class EqualizerUiState {
  final bool enabled;
  final String activePreset;
  final double loudnessDb;
  final int bassBoost;
  final int virtualizer;

  const EqualizerUiState({
    this.enabled = false,
    this.activePreset = 'Normal',
    this.loudnessDb = 0.0,
    this.bassBoost = 0,
    this.virtualizer = 0,
  });

  EqualizerUiState copyWith({
    bool? enabled,
    String? activePreset,
    double? loudnessDb,
    int? bassBoost,
    int? virtualizer,
  }) {
    return EqualizerUiState(
      enabled: enabled ?? this.enabled,
      activePreset: activePreset ?? this.activePreset,
      loudnessDb: loudnessDb ?? this.loudnessDb,
      bassBoost: bassBoost ?? this.bassBoost,
      virtualizer: virtualizer ?? this.virtualizer,
    );
  }
}

class EqualizerController extends Notifier<EqualizerUiState> {
  // Headroom preset dijaga konservatif agar tidak memicu digital clipping (bunyi kresek/setrum)
  static const Map<String, List<double>> presets = {
    'Normal': [0.0, 0.0, 0.0, 0.0, 0.0],
    'Pop': [-1.0, 1.5, 2.5, 1.5, -0.5],
    'Rock': [3.0, 1.5, -1.5, 1.5, 3.0],
    'Jazz': [2.0, 1.0, -1.0, 1.5, 2.0],
    'Classical': [2.5, 1.0, -1.0, 1.0, 2.5],
    'Bass Boost': [4.0, 2.5, 0.5, 0.0, 0.0],
  };

  @override
  EqualizerUiState build() {
    return const EqualizerUiState();
  }

  LabMusicAudioHandler get _handler => ref.read(audioHandlerProvider);

  Future<void> setEnabled(bool enabled) async {
    state = state.copyWith(enabled: enabled);
    await _handler.setEqualizerEnabled(enabled);
  }

  Future<void> setLoudnessDb(double db) async {
    final clamped = db.clamp(0.0, 15.0);
    state = state.copyWith(loudnessDb: clamped);
    await _handler.setLoudnessGainDb(clamped);
  }

  Future<void> setBassBoost(int strength) async {
    final clamped = strength.clamp(0, 1000);
    state = state.copyWith(bassBoost: clamped);
    await _handler.setBassBoost(clamped);
  }

  Future<void> setVirtualizer(int strength) async {
    final clamped = strength.clamp(0, 1000);
    state = state.copyWith(virtualizer: clamped);
    await _handler.setVirtualizer(clamped);
  }

  void markCustom() {
    if (state.activePreset != 'Custom') {
      state = state.copyWith(activePreset: 'Custom');
    }
  }

  Future<void> applyPreset(String presetName, AndroidEqualizerParameters params) async {
    final gains = presets[presetName];
    if (gains == null) return;

    state = state.copyWith(enabled: true, activePreset: presetName);
    await _handler.setEqualizerEnabled(true);

    final bands = params.bands;
    for (int i = 0; i < bands.length; i++) {
      final ratio = bands.length > 1 ? i / (bands.length - 1) : 0.0;
      final gainIndex = (ratio * (gains.length - 1)).round().clamp(0, gains.length - 1);
      final target = gains[gainIndex].clamp(params.minDecibels, params.maxDecibels);
      await bands[i].setGain(target);
    }

    if (presetName == 'Bass Boost') {
      await setBassBoost(350);
    } else if (presetName == 'Normal') {
      await setBassBoost(0);
      await setVirtualizer(0);
      await setLoudnessDb(0.0);
    }
  }
}

final equalizerControllerProvider =
    NotifierProvider<EqualizerController, EqualizerUiState>(
  EqualizerController.new,
);

/// Helper untuk mulai memutar daftar lagu dengan pengecekan izin notifikasi Android 13+.
Future<void> startPlaybackQueue(
  WidgetRef ref,
  List<TrackModel> tracks,
  int index,
) async {
  if (!kIsWeb && Platform.isAndroid) {
    try {
      final status = await Permission.notification.status;
      if (status.isDenied) {
        await Permission.notification.request();
      }
    } catch (_) {
      // Lanjutkan pemutaran walau izin notifikasi tidak tersedia
    }
  }
  await ref.read(audioHandlerProvider).playQueue(tracks, index);
}
