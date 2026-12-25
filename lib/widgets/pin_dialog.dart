import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../auth.dart';
import '../db.dart';
import 'level_style.dart';

const int _maxPinAttempts = 5;
const Duration _rahasiaLockoutDuration = Duration(seconds: 30);
const Duration _sangatRahasiaLockoutDuration = Duration(minutes: 5);

Future<bool> ensurePinForLevel(
  BuildContext context,
  int level, {
  String title = 'Verifikasi PIN',
  String? message,
}) async {
  if (!isSecretLevel(level)) return true;

  final configured = await AppDatabase.instance.hasPin();
  if (!context.mounted) return false;
  if (!configured) {
    return showCreatePinDialog(context);
  }

  return showPinDialog(
    context,
    level: level,
    title: title,
    message: message,
  );
}

Future<bool> showPinDialog(
  BuildContext context, {
  int level = 2,
  String title = 'Verifikasi PIN',
  String? message,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _PinDialog(level: level, title: title, message: message),
  );
  return result == true;
}

Future<bool> showCreatePinDialog(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _CreatePinDialog(),
  );
  return result == true;
}

String _formatRemaining(int totalSeconds) {
  if (totalSeconds >= 60) {
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    if (seconds == 0) return '$minutes menit';
    return '$minutes menit $seconds detik';
  }
  return '$totalSeconds detik';
}

class _PinDialog extends StatefulWidget {
  const _PinDialog({
    required this.level,
    required this.title,
    this.message,
  });

  final int level;
  final String title;
  final String? message;

  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  final _pinController = TextEditingController();
  Timer? _countdownTimer;

  bool _loadingState = true;
  bool _hidePin = true;
  bool _isChecking = false;
  bool _use4Digits = false;
  int? _idPengguna;
  String? _storedHash;
  int? _lockedUntilMs;
  int _remainingSeconds = 0;
  String? _errorText;

  bool get _isLockedOut => _remainingSeconds > 0;
  Duration get _lockoutDuration => widget.level == 2
      ? _sangatRahasiaLockoutDuration
      : _rahasiaLockoutDuration;

