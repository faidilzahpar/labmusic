import 'package:flutter/material.dart';
import '../../services/metadata_enrich_service.dart';
import 'app_cover_image.dart';

enum EnrichField {
  title,
  artist,
  album,
  genre,
  releaseYear,
  cover,
  lyrics,
}

class EnrichFieldDiff {
  final EnrichField field;
  final String label;
  final String currentValue;
  final String proposedValue;
  final bool isEmptyOrDefault;
  final String? previewCoverUrl;

  const EnrichFieldDiff({
    required this.field,
    required this.label,
    required this.currentValue,
    required this.proposedValue,
    required this.isEmptyOrDefault,
    this.previewCoverUrl,
  });
}

/// Bottom sheet konfirmasi per-field setelah memilih kandidat metadata.
/// Default: hanya mencentang field yang masih kosong/default, tetapi user
/// bebas mencentang field lain yang ingin ditimpa.
class EnrichApplySheet extends StatefulWidget {
  final EnrichCandidate candidate;
  final List<EnrichFieldDiff> diffs;

  const EnrichApplySheet({
    super.key,
    required this.candidate,
    required this.diffs,
  });

  static Future<Set<EnrichField>?> show(
    BuildContext context, {
    required EnrichCandidate candidate,
    required List<EnrichFieldDiff> diffs,
  }) {
    return showModalBottomSheet<Set<EnrichField>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => EnrichApplySheet(
        candidate: candidate,
        diffs: diffs,
      ),
    );
  }

  @override
  State<EnrichApplySheet> createState() => _EnrichApplySheetState();
}

class _EnrichApplySheetState extends State<EnrichApplySheet> {
  late Set<EnrichField> _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.diffs
        .where((d) => d.isEmptyOrDefault)
        .map((d) => d.field)
        .toSet();
  }

  void _selectEmptyOnly() {
    setState(() {
      _selected = widget.diffs
          .where((d) => d.isEmptyOrDefault)
          .map((d) => d.field)
          .toSet();
    });
  }

  void _selectAll() {
    setState(() {
      _selected = widget.diffs.map((d) => d.field).toSet();
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hasOverwriteOption = widget.diffs.any((d) => !d.isEmptyOrDefault);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.8,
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
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Terapkan Metadata',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: cs.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          widget.candidate.source,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: cs.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    hasOverwriteOption
                        ? 'Field kosong dicentang otomatis. Centang field lain jika ingin menimpa isinya.'
                        : 'Pilih metadata yang ingin diisi dari hasil pencarian.',
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                  ),
                  if (hasOverwriteOption) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        ActionChip(
                          label: const Text('Isi yang Kosong'),
                          onPressed: _selectEmptyOnly,
                        ),
                        ActionChip(
                          label: const Text('Pilih Semua'),
                          onPressed: _selectAll,
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: widget.diffs.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, index) {
                  final diff = widget.diffs[index];
                  final checked = _selected.contains(diff.field);

                  return CheckboxListTile(
                    value: checked,
                    onChanged: (val) {
                      setState(() {
                        if (val == true) {
                          _selected.add(diff.field);
                        } else {
                          _selected.remove(diff.field);
                        }
                      });
                    },
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    secondary: diff.previewCoverUrl != null
                        ? AppCoverImage(
                            imageUrl: diff.previewCoverUrl,
                            size: 44,
                            borderRadius: 6,
                          )
                        : null,
                    title: Row(
                      children: [
                        Text(
                          diff.label,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: diff.isEmptyOrDefault
                                ? cs.primary.withValues(alpha: 0.14)
                                : cs.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            diff.isEmptyOrDefault ? 'Kosong' : 'Timpa',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: diff.isEmptyOrDefault
                                  ? cs.primary
                                  : cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!diff.isEmptyOrDefault)
                            Text(
                              'Saat ini: ${diff.currentValue}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.onSurfaceVariant,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                          Text(
                            diff.isEmptyOrDefault
                                ? diff.proposedValue
                                : 'Menjadi: ${diff.proposedValue}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: cs.onSurface,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _selected.isEmpty
                          ? null
                          : () => Navigator.of(context).pop(_selected),
                      child: Text('Terapkan (${_selected.length})'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
