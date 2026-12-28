import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import '../../providers/player_provider.dart';

class EqualizerSheet extends ConsumerWidget {
  const EqualizerSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const EqualizerSheet(),
    );
  }

  String _formatFrequency(double hz) {
    if (hz >= 1000) {
      final khz = hz / 1000;
      return khz == khz.truncateToDouble()
          ? '${khz.toInt()} kHz'
          : '${khz.toStringAsFixed(1)} kHz';
    }
    return '${hz.round()} Hz';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final isAndroid = !kIsWeb && Platform.isAndroid;

    if (!isAndroid) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.equalizer_rounded, size: 42, color: cs.onSurfaceVariant),
              const SizedBox(height: 12),
              const Text(
                'Equalizer Hanya Tersedia di Android',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Efek audio hardware AndroidEqualizer, Bass Boost, dan Virtualizer hanya berjalan di perangkat Android.',
                textAlign: TextAlign.center,
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    final eqState = ref.watch(equalizerControllerProvider);
    final eqController = ref.read(equalizerControllerProvider.notifier);
    final handler = ref.watch(audioHandlerProvider);
    final support = ref.watch(effectsSupportProvider).asData?.value;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: FutureBuilder<AndroidEqualizerParameters>(
          future: handler.equalizer.parameters,
          builder: (context, snapshot) {
            final params = snapshot.data;

            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: cs.outline,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Equalizer',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Switch(
                        value: eqState.enabled,
                        onChanged: (val) => eqController.setEnabled(val),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // 6 Preset Chips
                  SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: EqualizerController.presets.keys.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, index) {
                        final name =
                            EqualizerController.presets.keys.elementAt(index);
                        final selected = eqState.activePreset == name;
                        return ChoiceChip(
                          label: Text(name),
                          selected: selected,
                          showCheckmark: false,
                          onSelected: params == null
                              ? null
                              : (_) => eqController.applyPreset(name, params),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (params == null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            color: cs.onSurfaceVariant,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Putar lagu terlebih dahulu untuk mengaktifkan pita frekuensi equalizer perangkat.',
                              style: TextStyle(
                                color: cs.onSurfaceVariant,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    const Text(
                      'Frequency Bands',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...params.bands.map((band) {
                      return StreamBuilder<double>(
                        stream: band.gainStream,
                        initialData: band.gain,
                        builder: (context, bandSnap) {
                          final gain = (bandSnap.data ?? 0.0)
                              .clamp(params.minDecibels, params.maxDecibels);
                          return Row(
                            children: [
                              SizedBox(
                                width: 58,
                                child: Text(
                                  _formatFrequency(band.centerFrequency),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: cs.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Slider(
                                  min: params.minDecibels,
                                  max: params.maxDecibels,
                                  value: gain,
                                  onChanged: eqState.enabled
                                      ? (val) {
                                          eqController.markCustom();
                                          band.setGain(val);
                                        }
                                      : null,
                                ),
                              ),
                              SizedBox(
                                width: 54,
                                child: Text(
                                  '${gain >= 0 ? '+' : ''}${gain.toStringAsFixed(1)} dB',
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      );
                    }),
                  ],

                  const SizedBox(height: 12),
                  const Divider(),
                  const SizedBox(height: 12),

                  // Loudness Enhancer (dB — just_audio menggunakan dB, 0..15 dB ≈ 0..1500 mB)
                  _effectSliderHeader(
                    context,
                    'Loudness Enhancer',
                    '${eqState.loudnessDb.toStringAsFixed(1)} dB',
                  ),
                  Slider(
                    min: 0.0,
                    max: 15.0,
                    value: eqState.loudnessDb,
                    onChanged: eqState.enabled
                        ? (val) => eqController.setLoudnessDb(val)
                        : null,
                  ),
                  if (eqState.enabled && eqState.loudnessDb > 6.0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        'Gain tinggi dapat menyebabkan distorsi/kliping pada beberapa lagu.',
                        style: TextStyle(
                          fontSize: 11,
                          color: cs.primary,
                        ),
                      ),
                    ),
                  const SizedBox(height: 6),

                  // Bass Boost (MethodChannel Kotlin)
                  _effectSliderHeader(
                    context,
                    'Bass Boost',
                    support != null && !support.bassBoostSupported
                        ? 'Tidak didukung'
                        : '${eqState.bassBoost}',
                  ),
                  Slider(
                    min: 0,
                    max: 1000,
                    value: eqState.bassBoost.toDouble(),
                    onChanged: eqState.enabled &&
                            (support?.bassBoostSupported ?? true)
                        ? (val) => eqController.setBassBoost(val.round())
                        : null,
                  ),
                  const SizedBox(height: 6),

                  // Virtualizer (MethodChannel Kotlin)
                  _effectSliderHeader(
                    context,
                    'Virtualizer',
                    support != null && !support.virtualizerSupported
                        ? 'Tidak didukung'
                        : '${eqState.virtualizer}',
                  ),
                  Slider(
                    min: 0,
                    max: 1000,
                    value: eqState.virtualizer.toDouble(),
                    onChanged: eqState.enabled &&
                            (support?.virtualizerSupported ?? true)
                        ? (val) => eqController.setVirtualizer(val.round())
                        : null,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _effectSliderHeader(BuildContext context, String label, String value) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        Text(
          value,
          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
        ),
      ],
    );
  }
}
