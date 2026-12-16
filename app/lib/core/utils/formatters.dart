import 'package:intl/intl.dart';

class UbtFormatters {
  static final NumberFormat _inr = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  static final NumberFormat _inrCompact = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static final DateFormat _shortDateFmt = DateFormat('dd MMM yyyy');
  static final DateFormat _dateTimeFmt = DateFormat('dd MMM, hh:mm a');

  /// Formats rupees using Indian numbering system (₹1,00,000.00).
  static String money(num? value, {bool compact = false}) {
    final v = (value ?? 0).toDouble();
    if (!v.isFinite) return compact ? '₹0' : '₹0.00';
    return compact ? _inrCompact.format(v) : _inr.format(v);
  }

  /// Exact integer paise conversion (avoids floating point drift at payment gateway boundaries).
  static int rupeesToPaise(double rupees) => (rupees * 100).round();

  static double paiseToRupees(int paise) => paise / 100.0;

  static String shortDate(dynamic value) {
    final dt = _parseDate(value);
    if (dt == null) return '—';
    return _shortDateFmt.format(dt.toLocal());
  }

  static String dateTime(dynamic value) {
    final dt = _parseDate(value);
    if (dt == null) return '—';
    return _dateTimeFmt.format(dt.toLocal());
  }

  static String relativeTime(dynamic value) {
    final dt = _parseDate(value);
    if (dt == null) return '';
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 30) return '${diff.inDays}d ago';
    return shortDate(dt);
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String && value.trim().isNotEmpty) {
      return DateTime.tryParse(value.trim());
    }
    return null;
  }

  static String initials(String? name) {
    if (name == null || name.trim().isEmpty) return 'U';
    return name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((p) => p.isNotEmpty ? p[0].toUpperCase() : '')
        .join();
  }

  static String normalizeMobile(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length <= 10) return digits;
    return digits.substring(digits.length - 10);
  }

  static String? validateIndianMobile(String? raw) {
    final m = normalizeMobile(raw ?? '');
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(m)) {
      return 'Enter a valid 10-digit Indian mobile number';
    }
    return null;
  }

  static String? validateEmail(String? raw) {
    final e = (raw ?? '').trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e)) {
      return 'Enter a valid email address';
    }
    return null;
  }

  static String? validateConsumerNumber(String? raw, {String? categorySlug}) {
    final trimmed = (raw ?? '').trim().toUpperCase();
    if (trimmed.length < 4) return 'Consumer number is too short';
    if (trimmed.length > 32) return 'Consumer number is too long';
    if (!RegExp(r'^[A-Z0-9/-]+$').hasMatch(trimmed)) {
      return 'Only letters, numbers, - and / are allowed';
    }
    if (categorySlug == 'mobile' &&
        !RegExp(r'^[6-9]\d{9}$').hasMatch(trimmed)) {
      return 'Enter a valid 10-digit mobile number';
    }
    if (categorySlug == 'fastag' &&
        !RegExp(r'^[A-Z]{2}\d{1,2}[A-Z]{0,3}\d{3,4}$').hasMatch(trimmed)) {
      return 'Enter a valid vehicle registration number (e.g. MH12AB1234)';
    }
    if (categorySlug == 'credit-card' &&
        !RegExp(r'^\d{12,19}$').hasMatch(trimmed)) {
      return 'Enter a valid 12–19 digit card number';
    }
    return null;
  }

  /// Mirrors src/lib/promotions.ts IST deadline handling.
  static bool isCurrentPromotion({
    required bool isActive,
    String? validTill,
    DateTime? now,
  }) {
    if (!isActive) return false;
    if (validTill == null || validTill.trim().isEmpty) return true;
    final raw = validTill.trim();
    final parsed = RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(raw)
        ? DateTime.tryParse('${raw}T23:59:59.999+05:30')
        : DateTime.tryParse(raw);
    if (parsed == null) return false;
    return !parsed.isBefore(now ?? DateTime.now());
  }

  /// Mirrors src/hooks/use-reminders.ts nextDueDate.
  static DateTime nextDueDate(int dueDay, {DateTime? from}) {
    final now = from ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var due = DateTime(now.year, now.month, dueDay);
    if (due.isBefore(today)) {
      due = DateTime(now.year, now.month + 1, dueDay);
    }
    return due;
  }

  static int daysUntil(DateTime target, {DateTime? from}) {
    final now = from ?? DateTime.now();
    final a = DateTime(now.year, now.month, now.day);
    final b = DateTime(target.year, target.month, target.day);
    return b.difference(a).inDays;
  }
}
