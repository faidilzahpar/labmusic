import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/track_model.dart';
import '../services/api_exception.dart';
import '../services/track_service.dart';
import 'auth_provider.dart';
import 'player_provider.dart';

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
  final String query;
  final List<TrackModel> tracks;
  final String selectedGenre;
  final int page;
  final bool hasNext;
  final bool isLoading;
  final bool isLoadingMore;
  final String? errorMessage;

  const HomeFeedState({
    this.query = '',
    this.tracks = const [],
    this.selectedGenre = 'Semua',
    this.page = 1,
    this.hasNext = false,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.errorMessage,
  });

  bool get hasActiveFilter =>
      query.trim().isNotEmpty || selectedGenre != 'Semua';

  HomeFeedState copyWith({
    String? query,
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
      query: query ?? this.query,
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
        search: state.query,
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

  Future<void> search(String query) async {
    if (query.trim() == state.query.trim() && !state.isLoading) return;
    state = state.copyWith(query: query, tracks: []);
    await loadInitial();
  }

  Future<void> selectGenre(String genre) async {
    if (genre == state.selectedGenre && !state.isLoading) return;
    state = state.copyWith(selectedGenre: genre, tracks: []);
    await loadInitial();
  }

  Future<void> resetFilters() async {
    state = state.copyWith(query: '', selectedGenre: 'Semua', tracks: []);
    await loadInitial();
  }

  Future<void> loadMore() async {
    if (!state.hasNext || state.isLoading || state.isLoadingMore) return;
    state = state.copyWith(isLoadingMore: true);
    try {
      final service = ref.read(trackServiceProvider);
      final nextPage = state.page + 1;
      final res = await service.getTracks(
        search: state.query,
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
      await ref.read(audioHandlerProvider).removeTrackById(trackId);
      state = state.copyWith(
        tracks: state.tracks.where((t) => t.id != trackId).toList(),
      );
      ref.invalidate(myTracksProvider);
      ref.read(authProvider.notifier).refreshProfile();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return 'Gagal menghapus lagu.';
    }
  }
}

final homeFeedProvider = NotifierProvider<HomeFeedNotifier, HomeFeedState>(
  HomeFeedNotifier.new,
);

class MyTracksState {
  final List<TrackModel> tracks;
  final int page;
  final bool hasNext;
  final bool isLoading;
  final bool isLoadingMore;
  final String? errorMessage;

  const MyTracksState({
    this.tracks = const [],
    this.page = 1,
    this.hasNext = false,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.errorMessage,
  });

  MyTracksState copyWith({
    List<TrackModel>? tracks,
    int? page,
    bool? hasNext,
    bool? isLoading,
    bool? isLoadingMore,
    String? errorMessage,
    bool clearError = false,
  }) {
    return MyTracksState(
      tracks: tracks ?? this.tracks,
      page: page ?? this.page,
      hasNext: hasNext ?? this.hasNext,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class MyTracksNotifier extends Notifier<MyTracksState> {
  @override
  MyTracksState build() {
    ref.watch(authProvider.select((s) => s.user?.id));
    Future.microtask(loadInitial);
    return const MyTracksState(isLoading: true);
  }

  Future<void> loadInitial() async {
    state = state.copyWith(isLoading: true, page: 1, clearError: true);
    try {
      final service = ref.read(trackServiceProvider);
      final res = await service.getTracks(mine: true, page: 1, limit: 20);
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
        errorMessage: 'Gagal memuat daftar lagu Anda.',
      );
    }
  }

  Future<void> loadMore() async {
    if (!state.hasNext || state.isLoading || state.isLoadingMore) return;
    state = state.copyWith(isLoadingMore: true);
    try {
      final service = ref.read(trackServiceProvider);
      final res = await service.getTracks(
        mine: true,
        page: state.page + 1,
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
      await ref.read(audioHandlerProvider).removeTrackById(trackId);
      state = state.copyWith(
        tracks: state.tracks.where((t) => t.id != trackId).toList(),
      );
      ref.invalidate(homeFeedProvider);
      ref.read(authProvider.notifier).refreshProfile();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return 'Gagal menghapus lagu.';
    }
  }
}

final myTracksProvider = NotifierProvider<MyTracksNotifier, MyTracksState>(
  MyTracksNotifier.new,
);