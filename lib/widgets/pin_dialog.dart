import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../auth.dart';
import '../db.dart';
import 'level_style.dart';

Future<bool> ensurePinForLevel(
  BuildContext context,
  int level, {
  String title = 'Verifikasi PIN',
  String? message,
}) async {
  if (!isSecretLevel(level)) return true;
  return showPinDialog(
    context,
    title: title,
    message:
        message ??
        'Folder ${levelLabel(level)} dilindungi. Masukkan PIN 6 digit untuk melanjutkan.',
  );
}

Future<bool> showPinDialog(
  BuildContext context, {
  String title = 'Verifikasi PIN',
  String? message,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _PinDialog(title: title, message: message),
  );
  return result == true;
}

class _PinDialog extends StatefulWidget {
  const _PinDialog({required this.title, this.message});

  final String title;
  final String? message;

  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  final _pinController = TextEditingController();
  bool _hidePin = true;
  bool _isChecking = false;
  String? _errorText;

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    FocusScope.of(context).unfocus();
    final pin = _pinController.text;
    final validationError = validatePin(pin);
    if (validationError != null) {
      setState(() => _errorText = validationError);
      return;
    }

    setState(() {
      _isChecking = true;
      _errorText = null;
    });

    try {
      final pengguna = await AppDatabase.instance.getPengguna();
      final storedHash = pengguna?['pin_hash'] as String?;
      if (!mounted) return;

      if (storedHash != null && verifySecret(pin, storedHash)) {
        Navigator.of(context).pop(true);
        return;
      }

      setState(() {
        _errorText = 'PIN salah';
        _isChecking = false;
      });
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
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.message != null) ...[
            Text(widget.message!),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _pinController,
            autofocus: true,
            obscureText: _hidePin,
            enabled: !_isChecking,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            textInputAction: TextInputAction.done,
            onChanged: (_) {
              if (_errorText != null) {
                setState(() => _errorText = null);
              }
            },
            onSubmitted: (_) => _verify(),
            decoration: InputDecoration(
              labelText: 'PIN (6 digit)',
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
          onPressed: _isChecking ? null : _verify,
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
