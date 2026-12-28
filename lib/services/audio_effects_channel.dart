import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class AudioEffectsSupport {
  final bool bassBoostSupported;
  final bool virtualizerSupported;

  const AudioEffectsSupport({
    this.bassBoostSupported = false,
    this.virtualizerSupported = false,
  });
}

class AudioEffectsChannel {
  AudioEffectsChannel._();

  static const MethodChannel _channel =
      MethodChannel('com.labmusic.app/audio_effects');

  static bool get _isSupportedPlatform => !kIsWeb && Platform.isAndroid;

  static Future<AudioEffectsSupport> initEffects(int sessionId) async {
    if (!_isSupportedPlatform || sessionId <= 0) {
      return const AudioEffectsSupport();
    }
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'initEffects',
        {'sessionId': sessionId},
      );
      return AudioEffectsSupport(
        bassBoostSupported: result?['bassBoostSupported'] == true,
        virtualizerSupported: result?['virtualizerSupported'] == true,
      );
    } catch (_) {
      return const AudioEffectsSupport();
    }
  }

  static Future<bool> setBassBoost(int strength) async {
    if (!_isSupportedPlatform) return false;
    try {
      final ok = await _channel.invokeMethod<bool>(
        'setBassBoost',
        {'strength': strength.clamp(0, 1000)},
      );
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> setVirtualizer(int strength) async {
    if (!_isSupportedPlatform) return false;
    try {
      final ok = await _channel.invokeMethod<bool>(
        'setVirtualizer',
        {'strength': strength.clamp(0, 1000)},
      );
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> releaseEffects() async {
    if (!_isSupportedPlatform) return;
    try {
      await _channel.invokeMethod<void>('releaseEffects');
    } catch (_) {
      // Abaikan bila efek sudah dilepas
    }
  }
}
