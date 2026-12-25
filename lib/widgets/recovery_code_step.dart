import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../auth.dart';

class RecoveryCodeStep extends StatefulWidget {
  const RecoveryCodeStep({
    super.key,
    required this.title,
    required this.recoveryCode,
    required this.confirmButtonLabel,
    required this.onConfirmed,
    this.onBack,
    this.isSaving = false,
    this.errorMessage,
  });

  final String title;
  final String recoveryCode;
  final String confirmButtonLabel;
  final VoidCallback onConfirmed;
  final VoidCallback? onBack;
  final bool isSaving;
  final String? errorMessage;

  @override
  State<RecoveryCodeStep> createState() => _RecoveryCodeStepState();
}

class _RecoveryCodeStepState extends State<RecoveryCodeStep> {
  final _inputController = TextEditingController();
  String? _inputError;

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  Future<void> _copyCode() async {
    await Clipboard.setData(ClipboardData(text: widget.recoveryCode));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Kode pemulihan disalin.')),
    );
  }

  void _verifyAndProceed() {
    FocusScope.of(context).unfocus();
    final typed = _inputController.text;
    final validationError = validateRecoveryCode(typed);
    if (validationError != null) {
      setState(() => _inputError = validationError);
      return;
    }

    if (normalizeRecoveryCode(typed) !=
        normalizeRecoveryCode(widget.recoveryCode)) {
      setState(() => _inputError = 'Kode pemulihan tidak cocok');
      return;
    }

    setState(() => _inputError = null);
    widget.onConfirmed();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(
          Icons.key_rounded,
          size: 48,
          color: theme.colorScheme.primary,
        ),
        const SizedBox(height: 12),
        Text(
          widget.title,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: theme.colorScheme.tertiaryContainer.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: theme.colorScheme.tertiary.withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: theme.colorScheme.onTertiaryContainer,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Screenshot atau catat, simpan di folder terkunci. Jangan dibagikan.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onTertiaryContainer,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Card(
          elevation: 0,
          color: theme.colorScheme.surfaceContainerHighest,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            child: Column(
              children: [
                SelectableText(
                  widget.recoveryCode,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: widget.isSaving ? null : _copyCode,
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('Salin'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Ketik ulang kode pemulihan di atas untuk konfirmasi. Langkah ini tidak bisa dilewati.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _inputController,
          enabled: !widget.isSaving,
          textCapitalization: TextCapitalization.characters,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          onChanged: (_) {
            if (_inputError != null) {
              setState(() => _inputError = null);
            }
          },
          onSubmitted: (_) => _verifyAndProceed(),
          decoration: InputDecoration(
            labelText: 'Ketik Ulang Kode Pemulihan',
            hintText: 'XXXX-XXXX-XXXX-XXXX',
            errorText: _inputError,
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.verified_user_outlined),
          ),
        ),
        if (widget.errorMessage != null) ...[
          const SizedBox(height: 12),
          Text(
            widget.errorMessage!,
            textAlign: TextAlign.center,
            style: TextStyle(color: theme.colorScheme.error),
          ),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: widget.isSaving ? null : _verifyAndProceed,
          child: widget.isSaving
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(widget.confirmButtonLabel),
        ),
        if (widget.onBack != null) ...[
          const SizedBox(height: 8),
          TextButton(
            onPressed: widget.isSaving ? null : widget.onBack,
            child: const Text('Kembali'),
          ),
        ],
      ],
    );
  }
}
