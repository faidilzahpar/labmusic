import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../widget/mini_player.dart';
import 'home_view.dart';
import 'library_view.dart';
import 'profile_view.dart';
import 'upload_view.dart';

class DynamicBottomNavBar extends StatefulWidget {
  const DynamicBottomNavBar({super.key});

  @override
  State<DynamicBottomNavBar> createState() => _DynamicBottomNavBarState();
}

class _DynamicBottomNavBarState extends State<DynamicBottomNavBar> {
  final _libraryNavigatorKey = GlobalKey<NavigatorState>();
  int _currentPageIndex = 0;
  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _pages = <Widget>[
      HomeView(onNavigateToUpload: () => onTabTapped(1)),
      UploadView(onUploadSuccess: () => onTabTapped(0)),
      // Nested Navigator agar PlaylistDetailView tetap menampilkan BottomNav & MiniPlayer
      Navigator(
        key: _libraryNavigatorKey,
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          builder: (_) => LibraryView(onNavigateToUpload: () => onTabTapped(1)),
        ),
      ),
      const ProfileView(),
    ];
  }

  void onTabTapped(int index) {
    if (index == _currentPageIndex && index == 2) {
      // Ketuk ulang tab Library untuk kembali ke daftar utama Library
      _libraryNavigatorKey.currentState?.popUntil((route) => route.isFirst);
      return;
    }
    setState(() {
      _currentPageIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_currentPageIndex == 2 &&
            (_libraryNavigatorKey.currentState?.canPop() ?? false)) {
          _libraryNavigatorKey.currentState?.pop();
          return;
        }
        if (_currentPageIndex != 0) {
          setState(() => _currentPageIndex = 0);
          return;
        }
        SystemNavigator.pop();
      },
      child: Scaffold(
        body: IndexedStack(
          index: _currentPageIndex,
          children: _pages,
        ),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const PersistentMiniPlayer(),
            BottomNavigationBar(
              type: BottomNavigationBarType.fixed,
              currentIndex: _currentPageIndex,
              onTap: onTabTapped,
              backgroundColor: cs.surface,
              selectedItemColor: cs.primary,
              unselectedItemColor: cs.onSurfaceVariant,
              selectedFontSize: 11,
              unselectedFontSize: 11,
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.home_outlined),
                  activeIcon: Icon(Icons.home_rounded),
                  label: 'Home',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.cloud_upload_outlined),
                  activeIcon: Icon(Icons.cloud_upload_rounded),
                  label: 'Upload',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.library_music_outlined),
                  activeIcon: Icon(Icons.library_music_rounded),
                  label: 'Library',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.person_outline_rounded),
                  activeIcon: Icon(Icons.person_rounded),
                  label: 'Profile',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
