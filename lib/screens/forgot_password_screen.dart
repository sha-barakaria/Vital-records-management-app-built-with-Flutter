import 'package:flutter/material.dart';

import '../auth.dart';
import '../db.dart';
import '../widgets/recovery_code_step.dart';

enum ForgotPasswordResult { passwordReset, dataReset }

enum _ForgotStep { verifyCode, newPassword, confirmNewCode }

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _codeController = TextEditingController();
  final _passwordFormKey = GlobalKey<FormState>();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  _ForgotStep _step = _ForgotStep.verifyCode;
  bool _hidePassword = true;
  bool _hideConfirmPassword = true;
  bool _isBusy = false;
  String? _codeError;
  String? _saveError;
  int? _idPengguna;
  String? _newRecoveryCode;

  @override
  void dispose() {
    _codeController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _verifyRecoveryCode() async {
    FocusScope.of(context).unfocus();
    final input = _codeController.text;
    final validationError = validateRecoveryCode(input);
    if (validationError != null) {
      setState(() => _codeError = validationError);
      return;
    }

    setState(() {
      _isBusy = true;
      _codeError = null;
    });

    try {
      final pengguna = await AppDatabase.instance.getPengguna();
      final idPengguna = pengguna?['id_pengguna'] as int?;
      final storedHash = pengguna?['recovery_code_hash'] as String?;
      if (!mounted) return;

      if (idPengguna == null || storedHash == null || storedHash.isEmpty) {
        setState(() {
          _codeError = 'Kode pemulihan belum tersedia untuk akun ini.';
          _isBusy = false;
        });
        return;
      }

      if (verifySecret(normalizeRecoveryCode(input), storedHash)) {
        setState(() {
          _idPengguna = idPengguna;
          _step = _ForgotStep.newPassword;
          _isBusy = false;
        });
        return;
      }

      setState(() {
        _codeError = 'Kode pemulihan salah';
        _isBusy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _codeError = 'Gagal memeriksa kode pemulihan. Coba lagi.';
        _isBusy = false;
      });
    }
  }

  void _proceedToNewRecoveryCode() {
    FocusScope.of(context).unfocus();
    if (!_passwordFormKey.currentState!.validate()) return;

    setState(() {
      _saveError = null;
      _newRecoveryCode = generateRecoveryCode();
      _step = _ForgotStep.confirmNewCode;
    });
  }

  Future<void> _saveNewPasswordAndCode() async {
    final idPengguna = _idPengguna;
    final newCode = _newRecoveryCode;
    if (idPengguna == null || newCode == null) return;

    setState(() {
      _isBusy = true;
      _saveError = null;
    });

    try {
      final passwordHash = hashSecret(_newPasswordController.text);
      final recoveryCodeHash = hashSecret(normalizeRecoveryCode(newCode));
      await AppDatabase.instance.updatePasswordAndRecoveryHash(
        idPengguna: idPengguna,
        passwordHash: passwordHash,
        recoveryCodeHash: recoveryCodeHash,
      );
      if (!mounted) return;
      Navigator.of(context).pop(ForgotPasswordResult.passwordReset);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saveError = 'Gagal menyimpan password baru. Coba lagi.';
        _isBusy = false;
      });
    }
  }

  Future<void> _confirmAndResetAllData() async {
    final firstConfirm = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Semua Data?'),
        content: const Text(
          'Jika kode pemulihan hilang, Anda harus mereset aplikasi. '
          'Semua akun, folder, dokumen, dan lampiran akan dihapus permanen.',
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
            child: const Text('Lanjutkan'),
          ),
        ],
      ),
    );
    if (firstConfirm != true || !mounted) return;

    final secondConfirm = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfirmasi Terakhir'),
        content: const Text(
          'Tindakan ini tidak dapat dibatalkan. Yakin ingin menghapus semua data '
          'dan memulai ulang dari awal?',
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
            child: const Text('Hapus Semua Data'),
          ),
        ],
      ),
    );
    if (secondConfirm != true || !mounted) return;

    setState(() => _isBusy = true);
    try {
      await AppDatabase.instance.resetAllData();
      if (!mounted) return;
      Navigator.of(context).pop(ForgotPasswordResult.dataReset);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isBusy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal mereset data. Coba lagi.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PopScope(
      canPop: _step != _ForgotStep.confirmNewCode && !_isBusy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step == _ForgotStep.confirmNewCode && !_isBusy) {
          setState(() {
            _step = _ForgotStep.newPassword;
            _saveError = null;
          });
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Lupa Sandi')),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: switch (_step) {
                _ForgotStep.verifyCode => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      Icons.lock_reset_rounded,
                      size: 48,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Masukkan Kode Pemulihan',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Masukkan kode pemulihan yang Anda simpan saat setup untuk membuat password baru.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 24),
                    TextField(
                      controller: _codeController,
                      enabled: !_isBusy,
                      textCapitalization: TextCapitalization.characters,
                      autocorrect: false,
                      enableSuggestions: false,
                      textInputAction: TextInputAction.done,
                      onChanged: (_) {
                        if (_codeError != null) {
                          setState(() => _codeError = null);
                        }
                      },
                      onSubmitted: (_) => _verifyRecoveryCode(),
                      decoration: InputDecoration(
                        labelText: 'Kode Pemulihan',
                        hintText: 'XXXX-XXXX-XXXX-XXXX',
                        errorText: _codeError,
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.key_outlined),
                      ),
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _isBusy ? null : _verifyRecoveryCode,
                      child: _isBusy
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Verifikasi Kode'),
                    ),
                    const SizedBox(height: 24),
                    const Divider(),
                    const SizedBox(height: 8),
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: theme.colorScheme.error,
                      ),
                      onPressed: _isBusy ? null : _confirmAndResetAllData,
                      child: const Text('Kode hilang? Reset semua data'),
                    ),
                  ],
                ),
                _ForgotStep.newPassword => Form(
                  key: _passwordFormKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(
                        Icons.password_rounded,
                        size: 48,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Buat Password Baru',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Setelah ini Anda akan menerima kode pemulihan baru yang wajib dikonfirmasi sebelum perubahan disimpan.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 24),
                      TextFormField(
                        controller: _newPasswordController,
                        obscureText: _hidePassword,
                        enabled: !_isBusy,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: 'Password Baru',
                          border: const OutlineInputBorder(),
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            onPressed: () {
                              setState(() => _hidePassword = !_hidePassword);
                            },
                            icon: Icon(
                              _hidePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: validatePassword,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _confirmPasswordController,
                        obscureText: _hideConfirmPassword,
                        enabled: !_isBusy,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _proceedToNewRecoveryCode(),
                        decoration: InputDecoration(
                          labelText: 'Konfirmasi Password Baru',
                          border: const OutlineInputBorder(),
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            onPressed: () {
                              setState(
                                () => _hideConfirmPassword =
                                    !_hideConfirmPassword,
                              );
                            },
                            icon: Icon(
                              _hideConfirmPassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Konfirmasi password baru wajib diisi';
                          }
                          if (value != _newPasswordController.text) {
                            return 'Konfirmasi password baru tidak cocok';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _isBusy ? null : _proceedToNewRecoveryCode,
                        child: const Text('Lanjutkan'),
                      ),
                    ],
                  ),
                ),
                _ForgotStep.confirmNewCode => RecoveryCodeStep(
                  key: ValueKey(_newRecoveryCode),
                  title: 'Kode Pemulihan Baru',
                  recoveryCode: _newRecoveryCode!,
                  confirmButtonLabel: 'Simpan Password & Kode Baru',
                  isSaving: _isBusy,
                  errorMessage: _saveError,
                  onConfirmed: _saveNewPasswordAndCode,
                  onBack: () {
                    setState(() {
                      _step = _ForgotStep.newPassword;
                      _saveError = null;
                    });
                  },
                ),
              },
            ),
          ),
        ),
      ),
    );
  }
}
