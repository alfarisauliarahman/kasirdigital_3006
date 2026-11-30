/// Maximum accepted Rupiah amount (1 trillion) to guard against integer overflow.
const int maxRupiahAmount = 1000000000000;

/// Formats an integer Rupiah amount with dot thousand separators.
///
/// Examples: `12500` -> `Rp12.500`, `0` -> `Rp0`, `-500` -> `-Rp500`.
String formatRupiah(int amount) {
  final isNegative = amount < 0;
  final digits = amount.abs().toString();
  final buffer = StringBuffer();

  for (var i = 0; i < digits.length; i++) {
    final remaining = digits.length - i;
    if (i > 0 && remaining % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(digits[i]);
  }

  return '${isNegative ? '-' : ''}Rp$buffer';
}

/// Parses a plain-digit Rupiah input (optionally prefixed with `Rp` and spaces).
///
/// Returns `null` for empty strings, negative values, decimals, non-digit
/// characters, or amounts exceeding [maxRupiahAmount].
int? parseRupiah(String raw) {
  var cleaned = raw.trim();
  if (cleaned.isEmpty) return null;

  if (cleaned.toLowerCase().startsWith('rp')) {
    cleaned = cleaned.substring(2).trim();
  }
  cleaned = cleaned.replaceAll(RegExp(r'\s+'), '');

  if (cleaned.isEmpty || !RegExp(r'^\d+$').hasMatch(cleaned)) {
    return null;
  }

  final parsed = int.tryParse(cleaned);
  if (parsed == null || parsed < 0 || parsed > maxRupiahAmount) {
    return null;
  }
  return parsed;
}
