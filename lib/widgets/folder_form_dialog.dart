import 'package:flutter/material.dart';

import '../db.dart';
import 'level_style.dart';
import 'pin_dialog.dart';

Future<bool> showFolderFormDialog(
  BuildContext context, {
  Map<String, Object?>? existingFolder,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _FolderFormDialog(existingFolder: existingFolder),
  );
  return saved == true;
}

class _FolderFormDialog extends StatefulWidget {
  const _FolderFormDialog({this.existingFolder});

  final Map<String, Object?>? existingFolder;

  @override
  State<_FolderFormDialog> createState() => _FolderFormDialogState();
}

class _FolderFormDialogState extends State<_FolderFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late int _level;
  bool _isSaving = false;
  String? _errorMessage;

  bool get _isEdit => widget.existingFolder != null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.existingFolder?['nama_folder'] as String? ?? '',
    );
    _level = (widget.existingFolder?['level_kerahasiaan'] as int?) ?? 0;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _errorMessage = null);
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      if (isSecretLevel(_level)) {
        final hasPin = await AppDatabase.instance.hasPin();
        if (!mounted) return;
        if (!hasPin) {
          final created = await showCreatePinDialog(context);
          if (!mounted) return;
          if (!created) {
            setState(() => _isSaving = false);
            return;
          }
        }
      }

      if (_isEdit) {
        await AppDatabase.instance.updateFolder(
          idFolder: widget.existingFolder!['id_folder'] as int,
          namaFolder: _nameController.text,
          levelKerahasiaan: _level,
        );
      } else {
        final pengguna = await AppDatabase.instance.getPengguna();
        final idPengguna = pengguna?['id_pengguna'] as int?;
        if (idPengguna == null) {
          throw StateError('Pengguna belum terdaftar');
        }
        await AppDatabase.instance.insertFolder(
          idPengguna: idPengguna,
          namaFolder: _nameController.text,
          levelKerahasiaan: _level,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal menyimpan folder. Coba lagi.';
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: Text(_isEdit ? 'Ubah Folder' : 'Tambah Folder'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _nameController,
                enabled: !_isSaving,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nama Folder',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Nama folder wajib diisi';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: _level,
                decoration: const InputDecoration(
                  labelText: 'Level Kerahasiaan',
                  border: OutlineInputBorder(),
                ),
                items: [0, 1, 2].map((lvl) {
                  return DropdownMenuItem<int>(
                    value: lvl,
                    child: Row(
                      children: [
                        Icon(
                          levelIcon(lvl),
                          size: 18,
                          color: levelAccentColor(lvl),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            levelLabel(lvl),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: _isSaving
                    ? null
                    : (val) {
                        if (val != null) setState(() => _level = val);
                      },
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Text(
                  _errorMessage!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(false),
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
