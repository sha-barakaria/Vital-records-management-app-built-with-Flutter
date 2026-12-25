import 'package:flutter/material.dart';

import '../db.dart';

Future<int?> showCategoryFormDialog(
  BuildContext context, {
  int? idKategori,
  String initialName = '',
}) {
  return _showNamedItemDialog(
    context,
    title: idKategori == null ? 'Tambah Kategori' : 'Ubah Kategori',
    label: 'Nama Kategori',
    initialName: initialName,
    onSubmit: (name) async {
      if (idKategori == null) {
        return AppDatabase.instance.insertKategori(name);
      }
      await AppDatabase.instance.updateKategori(
        idKategori: idKategori,
        rawName: name,
      );
      return idKategori;
    },
  );
}

Future<int?> showJenisFormDialog(
  BuildContext context, {
  required int idKategori,
  String? namaKategori,
  int? idJenis,
  String initialName = '',
}) {
  final subtitle = namaKategori != null && namaKategori.isNotEmpty
      ? 'Kategori: $namaKategori'
      : null;
  return _showNamedItemDialog(
    context,
    title: idJenis == null ? 'Tambah Jenis Dokumen' : 'Ubah Jenis Dokumen',
    label: 'Nama Jenis Dokumen',
    subtitle: subtitle,
    initialName: initialName,
    onSubmit: (name) async {
      if (idJenis == null) {
        return AppDatabase.instance.insertJenisDokumen(
          idKategori: idKategori,
          rawName: name,
        );
      }
      await AppDatabase.instance.updateJenisDokumen(
        idJenis: idJenis,
        rawName: name,
      );
      return idJenis;
    },
  );
}

Future<int?> _showNamedItemDialog(
  BuildContext context, {
  required String title,
  required String label,
  String? subtitle,
  String initialName = '',
  required Future<int> Function(String name) onSubmit,
}) {
  return showDialog<int>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _NamedItemDialog(
      title: title,
      label: label,
      subtitle: subtitle,
      initialName: initialName,
      onSubmit: onSubmit,
    ),
  );
}

class _NamedItemDialog extends StatefulWidget {
  const _NamedItemDialog({
    required this.title,
    required this.label,
    required this.onSubmit,
    this.subtitle,
    this.initialName = '',
  });

  final String title;
  final String label;
  final String? subtitle;
  final String initialName;
  final Future<int> Function(String name) onSubmit;

  @override
  State<_NamedItemDialog> createState() => _NamedItemDialogState();
}

class _NamedItemDialogState extends State<_NamedItemDialog> {
  late final TextEditingController _controller;
  bool _isSaving = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final trimmed = _controller.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _errorText = '${widget.label} wajib diisi');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorText = null;
    });

    try {
      final id = await widget.onSubmit(trimmed);
      if (!mounted) return;
      Navigator.of(context).pop(id);
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = e.message;
        _isSaving = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorText = 'Gagal menyimpan. Coba lagi.';
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.subtitle != null) ...[
            Text(
              widget.subtitle!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _controller,
            autofocus: true,
            enabled: !_isSaving,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onChanged: (_) {
              if (_errorText != null) {
                setState(() => _errorText = null);
              }
            },
            onSubmitted: (_) => _save(),
            decoration: InputDecoration(
              labelText: widget.label,
              errorText: _errorText,
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _isSaving ? null : _save,
          child: _isSaving
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Simpan'),
        ),
      ],
    );
  }
}

class ManageCategoriesScreen extends StatefulWidget {
  const ManageCategoriesScreen({super.key});

  @override
  State<ManageCategoriesScreen> createState() => _ManageCategoriesScreenState();
}

