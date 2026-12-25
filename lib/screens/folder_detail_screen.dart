import 'package:flutter/material.dart';

import '../db.dart';
import '../widgets/folder_form_dialog.dart';
import '../widgets/level_style.dart';
import '../widgets/pin_dialog.dart';
import 'document_detail_screen.dart';
import 'document_form_screen.dart';

class FolderDetailScreen extends StatefulWidget {
  const FolderDetailScreen({super.key, required this.idFolder});

  final int idFolder;

  @override
  State<FolderDetailScreen> createState() => _FolderDetailScreenState();
}

class _FolderDetailScreenState extends State<FolderDetailScreen>
    with WidgetsBindingObserver {
  bool _loading = true;
  Map<String, Object?>? _folder;
  List<Map<String, Object?>> _documents = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadData();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused &&
        (_folder?['level_kerahasiaan'] as int?) == 2 &&
        (ModalRoute.of(context)?.isCurrent ?? false)) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Future<void> _loadData() async {
    try {
      final folder = await AppDatabase.instance.getFolderById(widget.idFolder);
      if (folder == null) {
        if (!mounted) return;
        Navigator.of(context).pop();
        return;
      }
      final docs = await AppDatabase.instance.getDokumenByFolder(widget.idFolder);
      if (!mounted) return;
      setState(() {
        _folder = folder;
        _documents = docs;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal memuat isi folder.')),
      );
    }
  }

  Future<void> _addDocument() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DocumentFormScreen(initialFolderId: widget.idFolder),
      ),
    );
    if (!mounted) return;
    await _loadData();
  }

  Future<void> _openDocument(Map<String, Object?> doc) async {
    final folder = _folder;
    if (folder == null) return;
    final level = folder['level_kerahasiaan'] as int;

    final allowed = await ensurePinForLevel(
      context,
      level,
      title: 'Buka Dokumen',
    );
    if (!allowed || !mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DocumentDetailScreen(
          idDokumen: doc['id_dokumen'] as int,
        ),
      ),
    );
    if (!mounted) return;
    await _loadData();
  }

  Future<void> _editFolder() async {
    final folder = _folder;
    if (folder == null) return;
    final level = folder['level_kerahasiaan'] as int;
    final allowed = await ensurePinForLevel(
      context,
      level,
      title: 'Ubah Folder ${levelLabel(level)}',
    );
    if (!allowed || !mounted) return;

    final saved = await showFolderFormDialog(context, existingFolder: folder);
    if (saved && mounted) {
      await _loadData();
    }
  }

  Future<void> _deleteFolder() async {
    final folder = _folder;
    if (folder == null) return;
    final level = folder['level_kerahasiaan'] as int;
    final namaFolder = folder['nama_folder'] as String;

    final allowed = await ensurePinForLevel(
      context,
      level,
      title: 'Hapus Folder ${levelLabel(level)}',
    );
    if (!allowed || !mounted) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Folder?'),
        content: Text(
          'Menghapus folder "$namaFolder" akan ikut menghapus semua dokumen di dalamnya (${_documents.length} dokumen) beserta file lampirannya.',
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
    if (confirm != true || !mounted) return;

    try {
      final paths = await AppDatabase.instance.deleteFolder(widget.idFolder);
      await LampiranStorage.deleteFilesIfExist(paths);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal menghapus folder.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final folder = _folder;
    final level = (folder?['level_kerahasiaan'] as int?) ?? 0;
    final accent = levelAccentColor(level);
    final bg = levelBackgroundColor(level);

    return Scaffold(
      appBar: AppBar(
        title: Text(folder?['nama_folder'] as String? ?? 'Folder'),
        actions: [
          if (folder != null)
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'edit') {
                  _editFolder();
                } else if (value == 'delete') {
                  _deleteFolder();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'edit',
                  child: Row(
                    children: [
                      Icon(Icons.edit_outlined, size: 18),
                      SizedBox(width: 8),
                      Text('Ubah Folder'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline, size: 18),
                      SizedBox(width: 8),
                      Text('Hapus Folder'),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addDocument,
        icon: const Icon(Icons.add),
        label: const Text('Tambah Dokumen'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  color: bg,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    children: [
                      Icon(levelIcon(level), size: 18, color: accent),
                      const SizedBox(width: 8),
                      Text(
                        'Level: ${levelLabel(level)} • ${_documents.length} dokumen',
                        style: TextStyle(
                          color: accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _documents.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'Belum ada dokumen di folder ini.\nTekan "Tambah Dokumen" untuk menambahkan.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                          itemCount: _documents.length,
                          itemBuilder: (ctx, index) {
                            final doc = _documents[index];
                            final isPdf = (doc['tipe_file'] as String?) == 'pdf';
                            final expiry = doc['masa_berlaku_selesai'] as String?;

                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                onTap: () => _openDocument(doc),
                                leading: CircleAvatar(
                                  child: Icon(
                                    isPdf
                                        ? Icons.picture_as_pdf_outlined
                                        : Icons.image_outlined,
                                  ),
                                ),
                                title: Text(
                                  doc['nama_dokumen'] as String,
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                                subtitle: Text(
                                  '${doc['nama_kategori']} • ${doc['nama_jenis']}'
                                  '${expiry != null && expiry.isNotEmpty ? '\nBerlaku s.d. ${formatTanggal(expiry)}' : ''}',
                                ),
                                isThreeLine: expiry != null && expiry.isNotEmpty,
                                trailing: buildExpiryBadge(expiry),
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
