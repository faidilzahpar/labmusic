import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/auth_provider.dart';
import 'login_view.dart';

class SplashView extends ConsumerStatefulWidget {
  final Widget authenticatedHome;

  const SplashView({
    super.key,
    required this.authenticatedHome,
  });

  @override
  ConsumerState<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends ConsumerState<SplashView> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _initSession();
  }

  Future<void> _initSession() async {
    final isAuth = ref.read(authProvider).isAuthenticated;
    if (isAuth) {
      // Segarkan profil di background (jika 401 akan otomatis logout)
      ref.read(authProvider.notifier).refreshProfile();
    }
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (mounted) {
      setState(() => _ready = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    if (!_ready) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: cs.primary,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.graphic_eq_rounded,
                  color: Colors.white,
                  size: 42,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'LabMusic',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: cs.primary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final isAuthenticated = ref.watch(
      authProvider.select((s) => s.isAuthenticated),
    );
    return isAuthenticated ? widget.authenticatedHome : const LoginView();
  }
}