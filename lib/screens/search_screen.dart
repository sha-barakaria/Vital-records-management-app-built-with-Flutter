import 'package:flutter/material.dart';

import '../db.dart';
import '../widgets/level_style.dart';
import '../widgets/pin_dialog.dart';
import 'document_detail_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({
    super.key,
    required this.refreshVersion,
    required this.onDataChanged,
  });

  final int refreshVersion;
  final VoidCallback onDataChanged;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _searchController = TextEditingController();
  List<Map<String, Object?>> _results = [];
  bool _searching = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant SearchScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshVersion != widget.refreshVersion &&
        _searchController.text.trim().isNotEmpty) {
      _runSearch(_searchController.text);
    }
  }

  Future<void> _runSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _results = [];
        _searching = false;
      });
      return;
    }

    setState(() => _searching = true);
    try {
      final rows = await AppDatabase.instance.searchDokumen(trimmed);
      if (!mounted) return;
      if (_searchController.text.trim() != trimmed) return;
      setState(() {
        _results = rows;
        _searching = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _searching = false);
    }
  }

  Future<void> _openResult(Map<String, Object?> row) async {
    final level = row['level_kerahasiaan'] as int;
    final allowed = await ensurePinForLevel(
      context,
      level,
      title: 'Buka Dokumen ${levelLabel(level)}',
    );
    if (!allowed || !mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DocumentDetailScreen(
          idDokumen: row['id_dokumen'] as int,
        ),
      ),
    );
    if (!mounted) return;
    widget.onDataChanged();
    await _runSearch(_searchController.text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasQuery = _searchController.text.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Cari Dokumen')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: _runSearch,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Cari nama dokumen atau jenis...',
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _runSearch('');
                        },
                      )
                    : null,
              ),
            ),
          ),
          Expanded(
            child: !hasQuery
                ? Center(
                    child: Text(
                      'Ketik nama dokumen atau jenis untuk mencari.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                : _searching
                ? const Center(child: CircularProgressIndicator())
                : _results.isEmpty
                ? const Center(child: Text('Tidak ada dokumen yang cocok.'))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: _results.length,
                    itemBuilder: (_, index) {
                      final row = _results[index];
                      final level = row['level_kerahasiaan'] as int;
                      final isSecret = isSecretLevel(level);
                      final accent = levelAccentColor(level);

                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          onTap: () => _openResult(row),
                          leading: Icon(
                            isSecret
                                ? Icons.lock_outline
                                : Icons.description_outlined,
                            color: accent,
                          ),
                          title: Text(
                            row['nama_dokumen'] as String,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: isSecret
                              ? null
                              : Text('${row['nama_jenis']} • ${row['nama_folder']}'),
                          trailing: isSecret
                              ? Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: levelBackgroundColor(level),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: accent.withValues(alpha: 0.4),
                                    ),
                                  ),
                                  child: Text(
                                    levelLabel(level),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: accent,
                                    ),
                                  ),
                                )
                              : null,
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
