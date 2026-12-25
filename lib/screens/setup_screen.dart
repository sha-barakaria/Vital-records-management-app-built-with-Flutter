import 'package:flutter/material.dart';

import '../auth.dart';
import '../db.dart';
import '../widgets/recovery_code_step.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.onSetupComplete});

  final VoidCallback onSetupComplete;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _hidePassword = true;
  bool _hideConfirmPassword = true;
  bool _isSaving = false;
  String? _errorMessage;
  String? _pendingRecoveryCode;

  @override
  void dispose() {
    _namaController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _proceedToRecoveryCode() {
    FocusScope.of(context).unfocus();
    setState(() => _errorMessage = null);

    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _pendingRecoveryCode = generateRecoveryCode();
    });
  }

  Future<void> _completeSetup() async {
    final recoveryCode = _pendingRecoveryCode;
    if (recoveryCode == null) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      final passwordHash = hashSecret(_passwordController.text);
      final recoveryCodeHash = hashSecret(normalizeRecoveryCode(recoveryCode));
      await AppDatabase.instance.insertPengguna(
        nama: _namaController.text.trim(),
        passwordHash: passwordHash,
        recoveryCodeHash: recoveryCodeHash,
      );
      if (!mounted) return;
      widget.onSetupComplete();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal menyimpan pengaturan awal. Coba lagi.';
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final recoveryCode = _pendingRecoveryCode;

    if (recoveryCode != null) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && !_isSaving) {
            setState(() {
              _pendingRecoveryCode = null;
              _errorMessage = null;
            });
          }
        },
        child: Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: RecoveryCodeStep(
                  key: ValueKey(recoveryCode),
                  title: 'Kode Pemulihan',
                  recoveryCode: recoveryCode,
                  confirmButtonLabel: 'Selesaikan Setup',
                  isSaving: _isSaving,
                  errorMessage: _errorMessage,
                  onConfirmed: _completeSetup,
                  onBack: () {
                    setState(() {
                      _pendingRecoveryCode = null;
                      _errorMessage = null;
                    });
                  },
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.folder_copy_rounded,
                    size: 56,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Arsip Vital',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Masukkan nama dan password aplikasi (min. 6 karakter) untuk memulai.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: _namaController,
                    enabled: !_isSaving,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Nama',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    validator: validateNama,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _hidePassword,
                    enabled: !_isSaving,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: 'Password',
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
                    enabled: !_isSaving,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _proceedToRecoveryCode(),
                    decoration: InputDecoration(
                      labelText: 'Konfirmasi Password',
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        onPressed: () {
                          setState(
                            () => _hideConfirmPassword = !_hideConfirmPassword,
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
                        return 'Konfirmasi password wajib diisi';
                      }
                      if (value != _passwordController.text) {
                        return 'Konfirmasi password tidak cocok';
                      }
                      return null;
                    },
                  ),
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _isSaving ? null : _proceedToRecoveryCode,
                    child: const Text('Lanjutkan'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
