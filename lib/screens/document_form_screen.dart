import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../db.dart';
import '../widgets/level_style.dart';
import '../widgets/pin_dialog.dart';
import 'manage_categories_screen.dart';

const int _addNewSentinel = -1;

class DocumentFormScreen extends StatefulWidget {
  const DocumentFormScreen({
    super.key,
    this.initialFolderId,
    this.existingDocument,
  });

  final int? initialFolderId;
  final Map<String, Object?>? existingDocument;

  @override
  State<DocumentFormScreen> createState() => _DocumentFormScreenState();
}

class _DocumentFormScreenState extends State<DocumentFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  final _keteranganController = TextEditingController();

  bool _loading = true;
  bool _isSaving = false;

  List<Map<String, Object?>> _kategoriList = [];
  List<Map<String, Object?>> _jenisList = [];
  List<Map<String, Object?>> _folderList = [];

  int? _selectedKategoriId;
  int? _selectedJenisId;
  int? _selectedFolderId;
  DateTime? _tanggalMulai;
  DateTime? _tanggalSelesai;

  PlatformFile? _pickedFile;
  String? _existingFileName;
  String? _existingFileType;

  String? _dateError;
  String? _fileError;

  bool get _isEdit => widget.existingDocument != null;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  @override
  void dispose() {
    _namaController.dispose();
    _keteranganController.dispose();
    super.dispose();
  }

  Future<void> _initData() async {
    try {
      final kategori = await AppDatabase.instance.getKategoriList();
      final folders = await AppDatabase.instance.getFoldersWithCount();

      final existing = widget.existingDocument;
      List<Map<String, Object?>> jenis = [];
      int? katId;
      int? jenId;
      int? folId = widget.initialFolderId;

      if (existing != null) {
        _namaController.text = existing['nama_dokumen'] as String? ?? '';
        _keteranganController.text = existing['keterangan'] as String? ?? '';
        katId = existing['id_kategori'] as int?;
        jenId = existing['id_jenis'] as int?;
        folId = existing['id_folder'] as int?;
        _tanggalMulai = parseIsoDate(existing['masa_berlaku_mulai'] as String?);
        _tanggalSelesai = parseIsoDate(existing['masa_berlaku_selesai'] as String?);
        _existingFileName = existing['nama_file'] as String?;
        _existingFileType = existing['tipe_file'] as String?;
        if (katId != null) {
          jenis = await AppDatabase.instance.getJenisByKategori(katId);
        }
      }

      if (!mounted) return;
      setState(() {
        _kategoriList = kategori;
        _folderList = folders;
        _jenisList = jenis;
        _selectedKategoriId = katId;
        _selectedJenisId = jenId;
        _selectedFolderId = folders.any((f) => f['id_folder'] == folId)
            ? folId
            : null;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal memuat data formulir.')),
      );
    }
  }

  String? _selectedKategoriName() {
    for (final row in _kategoriList) {
      if (row['id_kategori'] == _selectedKategoriId) {
        return row['nama_kategori'] as String?;
      }
    }
    return null;
  }

  Future<void> _onKategoriChanged(int? kategoriId) async {
    if (kategoriId == _addNewSentinel) {
      final newId = await showCategoryFormDialog(context);
      if (newId == null || !mounted) {
        setState(() {});
        return;
      }
      final kategori = await AppDatabase.instance.getKategoriList();
      final jenis = await AppDatabase.instance.getJenisByKategori(newId);
      if (!mounted) return;
      setState(() {
        _kategoriList = kategori;
        _selectedKategoriId = newId;
        _selectedJenisId = null;
        _jenisList = jenis;
      });
      return;
    }

    setState(() {
      _selectedKategoriId = kategoriId;
      _selectedJenisId = null;
      _jenisList = [];
    });
    if (kategoriId == null) return;
    final jenis = await AppDatabase.instance.getJenisByKategori(kategoriId);
    if (!mounted) return;
    setState(() => _jenisList = jenis);
  }

  Future<void> _onJenisChanged(int? jenisId) async {
    final kategoriId = _selectedKategoriId;
    if (jenisId == _addNewSentinel) {
      if (kategoriId == null) return;
      final newId = await showJenisFormDialog(
        context,
        idKategori: kategoriId,
        namaKategori: _selectedKategoriName(),
      );
      if (newId == null || !mounted) {
        setState(() {});
        return;
      }
      final jenis = await AppDatabase.instance.getJenisByKategori(kategoriId);
      if (!mounted) return;
      setState(() {
        _jenisList = jenis;
        _selectedJenisId = newId;
      });
      return;
    }

    setState(() => _selectedJenisId = jenisId);
  }

  Future<void> _openManageCategories() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ManageCategoriesScreen()),
    );
    if (!mounted) return;
    final kategori = await AppDatabase.instance.getKategoriList();
    int? katId = _selectedKategoriId;
    if (katId != null && !kategori.any((k) => k['id_kategori'] == katId)) {
      katId = null;
    }
    List<Map<String, Object?>> jenis = [];
    int? jenId = _selectedJenisId;
    if (katId != null) {
      jenis = await AppDatabase.instance.getJenisByKategori(katId);
      if (jenId != null && !jenis.any((j) => j['id_jenis'] == jenId)) {
        jenId = null;
      }
    } else {
      jenId = null;
    }
    if (!mounted) return;
    setState(() {
      _kategoriList = kategori;
      _selectedKategoriId = katId;
      _jenisList = jenis;
      _selectedJenisId = jenId;
    });
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart
        ? (_tanggalMulai ?? DateTime.now())
        : (_tanggalSelesai ?? _tanggalMulai ?? DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1950),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _tanggalMulai = picked;
      } else {
        _tanggalSelesai = picked;
      }
      _dateError = null;
    });
  }

  Future<void> _pickFile() async {
    try {
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['jpg', 'jpeg', 'png', 'pdf'],
      );
      if (picked == null || !mounted) return;

      final ext = LampiranStorage.normalizedExtension(picked.name);
      if (ext == null) {
        setState(() {
          _pickedFile = null;
          _fileError = 'Format file harus JPG, PNG, atau PDF';
        });
        return;
      }

      setState(() {
        _pickedFile = picked;
        _fileError = null;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal memilih file.')),
      );
    }
  }

  Map<String, Object?>? _folderById(int? id) {
    if (id == null) return null;
    for (final folder in _folderList) {
      if (folder['id_folder'] == id) return folder;
    }
    return null;
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();

    final formValid = _formKey.currentState!.validate();

    String? dateError;
    if (_tanggalMulai != null &&
        _tanggalSelesai != null &&
        _tanggalSelesai!.isBefore(_tanggalMulai!)) {
      dateError = 'Tanggal selesai tidak boleh sebelum tanggal mulai';
    }

    String? fileError;
    if (!_isEdit && _pickedFile == null) {
      fileError = 'File lampiran wajib dipilih';
    }

    setState(() {
      _dateError = dateError;
      _fileError = fileError;
    });

    if (!formValid || dateError != null || fileError != null) return;

    final targetFolder = _folderById(_selectedFolderId);
    if (targetFolder == null) return;

    final targetFolderId = targetFolder['id_folder'] as int;
    final targetLevel = targetFolder['level_kerahasiaan'] as int;
    final originalFolderId = widget.existingDocument?['id_folder'] as int?;

    final needsTargetPin = isSecretLevel(targetLevel) &&
        (!_isEdit || targetFolderId != originalFolderId);
    if (needsTargetPin) {
      final allowed = await ensurePinForLevel(
        context,
        targetLevel,
        title: _isEdit ? 'Pindah ke Folder Rahasia' : 'Simpan ke Folder Rahasia',
      );
      if (!allowed || !mounted) return;
    }

    setState(() => _isSaving = true);
    SavedAttachment? savedAttachment;
    try {
      if (_pickedFile != null) {
        savedAttachment = await LampiranStorage.savePickedFile(_pickedFile!);
      }

      final mulaiIso = _tanggalMulai != null ? toIsoDate(_tanggalMulai!) : null;
      final selesaiIso =
          _tanggalSelesai != null ? toIsoDate(_tanggalSelesai!) : null;

      if (_isEdit) {
        final oldPaths = await AppDatabase.instance.updateDokumen(
          idDokumen: widget.existingDocument!['id_dokumen'] as int,
          idFolder: targetFolderId,
          idJenis: _selectedJenisId!,
          namaDokumen: _namaController.text,
          masaBerlakuMulai: mulaiIso,
          masaBerlakuSelesai: selesaiIso,
          keterangan: _keteranganController.text,
          newAttachment: savedAttachment,
        );
        if (oldPaths.isNotEmpty) {
          await LampiranStorage.deleteFilesIfExist(oldPaths);
        }
      } else {
        await AppDatabase.instance.insertDokumen(
          idFolder: targetFolderId,
          idJenis: _selectedJenisId!,
          namaDokumen: _namaController.text,
          masaBerlakuMulai: mulaiIso,
          masaBerlakuSelesai: selesaiIso,
          keterangan: _keteranganController.text,
          attachment: savedAttachment!,
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (savedAttachment != null) {
        await LampiranStorage.deleteFileIfExists(savedAttachment.pathFile);
      }
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal menyimpan dokumen.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedFileName = _pickedFile?.name ?? _existingFileName;
    final selectedExt = _pickedFile != null
        ? LampiranStorage.normalizedExtension(_pickedFile!.name)
        : _existingFileType;
    final isPdf = selectedExt == 'pdf';

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Ubah Dokumen' : 'Tambah Dokumen'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextFormField(
                    controller: _namaController,
                    enabled: !_isSaving,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nama Dokumen *',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Nama dokumen wajib diisi';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<int>(
                    key: ValueKey('kat_${_selectedKategoriId}_${_kategoriList.length}'),
                    isExpanded: true,
                    initialValue: _selectedKategoriId,
                    decoration: const InputDecoration(
                      labelText: 'Kategori *',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      ..._kategoriList.map((row) {
                        return DropdownMenuItem<int>(
                          value: row['id_kategori'] as int,
                          child: Text(
                            row['nama_kategori'] as String,
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }),
                      DropdownMenuItem<int>(
                        value: _addNewSentinel,
                        child: Text(
                          '+ Tambah baru',
                          style: TextStyle(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    onChanged: _isSaving ? null : _onKategoriChanged,
                    validator: (val) => (val == null || val == _addNewSentinel)
                        ? 'Kategori wajib dipilih'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<int>(
                    key: ValueKey(
                      'jen_${_selectedKategoriId}_${_selectedJenisId}_${_jenisList.length}',
                    ),
                    isExpanded: true,
                    initialValue: _selectedJenisId,
                    decoration: const InputDecoration(
                      labelText: 'Jenis Dokumen *',
                      border: OutlineInputBorder(),
                    ),
                    hint: Text(
                      _selectedKategoriId == null
                          ? 'Pilih kategori terlebih dahulu'
                          : 'Pilih jenis dokumen',
                      overflow: TextOverflow.ellipsis,
                    ),
                    items: _selectedKategoriId == null
                        ? const []
                        : [
                            ..._jenisList.map((row) {
                              return DropdownMenuItem<int>(
                                value: row['id_jenis'] as int,
                                child: Text(
                                  row['nama_jenis'] as String,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }),
                            DropdownMenuItem<int>(
                              value: _addNewSentinel,
                              child: Text(
                                '+ Tambah baru',
                                style: TextStyle(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                    onChanged: (_isSaving || _selectedKategoriId == null)
                        ? null
                        : _onJenisChanged,
                    validator: (val) => (val == null || val == _addNewSentinel)
                        ? 'Jenis dokumen wajib dipilih'
                        : null,
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _isSaving ? null : _openManageCategories,
                      icon: const Icon(Icons.tune_outlined, size: 16),
                      label: const Text('Kelola kategori & jenis'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<int>(
                    isExpanded: true,
                    initialValue: _selectedFolderId,
                    decoration: const InputDecoration(
                      labelText: 'Folder *',
                      border: OutlineInputBorder(),
                    ),
                    items: _folderList.map((row) {
                      final lvl = row['level_kerahasiaan'] as int;
                      return DropdownMenuItem<int>(
                        value: row['id_folder'] as int,
                        child: Row(
                          children: [
                            Icon(
                              levelIcon(lvl),
                              size: 16,
                              color: levelAccentColor(lvl),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${row['nama_folder']} (${levelLabel(lvl)})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: _isSaving
                        ? null
                        : (val) => setState(() => _selectedFolderId = val),
                    validator: (val) =>
                        val == null ? 'Folder wajib dipilih' : null,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _DatePickerField(
                          label: 'Berlaku Mulai',
                          date: _tanggalMulai,
                          onTap: _isSaving ? null : () => _pickDate(isStart: true),
                          onClear: (_isSaving || _tanggalMulai == null)
                              ? null
                              : () => setState(() {
                                    _tanggalMulai = null;
                                    _dateError = null;
                                  }),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _DatePickerField(
                          label: 'Berlaku Selesai',
                          date: _tanggalSelesai,
                          onTap: _isSaving ? null : () => _pickDate(isStart: false),
                          onClear: (_isSaving || _tanggalSelesai == null)
                              ? null
                              : () => setState(() {
                                    _tanggalSelesai = null;
                                    _dateError = null;
                                  }),
                        ),
                      ),
                    ],
                  ),
                  if (_dateError != null) ...[
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Text(
                        _dateError!,
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: _fileError != null
                            ? theme.colorScheme.error
                            : theme.colorScheme.outline,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'File Lampiran (JPG, PNG, PDF) *',
                          style: theme.textTheme.labelLarge,
                        ),
                        const SizedBox(height: 8),
                        if (selectedFileName != null)
                          Row(
                            children: [
                              Icon(
                                isPdf
                                    ? Icons.picture_as_pdf_outlined
                                    : Icons.image_outlined,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  selectedFileName,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          )
                        else
                          Text(
                            'Belum ada file dipilih',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: _isSaving ? null : _pickFile,
                          icon: const Icon(Icons.attach_file),
                          label: Text(
                            selectedFileName == null ? 'Pilih File' : 'Ganti File',
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_fileError != null) ...[
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Text(
                        _fileError!,
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _keteranganController,
                    enabled: !_isSaving,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Keterangan (Opsional)',
                      border: OutlineInputBorder(),
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _isSaving ? null : _save,
                    child: _isSaving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Simpan'),
                  ),
                ],
              ),
            ),
    );
  }
}

class _DatePickerField extends StatelessWidget {
  const _DatePickerField({
    required this.label,
    required this.date,
    required this.onTap,
    required this.onClear,
  });

  final String label;
  final DateTime? date;
  final VoidCallback? onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final text = date != null ? formatTanggal(toIsoDate(date!)) : 'Pilih tanggal';
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          suffixIcon: onClear != null
              ? IconButton(
                  icon: const Icon(Icons.clear, size: 18),
                  onPressed: onClear,
                )
              : const Icon(Icons.calendar_today_outlined, size: 18),
        ),
        child: Text(
          text,
          style: date == null
              ? TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)
              : null,
        ),
      ),
    );
  }
}
