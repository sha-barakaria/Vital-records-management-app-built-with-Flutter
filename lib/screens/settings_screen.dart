import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../auth.dart';
import '../db.dart';
import 'manage_categories_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _nameFormKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  bool _isSavingNama = false;

  final _pinFormKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _newPinController = TextEditingController();
  final _confirmPinController = TextEditingController();

  bool _hidePassword = true;
  bool _hideNew = true;
  bool _hideConfirm = true;
  bool _isVerifyingPassword = false;
  bool _passwordVerified = false;
  bool _isSaving = false;
  String? _passwordError;

  @override
  void initState() {
    super.initState();
    _loadNama();
  }

  Future<void> _loadNama() async {
    try {
      final pengguna = await AppDatabase.instance.getPengguna();
      if (!mounted) return;
      _namaController.text = (pengguna?['nama'] as String?)?.trim() ?? '';
    } catch (_) {}
  }

  @override
  void dispose() {
    _namaController.dispose();
    _passwordController.dispose();
    _newPinController.dispose();
    _confirmPinController.dispose();
    super.dispose();
  }

  Future<void> _saveNama() async {
    FocusScope.of(context).unfocus();
    if (!_nameFormKey.currentState!.validate()) return;

    setState(() => _isSavingNama = true);
    try {
      final pengguna = await AppDatabase.instance.getPengguna();
      final idPengguna = pengguna?['id_pengguna'] as int?;
      if (!mounted) return;
      if (idPengguna == null) {
        setState(() => _isSavingNama = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Data pengguna tidak ditemukan.')),
        );
        return;
      }

      final trimmed = _namaController.text.trim();
      await AppDatabase.instance.updateNama(
        idPengguna: idPengguna,
        nama: trimmed,
      );
      if (!mounted) return;
      _namaController.text = trimmed;
      setState(() => _isSavingNama = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama berhasil diubah.')),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSavingNama = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal mengubah nama.')),
      );
    }
  }

  Future<void> _verifyPasswordForPin() async {
    FocusScope.of(context).unfocus();
    final input = _passwordController.text;
    if (input.isEmpty) {
      setState(() => _passwordError = 'Password login wajib diisi');
      return;
    }

    setState(() {
      _isVerifyingPassword = true;
      _passwordError = null;
    });

    try {
      final pengguna = await AppDatabase.instance.getPengguna();
      final storedHash = pengguna?['password_hash'] as String?;
      if (!mounted) return;

      if (storedHash != null && verifySecret(input, storedHash)) {
        _passwordController.clear();
        setState(() {
          _passwordVerified = true;
          _isVerifyingPassword = false;
        });
        return;
      }

      setState(() {
        _passwordError = 'Password login salah';
        _isVerifyingPassword = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _passwordError = 'Gagal memeriksa password. Coba lagi.';
        _isVerifyingPassword = false;
      });
    }
  }

  Future<void> _saveNewPin() async {
    FocusScope.of(context).unfocus();
    if (!_pinFormKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      final pengguna = await AppDatabase.instance.getPengguna();
      final idPengguna = pengguna?['id_pengguna'] as int?;
      if (!mounted) return;
      if (idPengguna == null) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Data pengguna tidak ditemukan.')),
        );
        return;
      }

      final pin6 = _newPinController.text;
      await AppDatabase.instance.updatePins(
        idPengguna: idPengguna,
        pinHash: hashSecret(pin6),
        pin4Hash: hashSecret(pin4FromPin6(pin6)),
      );

      if (!mounted) return;
      _newPinController.clear();
      _confirmPinController.clear();
      setState(() {
        _isSaving = false;
        _passwordVerified = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PIN berhasil disimpan.')),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal menyimpan PIN.')),
      );
    }
  }

  void _cancelPinEdit() {
    _newPinController.clear();
    _confirmPinController.clear();
    _passwordController.clear();
    setState(() {
      _passwordVerified = false;
      _passwordError = null;
    });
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
                key: _nameFormKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Ubah Nama',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _namaController,
                      enabled: !_isSavingNama,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _saveNama(),
                      decoration: const InputDecoration(
                        labelText: 'Nama',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                      validator: validateNama,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _isSavingNama ? null : _saveNama,
                      child: _isSavingNama
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Simpan Nama'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Lupa / Ubah PIN Folder Rahasia',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _passwordVerified
                        ? '4 digit pertama untuk folder Rahasia, 6 digit penuh untuk folder Sangat Rahasia.'
                        : 'Verifikasi password login Anda untuk membuat atau mengubah PIN 6 digit.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (!_passwordVerified) ...[
                    TextField(
                      controller: _passwordController,
                      obscureText: _hidePassword,
                      enabled: !_isVerifyingPassword,
                      textInputAction: TextInputAction.done,
                      onChanged: (_) {
                        if (_passwordError != null) {
                          setState(() => _passwordError = null);
                        }
                      },
                      onSubmitted: (_) => _verifyPasswordForPin(),
                      decoration: InputDecoration(
                        labelText: 'Password Login',
                        errorText: _passwordError,
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          onPressed: () =>
                              setState(() => _hidePassword = !_hidePassword),
                          icon: Icon(
                            _hidePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed:
                          _isVerifyingPassword ? null : _verifyPasswordForPin,
                      child: _isVerifyingPassword
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Verifikasi Password'),
                    ),
                  ] else
                    Form(
                      key: _pinFormKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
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
                                onPressed: () =>
                                    setState(() => _hideNew = !_hideNew),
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
                            onFieldSubmitted: (_) => _saveNewPin(),
                            decoration: InputDecoration(
                              labelText: 'Konfirmasi PIN Baru',
                              border: const OutlineInputBorder(),
                              prefixIcon: const Icon(Icons.pin_outlined),
                              suffixIcon: IconButton(
                                onPressed: () => setState(
                                  () => _hideConfirm = !_hideConfirm,
                                ),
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
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: _isSaving ? null : _saveNewPin,
                            child: _isSaving
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text('Simpan PIN Baru'),
                          ),
                          const SizedBox(height: 4),
                          TextButton(
                            onPressed: _isSaving ? null : _cancelPinEdit,
                            child: const Text('Batal'),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.category_outlined),
              title: const Text('Kelola Kategori & Jenis Dokumen'),
              subtitle: const Text(
                'Tambah, ubah, atau hapus kategori dan jenis buatan Anda.',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const ManageCategoriesScreen(),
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