class _ManageCategoriesScreenState extends State<ManageCategoriesScreen> {
  bool _loading = true;
  List<Map<String, Object?>> _categories = [];
  Map<int, List<Map<String, Object?>>> _jenisByCategory = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final cats = await AppDatabase.instance.getKategoriWithUsage();
      final jenisMap = <int, List<Map<String, Object?>>>{};
      for (final cat in cats) {
        final idKategori = cat['id_kategori'] as int;
        jenisMap[idKategori] = await AppDatabase.instance
            .getJenisByKategoriWithUsage(idKategori);
      }
      if (!mounted) return;
      setState(() {
        _categories = cats;
        _jenisByCategory = jenisMap;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal memuat kategori.')),
      );
    }
  }

  Future<void> _addCategory() async {
    final id = await showCategoryFormDialog(context);
    if (id != null && mounted) {
      await _loadData();
    }
  }

  Future<void> _editCategory(Map<String, Object?> cat) async {
    final id = await showCategoryFormDialog(
      context,
      idKategori: cat['id_kategori'] as int,
      initialName: cat['nama_kategori'] as String,
    );
    if (id != null && mounted) {
      await _loadData();
    }
  }

  Future<void> _deleteCategory(Map<String, Object?> cat) async {
    final name = cat['nama_kategori'] as String;
    final idKategori = cat['id_kategori'] as int;
    final usedCount = (cat['jumlah_dokumen'] as int?) ?? 0;

    if (usedCount > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Kategori "$name" masih dipakai ($usedCount dokumen).',
          ),
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Kategori?'),
        content: Text(
          'Kategori "$name" dan jenis dokumen di dalamnya akan dihapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await AppDatabase.instance.deleteKategori(idKategori);
      if (!mounted) return;
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kategori berhasil dihapus.')),
      );
    } on FormatException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal menghapus kategori.')),
      );
    }
  }

  Future<void> _addJenis(Map<String, Object?> cat) async {
    final id = await showJenisFormDialog(
      context,
      idKategori: cat['id_kategori'] as int,
      namaKategori: cat['nama_kategori'] as String,
    );
    if (id != null && mounted) {
      await _loadData();
    }
  }

  Future<void> _editJenis(
    Map<String, Object?> cat,
    Map<String, Object?> jenis,
  ) async {
    final id = await showJenisFormDialog(
      context,
      idKategori: cat['id_kategori'] as int,
      namaKategori: cat['nama_kategori'] as String,
      idJenis: jenis['id_jenis'] as int,
      initialName: jenis['nama_jenis'] as String,
    );
    if (id != null && mounted) {
      await _loadData();
    }
  }

  Future<void> _deleteJenis(Map<String, Object?> jenis) async {
    final name = jenis['nama_jenis'] as String;
    final idJenis = jenis['id_jenis'] as int;
    final usedCount = (jenis['jumlah_dokumen'] as int?) ?? 0;

    if (usedCount > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Jenis "$name" masih dipakai ($usedCount dokumen).',
          ),
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Jenis Dokumen?'),
        content: Text('Hapus jenis dokumen "$name"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await AppDatabase.instance.deleteJenisDokumen(idJenis);
      if (!mounted) return;
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Jenis dokumen berhasil dihapus.')),
      );
    } on FormatException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal menghapus jenis dokumen.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Kategori & Jenis Dokumen')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addCategory,
        icon: const Icon(Icons.add),
        label: const Text('Tambah baru'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              itemCount: _categories.length,
              itemBuilder: (_, index) {
                final cat = _categories[index];
                final idKategori = cat['id_kategori'] as int;
                final namaKategori = cat['nama_kategori'] as String;
                final isCustom = (cat['is_custom'] as int?) == 1;
                final usedCount = (cat['jumlah_dokumen'] as int?) ?? 0;
                final jenisList = _jenisByCategory[idKategori] ?? const [];

                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  clipBehavior: Clip.antiAlias,
                  child: ExpansionTile(
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            namaKategori,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        if (!isCustom)
                          Text(
                            'Bawaan',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                    subtitle: Text(
                      '${jenisList.length} jenis • $usedCount dokumen',
                    ),
                    children: [
                      if (isCustom)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton.icon(
                                onPressed: () => _editCategory(cat),
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                label: const Text('Ubah Kategori'),
                              ),
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: usedCount == 0
                                      ? theme.colorScheme.error
                                      : theme.colorScheme.onSurfaceVariant,
                                ),
                                onPressed: () => _deleteCategory(cat),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 18,
                                ),
                                label: const Text('Hapus'),
                              ),
                            ],
                          ),
                        ),
                      ...jenisList.map((jenis) {
                        final jName = jenis['nama_jenis'] as String;
                        final jCustom = (jenis['is_custom'] as int?) == 1;
                        final jUsed = (jenis['jumlah_dokumen'] as int?) ?? 0;

                        return ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.only(
                            left: 24,
                            right: 8,
                          ),
                          title: Text(jName),
                          subtitle: Text(
                            jCustom ? '$jUsed dokumen' : 'Bawaan • $jUsed dokumen',
                          ),
                          trailing: jCustom
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: 'Ubah',
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                      ),
                                      onPressed: () => _editJenis(cat, jenis),
                                    ),
                                    IconButton(
                                      tooltip: jUsed > 0
                                          ? 'Masih dipakai dokumen'
                                          : 'Hapus',
                                      icon: Icon(
                                        Icons.delete_outline,
                                        size: 18,
                                        color: jUsed == 0
                                            ? theme.colorScheme.error
                                            : theme.colorScheme.onSurfaceVariant,
                                      ),
                                      onPressed: () => _deleteJenis(jenis),
                                    ),
                                  ],
                                )
                              : const SizedBox(width: 8),
                        );
                      }),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                          child: TextButton.icon(
                            onPressed: () => _addJenis(cat),
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('+ Tambah baru'),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
