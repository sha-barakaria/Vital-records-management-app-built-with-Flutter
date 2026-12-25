import 'package:flutter/material.dart';

import '../auth.dart';
import '../db.dart';
import 'forgot_password_screen.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({
    super.key,
    required this.onUnlocked,
    required this.onDataReset,
  });

  final VoidCallback onUnlocked;
  final VoidCallback onDataReset;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final _passwordController = TextEditingController();

  bool _hidePassword = true;
  bool _isChecking = false;
  String? _errorText;
  String _nama = '';

  @override
  void initState() {
    super.initState();
    _loadNama();
  }

  Future<void> _loadNama() async {
    try {
      final pengguna = await AppDatabase.instance.getPengguna();
      if (!mounted) return;
      setState(() {
        _nama = (pengguna?['nama'] as String?)?.trim() ?? '';
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final input = _passwordController.text;
    if (input.isEmpty) {
      setState(() => _errorText = 'Password wajib diisi');
      return;
    }

    setState(() {
      _isChecking = true;
      _errorText = null;
    });

    try {
      final pengguna = await AppDatabase.instance.getPengguna();
      final storedHash = pengguna?['password_hash'] as String?;
      if (!mounted) return;

      if (storedHash != null && verifySecret(input, storedHash)) {
        widget.onUnlocked();
        return;
      }

      setState(() {
        _errorText = 'Password salah';
        _isChecking = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorText = 'Gagal memeriksa password. Coba lagi.';
        _isChecking = false;
      });
    }
  }

  Future<void> _openForgotPassword() async {
    final result = await Navigator.of(context).push<ForgotPasswordResult>(
      MaterialPageRoute(builder: (_) => const ForgotPasswordScreen()),
    );
    if (!mounted) return;
    if (result == ForgotPasswordResult.dataReset) {
      widget.onDataReset();
    } else if (result == ForgotPasswordResult.passwordReset) {
      _passwordController.clear();
      setState(() => _errorText = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password dan kode pemulihan berhasil diperbarui.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final greeting = _nama.isNotEmpty ? 'Halo, $_nama' : 'Arsip Vital';

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Image.asset(
                  'assets/images/logo_unair.png',
                  width: 120,
                  height: 120,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 12),
                Text(
                  greeting,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Masukkan password untuk membuka arsip Anda.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _passwordController,
                  obscureText: _hidePassword,
                  enabled: !_isChecking,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) {
                    if (_errorText != null) {
                      setState(() => _errorText = null);
                    }
                  },
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: 'Password',
                    errorText: _errorText,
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
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _isChecking ? null : _submit,
                  child: _isChecking
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Masuk'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _isChecking ? null : _openForgotPassword,
                  child: const Text('Lupa sandi?'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
