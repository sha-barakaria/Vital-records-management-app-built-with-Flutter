import 'package:flutter/material.dart';

bool isSecretLevel(int level) => level >= 1;

String levelLabel(int level) {
  switch (level) {
    case 1:
      return 'Rahasia';
    case 2:
      return 'Sangat Rahasia';
    default:
      return 'Normal';
  }
}

Color levelAccentColor(int level) {
  switch (level) {
    case 1:
      return Colors.blue.shade700;
    case 2:
      return Colors.red.shade700;
    default:
      return Colors.amber.shade800;
  }
}

Color levelBackgroundColor(int level) {
  switch (level) {
    case 1:
      return Colors.blue.shade50;
    case 2:
      return Colors.red.shade50;
    default:
      return Colors.amber.shade50;
  }
}

IconData levelIcon(int level) {
  switch (level) {
    case 1:
      return Icons.lock_outline;
    case 2:
      return Icons.shield_outlined;
    default:
      return Icons.folder_outlined;
  }
}

String toIsoDate(DateTime dt) {
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

DateTime? parseIsoDate(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  final dt = DateTime.tryParse(raw);
  if (dt == null) return null;
  return DateTime(dt.year, dt.month, dt.day);
}

String formatTanggal(String? raw) {
  final dt = parseIsoDate(raw);
  if (dt == null) return '-';
  final d = dt.day.toString().padLeft(2, '0');
  final m = dt.month.toString().padLeft(2, '0');
  return '$d/$m/${dt.year}';
}

int? daysUntilExpiry(String? raw) {
  final dt = parseIsoDate(raw);
  if (dt == null) return null;
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  return dt.difference(today).inDays;
}

Widget buildExpiryBadge(String? isoDate) {
  final days = daysUntilExpiry(isoDate);
  if (days == null || days > 30) return const SizedBox.shrink();

  final isExpired = days < 0;
  final label = isExpired
      ? 'Kedaluwarsa'
      : days == 0
      ? 'Habis hari ini'
      : 'Sisa $days hari';
  final bgColor = isExpired ? Colors.red.shade100 : Colors.orange.shade100;
  final fgColor = isExpired ? Colors.red.shade800 : Colors.orange.shade900;

  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: bgColor,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: fgColor,
      ),
    ),
  );
}
