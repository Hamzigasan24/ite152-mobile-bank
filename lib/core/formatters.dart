import 'package:intl/intl.dart';

final NumberFormat _moneyFormat = NumberFormat('#,##0.00');
final DateFormat _dateFormat = DateFormat('MMM d, yyyy');
final DateFormat _dateTimeFormat = DateFormat('MMM d, yyyy • h:mm a');
final DateFormat _shortDateFormat = DateFormat('MMM d');

String currencySymbol(String currency) {
  return currency.toUpperCase() == 'USD' ? r'$' : '₱';
}

String formatMoney(String? amount, {String currency = 'PHP'}) {
  final value = double.tryParse(amount ?? '') ?? 0;
  return '${currencySymbol(currency)} ${_moneyFormat.format(value)}';
}

String formatSignedMoney(String? amount, {String currency = 'PHP'}) {
  final value = double.tryParse(amount ?? '') ?? 0;
  final formatted = formatMoney(
    value.abs().toStringAsFixed(2),
    currency: currency,
  );
  if (value > 0) {
    return '+$formatted';
  }
  if (value < 0) {
    return '-$formatted';
  }
  return formatted;
}

String formatDateTime(String? value) {
  if (value == null || value.isEmpty) {
    return '—';
  }
  final parsed = DateTime.tryParse(value)?.toLocal();
  if (parsed == null) {
    return value;
  }
  return _dateTimeFormat.format(parsed);
}

String formatShortDate(String? value) {
  if (value == null || value.isEmpty) {
    return '—';
  }
  final parsed = DateTime.tryParse(value)?.toLocal();
  if (parsed == null) {
    return value;
  }
  return _shortDateFormat.format(parsed);
}

String formatDate(String? value) {
  if (value == null || value.isEmpty) {
    return '—';
  }
  final parsed = DateTime.tryParse(value)?.toLocal();
  if (parsed == null) {
    return value;
  }
  return _dateFormat.format(parsed);
}

String maskAccountNumber(String accountNumber) {
  final digits = accountNumber.replaceAll(RegExp(r'\s+'), '');
  if (digits.isEmpty) {
    return '—';
  }
  if (digits.length <= 4) {
    return digits;
  }
  return '•••• ${digits.substring(digits.length - 4)}';
}

String initials(String fullName) {
  final parts = fullName
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) {
    return '?';
  }
  if (parts.length == 1) {
    final only = parts.first;
    return only.substring(0, only.length >= 2 ? 2 : 1).toUpperCase();
  }
  final first = parts.first.substring(0, 1);
  final last = parts.last.substring(0, 1);
  return '$first$last'.toUpperCase();
}

String humanizeStatus(String value) {
  final normalized = value.replaceAll('_', ' ').trim().toLowerCase();
  if (normalized.isEmpty) {
    return '—';
  }
  return normalized
      .split(RegExp(r'\s+'))
      .map(
        (word) => word.isEmpty
            ? word
            : '${word.substring(0, 1).toUpperCase()}${word.substring(1)}',
      )
      .join(' ');
}
