/// Lightweight Indonesian local date and time formatters without async locale setup.
abstract final class IndonesianDateFormatter {
  static const List<String> _shortMonths = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  /// Formats `DateTime` as `1 Des 2026`.
  static String formatDate(DateTime dt) {
    final local = dt.toLocal();
    return '${local.day} ${_shortMonths[local.month - 1]} ${local.year}';
  }

  /// Formats time portion as `14:20 WIB`.
  static String formatTime(DateTime dt) {
    final local = dt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$hh:$mm WIB';
  }

  /// Formats date and time together as `1 Des 2026, 14:20 WIB`.
  static String formatDateTime(DateTime dt) {
    return '${formatDate(dt)}, ${formatTime(dt)}';
  }
}
