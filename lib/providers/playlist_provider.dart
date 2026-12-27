import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/playlist_model.dart';
import '../services/api_exception.dart';
import '../services/playlist_service.dart';
import 'auth_provider.dart';

const String kDefaultPlaylistColor = '#FF5500';

Color parseHexColor(String hex, {Color fallback = const Color(0xFFFF5500)}) {
  final clean = hex.trim().replaceFirst('#', '');
  if (clean.length != 6) return fallback;
  final value = int.tryParse('FF$clean', radix: 16);
  return value != null ? Color(value) : fallback;
}

final playlistServiceProvider = Provider<PlaylistService>((ref) {
  final client = ref.watch(dioClientProvider);
  return PlaylistService(client.dio);
});

class PlaylistsState {
  final List<PlaylistModel> playlists;
  final bool isLoading;
  final String? errorMessage;

  const PlaylistsState({
    this.playlists = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  PlaylistsState copyWith({
    List<PlaylistModel>? playlists,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PlaylistsState(
      playlists: playlists ?? this.playlists,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class PlaylistsNotifier extends Notifier<PlaylistsState> {
  @override
  PlaylistsState build() {
    ref.watch(authProvider.select((s) => s.user?.id));
    Future.microtask(loadPlaylists);
    return const PlaylistsState(isLoading: true);
  }

  Future<void> loadPlaylists() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final list = await ref.read(playlistServiceProvider).getPlaylists();
      state = state.copyWith(playlists: list, isLoading: false);
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal memuat daftar playlist.',
      );
    }
  }

  Future<String?> deletePlaylist(String playlistId) async {
    try {
      await ref.read(playlistServiceProvider).deletePlaylist(playlistId);
      state = state.copyWith(
        playlists: state.playlists.where((p) => p.id != playlistId).toList(),
      );
      ref.read(authProvider.notifier).refreshProfile();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return 'Gagal menghapus playlist.';
    }
  }
}

final playlistsProvider = NotifierProvider<PlaylistsNotifier, PlaylistsState>(
  PlaylistsNotifier.new,
);

final playlistDetailProvider = FutureProvider.autoDispose
    .family<PlaylistDetailModel, String>((ref, playlistId) async {
  return ref.watch(playlistServiceProvider).getPlaylistDetail(playlistId);
});