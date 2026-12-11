import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/sale_transaction.dart';
import '../utils/currency_formatter.dart';
import '../utils/date_formatter.dart';

/// Builds a compact plain-text thermal receipt suitable for sharing or printing.
String buildReceiptShareText({
  required SaleTransaction transaction,
  required String storeName,
}) {
  final buffer = StringBuffer()
    ..writeln(storeName)
    ..writeln('Struk: ${transaction.receiptNumber}')
    ..writeln(IndonesianDateFormatter.formatDateTime(transaction.createdAt))
    ..writeln('--------------------------------');

  for (final item in transaction.items) {
    buffer.writeln(item.nameSnapshot);
    buffer.writeln(
      '  ${item.quantity} ${item.unitLabelSnapshot} x ${formatRupiah(item.unitPrice)} = ${formatRupiah(item.subtotal)}',
    );
  }

  buffer
    ..writeln('--------------------------------')
    ..writeln('Total Belanja  : ${formatRupiah(transaction.total)}')
    ..writeln('Tunai Diterima : ${formatRupiah(transaction.amountPaid)}')
    ..writeln('Kembalian      : ${formatRupiah(transaction.changeAmount)}')
    ..write('Terima kasih sudah berbelanja.');

  return buffer.toString();
}

/// Copies a formatted receipt string to the system clipboard and notifies user.
Future<void> copyReceiptToClipboard(
  BuildContext context, {
  required SaleTransaction transaction,
  required String storeName,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final text = buildReceiptShareText(
    transaction: transaction,
    storeName: storeName,
  );
  try {
    await Clipboard.setData(ClipboardData(text: text));
  } catch (_) {
    // Ignore platform clipboard errors in headless environments.
  }
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('Struk ${transaction.receiptNumber} disalin ke clipboard.'),
      ),
    );
}
