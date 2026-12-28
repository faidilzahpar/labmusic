import 'package:flutter/material.dart';
import '../../config/app_theme.dart';
import '../../services/metadata_enrich_service.dart';
import 'app_cover_image.dart';

class EnrichPickerSheet extends StatefulWidget {
  final List<EnrichCandidate> initialCandidates;
  final String initialQuery;
  final Future<List<EnrichCandidate>> Function(String query) onSearch;

  const EnrichPickerSheet({
    super.key,
    required this.initialCandidates,
    required this.initialQuery,
    required this.onSearch,
  });

  static Future<EnrichCandidate?> show(
    BuildContext context, {
    required List<EnrichCandidate> candidates,
    required String initialQuery,
    required Future<List<EnrichCandidate>> Function(String query) onSearch,
  }) {
    return showModalBottomSheet<EnrichCandidate>(
      context: context,
      isScrollControlled: true,
      builder: (_) => EnrichPickerSheet(
        initialCandidates: candidates,
        initialQuery: initialQuery,
        onSearch: onSearch,
      ),
    );
  }

  @override
  State<EnrichPickerSheet> createState() => _EnrichPickerSheetState();
}

class _EnrichPickerSheetState extends State<EnrichPickerSheet> {
  late final TextEditingController _searchController;
  late List<EnrichCandidate> _candidates;
  bool _isSearching = false;
  String? _activeSourceFilter; // null = Semua

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.initialQuery);
    _candidates = widget.initialCandidates;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _runSearch() async {
    final term = _searchController.text.trim();
    if (term.isEmpty || _isSearching) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _isSearching = true;
      _activeSourceFilter = null;
    });
    try {
      final results = await widget.onSearch(term);
      if (!mounted) return;
      setState(() => _candidates = results);
    } finally {
      if (mounted) {
        setState(() => _isSearching = false);
      }
    }
  }

  Color _sourceColor(String source, ColorScheme cs) {
    switch (source) {
      case 'iTunes':
        return cs.primary;
      case 'Deezer':
        return const Color(0xFF9333EA);
      case 'MusicBrainz':
        return const Color(0xFF0284C7);
      default:
        return cs.onSurfaceVariant;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;

    final availableSources = _candidates.map((c) => c.source).toSet().toList();
    final filtered = _activeSourceFilter == null
        ? _candidates
        : _candidates.where((c) => c.source == _activeSourceFilter).toList();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: viewInsets),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.82,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: cs.outline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(
                      width: double.infinity,
                      child: Text(
                        'Pilih Hasil Metadata',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Sumber: iTunes, Deezer & MusicBrainz. Setelah memilih, Anda bisa menentukan field mana yang diubah.',
                      style:
                          TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            textInputAction: TextInputAction.search,
                            onSubmitted: (_) => _runSearch(),
                            decoration: InputDecoration(
                              hintText: 'Ubah kata kunci pencarian...',
                              isDense: true,
                              prefixIcon:
                                  const Icon(Icons.search_rounded, size: 20),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              suffixIcon: _searchController.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.close_rounded,
                                          size: 18),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() {});
                                      },
                                    )
                                  : null,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 44,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(56, 44),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 14),
                            ),
                            onPressed: _isSearching ? null : _runSearch,
                            child: _isSearching
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text('Cari'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (availableSources.length > 1) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      ChoiceChip(
                        label: Text('Semua (${_candidates.length})'),
                        selected: _activeSourceFilter == null,
                        showCheckmark: false,
                        onSelected: (_) =>
                            setState(() => _activeSourceFilter = null),
                      ),
                      for (final src in availableSources) ...[
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: Text(
                            '$src (${_candidates.where((c) => c.source == src).length})',
                          ),
                          selected: _activeSourceFilter == src,
                          showCheckmark: false,
                          onSelected: (_) =>
                              setState(() => _activeSourceFilter = src),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              const Divider(height: 1),
              if (_isSearching)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              else if (filtered.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.search_off_rounded,
                        size: 40,
                        color: AppColors.warning,
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Metadata Tidak Ditemukan',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Coba pendekkan kata kunci di atas (misalnya hapus subjudul setelah tanda "-") lalu tekan Cari.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, index) {
                      final item = filtered[index];
                      final badgeColor = _sourceColor(item.source, cs);
                      final details = [
                        if (item.album.isNotEmpty) item.album,
                        if (item.releaseYear != null) '${item.releaseYear}',
                        if (item.genre.isNotEmpty) item.genre,
                      ].join(' • ');

                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        leading: AppCoverImage(
                          imageUrl: item.coverUrl,
                          size: 52,
                          borderRadius: 8,
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: badgeColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                item.source,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: badgeColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                            if (details.isNotEmpty)
                              Text(
                                details,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                        onTap: () => Navigator.of(context).pop(item),
                      );
                    },
                  ),
                ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(10),
                child: SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Batal'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
