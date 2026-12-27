import 'package:flutter/material.dart';
import '../widget/my_tracks_tab.dart';
import '../widget/playlists_tab.dart';

class LibraryView extends StatelessWidget {
  final VoidCallback? onNavigateToUpload;

  const LibraryView({super.key, this.onNavigateToUpload});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Library'),
          bottom: TabBar(
            labelColor: cs.primary,
            unselectedLabelColor: cs.onSurfaceVariant,
            indicatorColor: cs.primary,
            tabs: const [
              Tab(text: 'Lagu Saya'),
              Tab(text: 'Playlist'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            MyTracksTab(onNavigateToUpload: onNavigateToUpload),
            const PlaylistsTab(),
          ],
        ),
      ),
    );
  }
}