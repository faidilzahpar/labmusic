import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user_model.dart';
import '../services/api_exception.dart';
import '../services/auth_service.dart';
import '../services/dio_client.dart';
import '../services/session_service.dart';
import 'player_provider.dart';
import 'theme_provider.dart';

final sessionServiceProvider = Provider<SessionService>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return SessionService(prefs);
});

final dioClientProvider = Provider<DioClient>((ref) {
  final session = ref.watch(sessionServiceProvider);
  return DioClient(
    sessionService: session,
    onUnauthorized: () {
      ref.read(authProvider.notifier).forceLogout(
            message: 'Sesi login telah berakhir, silakan login kembali.',
          );
    },
  );
});

final authServiceProvider = Provider<AuthService>((ref) {
  final client = ref.watch(dioClientProvider);
  return AuthService(client.dio);
});

class AuthState {
  final UserModel? user;
  final String? token;
  final UserStats stats;
  final bool isLoading;
  final String? errorMessage;

  const AuthState({
    this.user,
    this.token,
    this.stats = const UserStats(),
    this.isLoading = false,
    this.errorMessage,
  });

  bool get isAuthenticated => token != null && token!.isNotEmpty && user != null;

  AuthState copyWith({
    UserModel? user,
    String? token,
    UserStats? stats,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      user: user ?? this.user,
      token: token ?? this.token,
      stats: stats ?? this.stats,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() {
    final session = ref.watch(sessionServiceProvider);
    final token = session.getToken();
    final user = session.getCachedUser();

    if (token != null && token.isNotEmpty && user != null) {
      if (session.isTokenExpired(token)) {
        session.clearSession();
        return const AuthState();
      }
      return AuthState(token: token, user: user);
    }
    return const AuthState();
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final authService = ref.read(authServiceProvider);
      final session = ref.read(sessionServiceProvider);

      final result = await authService.login(email: email, password: password);
      await session.saveSession(token: result.token, user: result.user);

      state = AuthState(
        token: result.token,
        user: result.user,
        isLoading: false,
      );

      // Ambil statistik terbaru di background
      refreshProfile();
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Terjadi kesalahan tidak terduga saat login.',
      );
      return false;
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final authService = ref.read(authServiceProvider);
      final session = ref.read(sessionServiceProvider);

      final result = await authService.register(
        name: name,
        email: email,
        password: password,
      );
      await session.saveSession(token: result.token, user: result.user);

      state = AuthState(
        token: result.token,
        user: result.user,
        isLoading: false,
      );
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
      return false;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Terjadi kesalahan tidak terduga saat mendaftar.',
      );
      return false;
    }
  }

  Future<void> refreshProfile() async {
    if (!state.isAuthenticated) return;
    try {
      final authService = ref.read(authServiceProvider);
      final session = ref.read(sessionServiceProvider);

      final profile = await authService.getMe();
      await session.updateCachedUser(profile.user);

      state = state.copyWith(
        user: profile.user,
        stats: profile.stats,
      );
    } on ApiException {
      // Jika offline, tetap pakai data cache; jika 401, DioClient akan memanggil forceLogout
    }
  }

  Future<void> logout() async {
    try {
      await ref.read(audioHandlerProvider).stop();
    } catch (_) {
      // Tetap lanjut bersihkan sesi meski player sedang idle / gagal stop
    }
    final session = ref.read(sessionServiceProvider);
    await session.clearSession();
    state = const AuthState();
  }

  Future<void> forceLogout({String? message}) async {
    try {
      await ref.read(audioHandlerProvider).stop();
    } catch (_) {
      // Tetap lanjut bersihkan sesi meski player sedang idle / gagal stop
    }
    final session = ref.read(sessionServiceProvider);
    await session.clearSession();
    state = AuthState(errorMessage: message);
  }

  void clearError() {
    if (state.errorMessage != null) {
      state = state.copyWith(clearError: true);
    }
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);