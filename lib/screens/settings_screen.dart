import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../auth.dart';
import '../db.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _oldPinController = TextEditingController();
  final _newPinController = TextEditingController();
  final _confirmPinController = TextEditingController();

  bool _hideOld = true;
  bool _hideNew = true;
  bool _hideConfirm = true;
  bool _isSaving = false;
  String? _oldPinError;

  @override
  void dispose() {
    _oldPinController.dispose();
    _newPinController.dispose();
    _confirmPinController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _oldPinError = null);

    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      final pengguna = await AppDatabase.instance.getPengguna();
      final idPengguna = pengguna?['id_pengguna'] as int?;
      final storedHash = pengguna?['pin_hash'] as String?;

      if (!mounted) return;
      if (idPengguna == null || storedHash == null) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Data pengguna tidak ditemukan.')),
        );
        return;
      }

      if (!verifySecret(_oldPinController.text, storedHash)) {
        setState(() {
          _oldPinError = 'PIN lama salah';
          _isSaving = false;
        });
        return;
      }

      final newHash = hashSecret(_newPinController.text);
      await AppDatabase.instance.updatePinHash(
        idPengguna: idPengguna,
        pinHash: newHash,
      );

      if (!mounted) return;
      _oldPinController.clear();
      _newPinController.clear();
      _confirmPinController.clear();
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PIN berhasil diubah.')),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal mengubah PIN.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pinFormatters = [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(6),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Ubah PIN Folder Rahasia',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _oldPinController,
                      obscureText: _hideOld,
                      enabled: !_isSaving,
                      keyboardType: TextInputType.number,
                      inputFormatters: pinFormatters,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) {
                        if (_oldPinError != null) {
                          setState(() => _oldPinError = null);
                        }
                      },
                      decoration: InputDecoration(
                        labelText: 'PIN Lama',
                        errorText: _oldPinError,
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.pin_outlined),
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _hideOld = !_hideOld),
                          icon: Icon(
                            _hideOld
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                      validator: validatePin,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _newPinController,
                      obscureText: _hideNew,
                      enabled: !_isSaving,
                      keyboardType: TextInputType.number,
                      inputFormatters: pinFormatters,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: 'PIN Baru (6 digit)',
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.pin_outlined),
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _hideNew = !_hideNew),
                          icon: Icon(
                            _hideNew
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                      validator: validatePin,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _confirmPinController,
                      obscureText: _hideConfirm,
                      enabled: !_isSaving,
                      keyboardType: TextInputType.number,
                      inputFormatters: pinFormatters,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: 'Konfirmasi PIN Baru',
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.pin_outlined),
                        suffixIcon: IconButton(
                          onPressed: () =>
                              setState(() => _hideConfirm = !_hideConfirm),
                          icon: Icon(
                            _hideConfirm
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Konfirmasi PIN baru wajib diisi';
                        }
                        if (value != _newPinController.text) {
                          return 'Konfirmasi PIN baru tidak cocok';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _isSaving ? null : _submit,
                      child: _isSaving
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Simpan PIN Baru'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
