import 'dart:io';

import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:open_filex/open_filex.dart';

import '../db.dart';
import '../widgets/level_style.dart';
import '../widgets/pin_dialog.dart';
import 'document_form_screen.dart';

class DocumentDetailScreen extends StatefulWidget {
  const DocumentDetailScreen({super.key, required this.idDokumen});

  final int idDokumen;

  @override
  State<DocumentDetailScreen> createState() => _DocumentDetailScreenState();
}

class _DocumentDetailScreenState extends State<DocumentDetailScreen>
    with WidgetsBindingObserver {
  bool _loading = true;
  Map<String, Object?>? _doc;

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
        (_doc?['level_kerahasiaan'] as int?) == 2 &&
        (ModalRoute.of(context)?.isCurrent ?? false)) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Future<void> _loadData() async {
    try {
      final doc = await AppDatabase.instance.getDokumenDetail(widget.idDokumen);
      if (doc == null) {
        if (!mounted) return;
        Navigator.of(context).pop(true);
        return;
      }
      if (!mounted) return;
      setState(() {
        _doc = doc;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal memuat detail dokumen.')),
      );
    }
  }

  Future<void> _editDocument() async {
    final doc = _doc;
    if (doc == null) return;
    final level = doc['level_kerahasiaan'] as int;

    final allowed = await ensurePinForLevel(
      context,
      level,
      title: 'Ubah Dokumen',
    );
    if (!allowed || !mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DocumentFormScreen(existingDocument: doc),
      ),
    );
    if (!mounted) return;
    await _loadData();
  }

  Future<void> _moveDocument() async {
    final doc = _doc;
    if (doc == null) return;
    final currentFolderId = doc['id_folder'] as int;
    final currentLevel = doc['level_kerahasiaan'] as int;

    final allowedSource = await ensurePinForLevel(
      context,
      currentLevel,
      title: 'Pindahkan Dokumen',
    );
    if (!allowedSource || !mounted) return;

    final allFolders = await AppDatabase.instance.getFoldersWithCount();
    final targetOptions = allFolders
        .where((f) => f['id_folder'] != currentFolderId)
        .toList();
    if (!mounted) return;

    if (targetOptions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada folder tujuan lain.')),
      );
      return;
    }

    final selectedFolder = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pindahkan ke Folder'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: targetOptions.length,
            itemBuilder: (_, index) {
              final folder = targetOptions[index];
              final lvl = folder['level_kerahasiaan'] as int;
              return ListTile(
                leading: Icon(levelIcon(lvl), color: levelAccentColor(lvl)),
                title: Text(folder['nama_folder'] as String),
                subtitle: Text(levelLabel(lvl)),
                onTap: () => Navigator.of(ctx).pop(folder),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
        ],
      ),
    );
    if (selectedFolder == null || !mounted) return;

    final targetLevel = selectedFolder['level_kerahasiaan'] as int;
    final allowedTarget = await ensurePinForLevel(
      context,
      targetLevel,
      title: 'Pindah ke Folder ${levelLabel(targetLevel)}',
    );
    if (!allowedTarget || !mounted) return;

    try {
      await AppDatabase.instance.moveDokumen(
        idDokumen: widget.idDokumen,
        targetFolderId: selectedFolder['id_folder'] as int,
      );
      if (!mounted) return;
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Dokumen dipindahkan ke "${selectedFolder['nama_folder']}".',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal memindahkan dokumen.')),
      );
    }
  }

  Future<void> _deleteDocument() async {
    final doc = _doc;
    if (doc == null) return;
    final level = doc['level_kerahasiaan'] as int;

    final allowed = await ensurePinForLevel(
      context,
      level,
      title: 'Hapus Dokumen',
    );
    if (!allowed || !mounted) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Dokumen?'),
        content: Text(
          'Dokumen "${doc['nama_dokumen']}" dan file lampirannya akan dihapus permanen.',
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
      final paths = await AppDatabase.instance.deleteDokumen(widget.idDokumen);
      await LampiranStorage.deleteFilesIfExist(paths);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal menghapus dokumen.')),
      );
    }
  }

  Future<void> _openPdf(String path) async {
    final file = File(path);
    if (!await file.exists()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('File PDF tidak ditemukan.')),
      );
      return;
    }
    final result = await OpenFilex.open(path, type: 'application/pdf');
    if (!mounted) return;
    if (result.type != ResultType.done) {
      final msg = result.type == ResultType.noAppToOpen
          ? 'Tidak ada aplikasi untuk membuka file PDF.'
          : 'Gagal membuka PDF: ${result.message}';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _downloadImageToGallery(String path) async {
    final file = File(path);
    if (!await file.exists()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('File foto tidak ditemukan.')),
      );
      return;
    }
    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Download ke Galeri?'),
        content: const Text(
          'Salinan foto yang disimpan ke galeri tidak lagi terlindungi oleh kunci atau PIN Arsip Vital. Lanjutkan?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Download'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await Gal.putImage(path);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto berhasil disimpan ke galeri.')),
      );
    } on GalException catch (e) {
      if (!mounted) return;
      final message = e.type == GalExceptionType.permissionDenied
          ? 'Izin akses galeri ditolak.'
          : 'Gagal menyimpan foto ke galeri.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal menyimpan foto ke galeri.')),
      );
    }
  }

  void _openFullscreenImage(String path, String title, int level) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _FullscreenImageScreen(
          path: path,
          title: title,
          lockOnPause: level == 2,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final doc = _doc;
    final theme = Theme.of(context);

    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Detail Dokumen')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (doc == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Detail Dokumen')),
        body: const Center(child: Text('Dokumen tidak ditemukan.')),
      );
    }

    final level = doc['level_kerahasiaan'] as int;
    final accent = levelAccentColor(level);
    final pathFile = doc['path_file'] as String?;
    final tipeFile = doc['tipe_file'] as String?;
    final isPdf = tipeFile == 'pdf';
    final fileExists = pathFile != null && File(pathFile).existsSync();
    final namaDokumen = doc['nama_dokumen'] as String;
    final keterangan = doc['keterangan'] as String?;
    final mulai = doc['masa_berlaku_mulai'] as String?;
    final selesai = doc['masa_berlaku_selesai'] as String?;

    return Scaffold(
      appBar: AppBar(title: const Text('Detail Dokumen')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            namaDokumen,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Chip(
                avatar: Icon(levelIcon(level), size: 16, color: accent),
                label: Text('${doc['nama_folder']} (${levelLabel(level)})'),
                backgroundColor: levelBackgroundColor(level),
              ),
              if (selesai != null && selesai.isNotEmpty)
                buildExpiryBadge(selesai),
            ],
          ),
          const SizedBox(height: 16),
          Card(
            clipBehavior: Clip.antiAlias,
            child: !fileExists
                ? const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: Text('File lampiran tidak ditemukan di penyimpanan.'),
                    ),
                  )
                : isPdf
                ? Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Icon(
                          Icons.picture_as_pdf_rounded,
                          size: 56,
                          color: Colors.red.shade700,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          doc['nama_file'] as String? ?? 'Lampiran PDF',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: () => _openPdf(pathFile),
                          icon: const Icon(Icons.open_in_new),
                          label: const Text('Buka PDF'),
                        ),
                      ],
                    ),
                  )
                : Column(
                    children: [
                      SizedBox(
                        height: 280,
                        width: double.infinity,
                        child: Container(
                          color: Colors.black12,
                          child: InteractiveViewer(
                            minScale: 1,
                            maxScale: 5,
                            child: Image.file(
                              File(pathFile),
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          children: [
                            TextButton.icon(
                              onPressed: () => _openFullscreenImage(
                                pathFile,
                                namaDokumen,
                                level,
                              ),
                              icon: const Icon(Icons.fullscreen),
                              label: const Text('Layar Penuh (Zoom)'),
                            ),
                            TextButton.icon(
                              onPressed: () =>
                                  _downloadImageToGallery(pathFile),
                              icon: const Icon(Icons.download_outlined),
                              label: const Text('Download ke Galeri'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _MetaRow(label: 'Kategori', value: doc['nama_kategori'] as String),
                  _MetaRow(label: 'Jenis', value: doc['nama_jenis'] as String),
                  _MetaRow(
                    label: 'Ditambahkan',
                    value: formatTanggal(doc['tanggal_ditambahkan'] as String?),
                  ),
                  _MetaRow(
                    label: 'Berlaku Mulai',
                    value: formatTanggal(mulai),
                  ),
                  _MetaRow(
                    label: 'Berlaku Selesai',
                    value: formatTanggal(selesai),
                  ),
                  _MetaRow(
                    label: 'File',
                    value: doc['nama_file'] as String? ?? '-',
                  ),
                  if (keterangan != null && keterangan.isNotEmpty)
                    _MetaRow(label: 'Keterangan', value: keterangan),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed: _editDocument,
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Ubah'),
              ),
              OutlinedButton.icon(
                onPressed: _moveDocument,
                icon: const Icon(Icons.drive_file_move_outlined),
                label: const Text('Pindahkan Folder'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                ),
                onPressed: _deleteDocument,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Hapus'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

class _FullscreenImageScreen extends StatefulWidget {
  const _FullscreenImageScreen({
    required this.path,
    required this.title,
    required this.lockOnPause,
  });

  final String path;
  final String title;
  final bool lockOnPause;

  @override
  State<_FullscreenImageScreen> createState() => _FullscreenImageScreenState();
}

class _FullscreenImageScreenState extends State<_FullscreenImageScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    if (widget.lockOnPause) {
      WidgetsBinding.instance.addObserver(this);
    }
  }

  @override
  void dispose() {
    if (widget.lockOnPause) {
      WidgetsBinding.instance.removeObserver(this);
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused &&
        widget.lockOnPause &&
        (ModalRoute.of(context)?.isCurrent ?? false)) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(widget.title),
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 1,
          maxScale: 5,
          child: Image.file(File(widget.path)),
        ),
      ),
    );
  }
}
