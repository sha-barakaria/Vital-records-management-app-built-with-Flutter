import 'package:flutter/material.dart';

import '../db.dart';
import '../widgets/folder_form_dialog.dart';
import '../widgets/level_style.dart';
import '../widgets/pin_dialog.dart';
import 'document_detail_screen.dart';
import 'folder_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.refreshVersion, required this.onDataChanged});

  final int refreshVersion;
  final VoidCallback onDataChanged;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _loading = true;
  String _nama = '';
  int _folderCount = 0;
  int _dokumenCount = 0;
  List<Map<String, Object?>> _expiringDocs = [];
  List<Map<String, Object?>> _folders = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshVersion != widget.refreshVersion) {
      _loadData();
    }
  }

  Future<void> _loadData() async {
    try {
      final pengguna = await AppDatabase.instance.getPengguna();
      final counts = await AppDatabase.instance.getCounts();
      final expiring = await AppDatabase.instance.getExpiringNormalDokumen();
      final folders = await AppDatabase.instance.getFoldersWithCount();
      if (!mounted) return;
      setState(() {
        _nama = (pengguna?['nama'] as String?)?.trim() ?? '';
        _folderCount = counts.folderCount;
        _dokumenCount = counts.dokumenCount;
        _expiringDocs = expiring;
        _folders = folders;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal memuat data Beranda.')),
      );
    }
  }

  Future<void> _addFolder() async {
    final saved = await showFolderFormDialog(context);
    if (saved) {
      await _loadData();
      widget.onDataChanged();
    }
  }

  Future<void> _openFolder(Map<String, Object?> folder) async {
    final idFolder = folder['id_folder'] as int;
    final level = folder['level_kerahasiaan'] as int;

    final allowed = await ensurePinForLevel(
      context,
      level,
      title: 'Buka Folder ${levelLabel(level)}',
    );
    if (!allowed || !mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FolderDetailScreen(idFolder: idFolder),
      ),
    );
    if (!mounted) return;
    await _loadData();
    widget.onDataChanged();
  }

  Future<void> _editFolder(Map<String, Object?> folder) async {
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
      widget.onDataChanged();
    }
  }

  Future<void> _deleteFolder(Map<String, Object?> folder) async {
    final idFolder = folder['id_folder'] as int;
    final namaFolder = folder['nama_folder'] as String;
    final level = folder['level_kerahasiaan'] as int;
    final docCount = (folder['jumlah_dokumen'] as int?) ?? 0;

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
          'Menghapus folder "$namaFolder" akan ikut menghapus semua dokumen di dalamnya ($docCount dokumen) beserta file lampirannya.',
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
      final paths = await AppDatabase.instance.deleteFolder(idFolder);
      await LampiranStorage.deleteFilesIfExist(paths);
      if (!mounted) return;
      await _loadData();
      widget.onDataChanged();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Folder berhasil dihapus.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal menghapus folder.')),
      );
    }
  }

  Future<void> _openExpiringDocument(Map<String, Object?> doc) async {
    final idDokumen = doc['id_dokumen'] as int;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DocumentDetailScreen(idDokumen: idDokumen),
      ),
    );
    if (!mounted) return;
    await _loadData();
    widget.onDataChanged();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Arsip Vital')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addFolder,
        icon: const Icon(Icons.create_new_folder_outlined),
        label: const Text('Tambah Folder'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                children: [
                  if (_nama.isNotEmpty) ...[
                    Text(
                      'Halo, $_nama',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          label: 'Folder',
                          value: '$_folderCount',
                          icon: Icons.folder_copy_outlined,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _StatCard(
                          label: 'Dokumen',
                          value: '$_dokumenCount',
                          icon: Icons.description_outlined,
                          color: theme.colorScheme.tertiary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Kedaluwarsa / Habis ≤30 Hari',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Hanya menampilkan dokumen dari folder Normal.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_expiringDocs.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          'Tidak ada dokumen Normal yang kedaluwarsa atau segera habis.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                  else
                    ..._expiringDocs.map((doc) {
                      final tanggal = doc['masa_berlaku_selesai'] as String?;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          onTap: () => _openExpiringDocument(doc),
                          leading: Icon(
                            Icons.warning_amber_rounded,
                            color: (daysUntilExpiry(tanggal) ?? 0) < 0
                                ? Colors.red.shade700
                                : Colors.orange.shade800,
                          ),
                          title: Text(doc['nama_dokumen'] as String),
                          subtitle: Text(
                            '${doc['nama_jenis']} • ${doc['nama_folder']}\nBerlaku s.d. ${formatTanggal(tanggal)}',
                          ),
                          isThreeLine: true,
                          trailing: buildExpiryBadge(tanggal),
                        ),
                      );
                    }),
                  const SizedBox(height: 20),
                  Text(
                    'Daftar Folder',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_folders.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            Icon(
                              Icons.folder_off_outlined,
                              size: 40,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(height: 8),
                            const Text('Belum ada folder.'),
                            const SizedBox(height: 4),
                            Text(
                              'Tekan tombol "Tambah Folder" untuk mulai menyimpan dokumen.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ..._folders.map((folder) {
                      final level = folder['level_kerahasiaan'] as int;
                      final count = (folder['jumlah_dokumen'] as int?) ?? 0;
                      final accent = levelAccentColor(level);
                      final bg = levelBackgroundColor(level);

                      return Card(
                        color: bg,
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: accent.withValues(alpha: 0.4)),
                        ),
                        child: ListTile(
                          onTap: () => _openFolder(folder),
                          leading: CircleAvatar(
                            backgroundColor: accent.withValues(alpha: 0.15),
                            foregroundColor: accent,
                            child: Icon(levelIcon(level)),
                          ),
                          title: Text(
                            folder['nama_folder'] as String,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${levelLabel(level)} • $count dokumen',
                            style: TextStyle(color: accent),
                          ),
                          trailing: PopupMenuButton<String>(
                            onSelected: (value) {
                              if (value == 'edit') {
                                _editFolder(folder);
                              } else if (value == 'delete') {
                                _deleteFolder(folder);
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'edit',
                                child: Row(
                                  children: [
                                    Icon(Icons.edit_outlined, size: 18),
                                    SizedBox(width: 8),
                                    Text('Ubah'),
                                  ],
                                ),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    Icon(Icons.delete_outline, size: 18),
                                    SizedBox(width: 8),
                                    Text('Hapus'),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.12),
              foregroundColor: color,
              child: Icon(icon),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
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
