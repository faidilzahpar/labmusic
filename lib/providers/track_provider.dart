import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/track_model.dart';
import '../services/api_exception.dart';
import '../services/track_service.dart';
import 'auth_provider.dart';

const List<String> kMusicGenres = [
  'Semua',
  'Pop',
  'Lo-Fi',
  'Rock',
  'Indie',
  'Electronic',
  'Acoustic',
  'Jazz',
  'Hip-Hop',
];

final trackServiceProvider = Provider<TrackService>((ref) {
  final client = ref.watch(dioClientProvider);
  return TrackService(client.dio);
});

class HomeFeedState {
  final List<TrackModel> tracks;
  final String selectedGenre;
  final int page;
  final bool hasNext;
  final bool isLoading;
  final bool isLoadingMore;
  final String? errorMessage;

  const HomeFeedState({
    this.tracks = const [],
    this.selectedGenre = 'Semua',
    this.page = 1,
    this.hasNext = false,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.errorMessage,
  });

  HomeFeedState copyWith({
    List<TrackModel>? tracks,
    String? selectedGenre,
    int? page,
    bool? hasNext,
    bool? isLoading,
    bool? isLoadingMore,
    String? errorMessage,
    bool clearError = false,
  }) {
    return HomeFeedState(
      tracks: tracks ?? this.tracks,
      selectedGenre: selectedGenre ?? this.selectedGenre,
      page: page ?? this.page,
      hasNext: hasNext ?? this.hasNext,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class HomeFeedNotifier extends Notifier<HomeFeedState> {
  @override
  HomeFeedState build() {
    // Otomatis refresh feed jika user berganti akun (login/logout)
    ref.watch(authProvider.select((s) => s.user?.id));
    Future.microtask(loadInitial);
    return const HomeFeedState(isLoading: true);
  }

  Future<void> loadInitial() async {
    state = state.copyWith(isLoading: true, page: 1, clearError: true);
    try {
      final service = ref.read(trackServiceProvider);
      final res = await service.getTracks(
        genre: state.selectedGenre,
        page: 1,
        limit: 20,
      );
      state = state.copyWith(
        tracks: res.tracks,
        page: res.meta.page,
        hasNext: res.meta.hasNext,
        isLoading: false,
      );
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal memuat feed lagu.',
      );
    }
  }

  Future<void> selectGenre(String genre) async {
    if (genre == state.selectedGenre && !state.isLoading) return;
    state = state.copyWith(selectedGenre: genre, tracks: []);
    await loadInitial();
  }

  Future<void> loadMore() async {
    if (!state.hasNext || state.isLoading || state.isLoadingMore) return;
    state = state.copyWith(isLoadingMore: true);
    try {
      final service = ref.read(trackServiceProvider);
      final nextPage = state.page + 1;
      final res = await service.getTracks(
        genre: state.selectedGenre,
        page: nextPage,
        limit: 20,
      );
      state = state.copyWith(
        tracks: [...state.tracks, ...res.tracks],
        page: res.meta.page,
        hasNext: res.meta.hasNext,
        isLoadingMore: false,
      );
    } catch (_) {
      state = state.copyWith(isLoadingMore: false);
    }
  }

  Future<String?> deleteTrack(String trackId) async {
    try {
      await ref.read(trackServiceProvider).deleteTrack(trackId);
      state = state.copyWith(
        tracks: state.tracks.where((t) => t.id != trackId).toList(),
      );
      ref.read(authProvider.notifier).refreshProfile();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return 'Gagal menghapus track.';
    }
  }
}

final homeFeedProvider = NotifierProvider<HomeFeedNotifier, HomeFeedState>(
  HomeFeedNotifier.new,
);