  @override
  void initState() {
    super.initState();
    _loadPinState();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _loadPinState() async {
    try {
      final pengguna = await AppDatabase.instance.getPengguna();
      if (!mounted) return;
      final idPengguna = pengguna?['id_pengguna'] as int?;
      final pin6Hash = pengguna?['pin_hash'] as String?;
      final pin4Hash = pengguna?['pin4_hash'] as String?;
      final lockCol = widget.level == 2
          ? 'sangat_rahasia_kunci_sampai'
          : 'rahasia_kunci_sampai';
      final lockedUntilMs = pengguna?[lockCol] as int?;

      final hasPin4 = pin4Hash != null && pin4Hash.isNotEmpty;
      final use4 = widget.level == 1 && hasPin4;

      setState(() {
        _idPengguna = idPengguna;
        _use4Digits = use4;
        _storedHash = use4 ? pin4Hash : pin6Hash;
        _lockedUntilMs = lockedUntilMs;
        _loadingState = false;
      });
      _syncLockoutTimer();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingState = false;
        _errorText = 'Gagal memuat status PIN. Coba lagi.';
      });
    }
  }

  void _syncLockoutTimer() {
    _countdownTimer?.cancel();
    final until = _lockedUntilMs;
    if (until == null) {
      if (_remainingSeconds != 0) {
        setState(() => _remainingSeconds = 0);
      }
      return;
    }

    int computeRemaining() {
      final diffMs = until - DateTime.now().millisecondsSinceEpoch;
      if (diffMs <= 0) return 0;
      return (diffMs / 1000).ceil();
    }

    final initial = computeRemaining();
    if (initial <= 0) {
      setState(() {
        _lockedUntilMs = null;
        _remainingSeconds = 0;
      });
      return;
    }

    setState(() => _remainingSeconds = initial);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final left = computeRemaining();
      if (left <= 0) {
        timer.cancel();
        setState(() {
          _lockedUntilMs = null;
          _remainingSeconds = 0;
          _errorText = null;
        });
      } else {
        setState(() => _remainingSeconds = left);
      }
    });
  }

  Future<void> _verify() async {
    if (_loadingState || _isLockedOut) return;
    FocusScope.of(context).unfocus();

    final pin = _pinController.text;
    final validationError = _use4Digits ? validatePin4(pin) : validatePin(pin);
    if (validationError != null) {
      setState(() => _errorText = validationError);
      return;
    }

    final idPengguna = _idPengguna;
    final storedHash = _storedHash;
    if (idPengguna == null || storedHash == null || storedHash.isEmpty) {
      setState(() => _errorText = 'PIN belum diatur.');
      return;
    }

    setState(() {
      _isChecking = true;
      _errorText = null;
    });

    try {
      if (verifySecret(pin, storedHash)) {
        await AppDatabase.instance.resetPinLockout(
          idPengguna: idPengguna,
          level: widget.level,
        );
        if (!mounted) return;
        Navigator.of(context).pop(true);
        return;
      }

      final result = await AppDatabase.instance.recordPinFailure(
        idPengguna: idPengguna,
        level: widget.level,
        maxAttempts: _maxPinAttempts,
        lockoutDuration: _lockoutDuration,
      );
      if (!mounted) return;

      _pinController.clear();
      if (result.lockedUntilMs != null) {
        setState(() {
          _lockedUntilMs = result.lockedUntilMs;
          _isChecking = false;
          _errorText = null;
        });
        _syncLockoutTimer();
      } else {
        final remaining = _maxPinAttempts - result.failedAttempts;
        setState(() {
          _errorText = 'PIN salah (sisa $remaining percobaan)';
          _isChecking = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorText = 'Gagal memeriksa PIN. Coba lagi.';
        _isChecking = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final digitCount = _use4Digits ? 4 : 6;
    final defaultMessage = widget.level == 1
        ? (_use4Digits
              ? 'Folder Rahasia dilindungi. Masukkan 4 digit pertama PIN Anda.'
              : 'Folder Rahasia dilindungi. Masukkan PIN 6 digit (perbarui PIN di Pengaturan untuk mengaktifkan 4 digit).')
        : 'Folder Sangat Rahasia dilindungi. Masukkan PIN 6 digit penuh Anda.';

    return AlertDialog(
      title: Text(widget.title),
      content: _loadingState
          ? const SizedBox(
              height: 64,
              child: Center(child: CircularProgressIndicator()),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(widget.message ?? defaultMessage),
                const SizedBox(height: 12),
                TextField(
                  controller: _pinController,
                  autofocus: !_isLockedOut,
                  obscureText: _hidePin,
                  enabled: !_isChecking && !_isLockedOut,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(digitCount),
                  ],
                  textInputAction: TextInputAction.done,
                  onChanged: (_) {
                    if (_errorText != null) {
                      setState(() => _errorText = null);
                    }
                  },
                  onSubmitted: (_) => _verify(),
                  decoration: InputDecoration(
                    labelText: 'PIN ($digitCount digit)',
                    errorText: _errorText,
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.pin_outlined),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _hidePin = !_hidePin),
                      icon: Icon(
                        _hidePin
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                ),
                if (_isLockedOut) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Terlalu banyak percobaan salah. Coba lagi dalam ${_formatRemaining(_remainingSeconds)}.',
                    style: TextStyle(
                      color: theme.colorScheme.error,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
      actions: [
        TextButton(
          onPressed: _isChecking
              ? null
              : () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: (_loadingState || _isChecking || _isLockedOut)
              ? null
              : _verify,
          child: _isChecking
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Verifikasi'),
        ),
      ],
    );
  }
}

class _CreatePinDialog extends StatefulWidget {
  const _CreatePinDialog();

  @override
  State<_CreatePinDialog> createState() => _CreatePinDialogState();
}

class _CreatePinDialogState extends State<_CreatePinDialog> {
  final _formKey = GlobalKey<FormState>();
  final _pinController = TextEditingController();
  final _confirmPinController = TextEditingController();

  bool _hidePin = true;
  bool _hideConfirm = true;
  bool _isSaving = false;
  String? _errorText;

  @override
  void dispose() {
    _pinController.dispose();
    _confirmPinController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _errorText = null);
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      final pengguna = await AppDatabase.instance.getPengguna();
      final idPengguna = pengguna?['id_pengguna'] as int?;
      if (!mounted) return;
      if (idPengguna == null) {
        setState(() {
          _errorText = 'Data pengguna tidak ditemukan.';
          _isSaving = false;
        });
        return;
      }

      final pin6 = _pinController.text;
      await AppDatabase.instance.updatePins(
        idPengguna: idPengguna,
        pinHash: hashSecret(pin6),
        pin4Hash: hashSecret(pin4FromPin6(pin6)),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorText = 'Gagal menyimpan PIN. Coba lagi.';
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pinFormatters = [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(6),
    ];

    return AlertDialog(
      title: const Text('Buat PIN Folder Rahasia'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Buat satu PIN 6 digit. 4 digit pertama digunakan untuk folder Rahasia, dan 6 digit penuh untuk folder Sangat Rahasia.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _pinController,
                autofocus: true,
                obscureText: _hidePin,
                enabled: !_isSaving,
                keyboardType: TextInputType.number,
                inputFormatters: pinFormatters,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'PIN (6 digit)',
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.pin_outlined),
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _hidePin = !_hidePin),
                    icon: Icon(
                      _hidePin
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
                validator: validatePin,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _confirmPinController,
                obscureText: _hideConfirm,
                enabled: !_isSaving,
                keyboardType: TextInputType.number,
                inputFormatters: pinFormatters,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _save(),
                decoration: InputDecoration(
                  labelText: 'Konfirmasi PIN (6 digit)',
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
                    return 'Konfirmasi PIN wajib diisi';
                  }
                  if (value != _pinController.text) {
                    return 'Konfirmasi PIN tidak cocok';
                  }
                  return null;
                },
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 12),
                Text(
                  _errorText!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving
              ? null
              : () => Navigator.of(context).pop(false),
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
              : const Text('Simpan PIN'),
        ),
      ],
    );
  }
}
