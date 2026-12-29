import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'config/app_theme.dart';
import 'providers/player_provider.dart';
import 'providers/theme_provider.dart';
import 'services/audio_handler.dart';
import 'views/screen/botnav.dart';
import 'views/screen/splash_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final audioHandler = await AudioService.init<LabMusicAudioHandler>(
    builder: () => LabMusicAudioHandler(),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.ulbi.labmusic.channel.playback',
      androidNotificationChannelName: 'LabMusic Playback',
      androidNotificationChannelDescription:
          'Kontrol pemutaran musik LabMusic di background dan layar kunci',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
      androidShowNotificationBadge: false,
      notificationColor: Color(0xFFFF5500),
      androidNotificationIcon: 'drawable/ic_stat_music',
    ),
  );

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        audioHandlerProvider.overrideWithValue(audioHandler),
      ],
      child: const LabMusicApp(),
    ),
  );
}

class LabMusicApp extends ConsumerWidget {
  const LabMusicApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: 'LabMusic',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      home: const SplashView(
        authenticatedHome: DynamicBottomNavBar(),
      ),
    );
  }
}