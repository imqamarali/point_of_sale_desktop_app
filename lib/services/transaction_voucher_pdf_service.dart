import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/account.dart';
import '../models/accounting_transaction.dart';
import '../models/payment_entry.dart';
import '../utils/pdf_header_footer_helper.dart';

class TransactionVoucherPdfService {
  static Future<Uint8List> buildVoucherPdfBytes({
    required AccountingTransaction transaction,
    required Account debitAccount,
    required Account creditAccount,
    required List<PaymentEntry> entries,
    required String currencyCode,
  }) async {
    final doc = pw.Document();
    final generatedAt = DateTime.now();

    String fmtMoney(num v) => '$currencyCode ${v.toStringAsFixed(2)}';

    String fmtDate(DateTime dt) {
      String two(int n) => n.toString().padLeft(2, '0');
      final months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec'
      ];
      return '${two(dt.day)} ${months[dt.month - 1]}, ${dt.year}';
    }

    // Build header
    final header = await PdfHeaderFooterHelper.buildInvoiceHeader(
      documentTitle: 'VOUCHER',
      documentNumber: 'Voucher #${transaction.voucherNo}',
      documentDate: 'Date: ${fmtDate(transaction.voucherDate)}',
    );

    // Build footer
    final footer = await PdfHeaderFooterHelper.buildInvoiceFooter(
      timestamp: generatedAt,
      paymentTerms: null,
    );

    final referenceText =
        '${transaction.referenceType ?? ''} ${transaction.referenceNo ?? ''}'
            .trim();

    // Primary color for voucher number
    const primaryColor = PdfColor.fromInt(0xFF2196F3); // Blue color

    doc.addPage(
      pw.MultiPage(
        pageTheme: const pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.all(12),
        ),
        header: (context) {
          return pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                top: pw.BorderSide(color: PdfColors.grey400, width: 0.5),
                left: pw.BorderSide(color: PdfColors.grey400, width: 0.5),
                right: pw.BorderSide(color: PdfColors.grey400, width: 0.5),
              ),
            ),
            child: header,
          );
        },
        footer: (context) {
          return pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: PdfColors.grey400, width: 0.5),
                left: pw.BorderSide(color: PdfColors.grey400, width: 0.5),
                right: pw.BorderSide(color: PdfColors.grey400, width: 0.5),
              ),
            ),
            child: footer,
          );
        },
        build: (context) {
          return [
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 8),
              decoration: const pw.BoxDecoration(
                border: pw.Border(
                  left: pw.BorderSide(color: PdfColors.grey400, width: 0.5),
                  right: pw.BorderSide(color: PdfColors.grey400, width: 0.5),
                ),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  pw.SizedBox(height: 8),
                  // First row: Type, Status, Reference
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.start,
                    children: [
                      _buildInfoItemInline('Type', transaction.type),
                      pw.SizedBox(width: 16),
                      _buildInfoItemInline(
                          'Status', transaction.approvalStatus),
                      if (referenceText.isNotEmpty) ...[
                        pw.SizedBox(width: 16),
                        _buildInfoItemInline('Reference', referenceText),
                      ],
                    ],
                  ),
                  pw.SizedBox(height: 8),
                  // Second row: Debit Account, Credit Account
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.start,
                    children: [
                      _buildInfoItemInline(
                        'Debit Account',
                        '${debitAccount.accountNumber} - ${debitAccount.name}',
                      ),
                      pw.SizedBox(width: 16),
                      _buildInfoItemInline(
                        'Credit Account',
                        '${creditAccount.accountNumber} - ${creditAccount.name}',
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 8),
                  // Third row: Voucher number (bold, primary color) on left, Date on right
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'Voucher #: ${transaction.voucherNo}',
                        style: pw.TextStyle(
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                          color: primaryColor,
                        ),
                      ),
                      pw.Text(
                        'Date: ${fmtDate(transaction.voucherDate)}',
                        style: pw.TextStyle(
                          fontSize: 10,
                          fontWeight: pw.FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 12),
                  // Entries table
                  pw.Table(
                    border: pw.TableBorder.all(
                        color: PdfColors.grey300, width: 0.5),
                    columnWidths: {
                      0: const pw.FlexColumnWidth(0.6), // S#
                      1: const pw.FlexColumnWidth(3.5), // ACCOUNT
                      2: const pw.FlexColumnWidth(1.5), // DEBIT
                      3: const pw.FlexColumnWidth(1.5), // CREDIT
                    },
                    children: [
                      // Header row with dark gray background and white text
                      pw.TableRow(
                        decoration: const pw.BoxDecoration(
                          color: PdfColor.fromInt(0xFF4A4A4A), // Dark gray
                        ),
                        children: [
                          _buildTableCell('S#', isHeader: true),
                          _buildTableCell('Account', isHeader: true),
                          _buildTableCell('Debit', isHeader: true),
                          _buildTableCell('Credit', isHeader: true),
                        ],
                      ),
                      // Data rows
                      ...entries.asMap().entries.map((entry) {
                        final index = entry.key;
                        final e = entry.value;
                        final accName = e.accountId == debitAccount.id
                            ? debitAccount.name
                            : e.accountId == creditAccount.id
                                ? creditAccount.name
                                : e.accountNumber;
                        return pw.TableRow(
                          children: [
                            _buildTableCell('${index + 1}'),
                            _buildTableCell('$accName (${e.accountNumber})'),
                            _buildTableCell(
                              e.debitAmount > 0 ? fmtMoney(e.debitAmount) : '-',
                            ),
                            _buildTableCell(
                              e.creditAmount > 0
                                  ? fmtMoney(e.creditAmount)
                                  : '-',
                            ),
                          ],
                        );
                      }),
                    ],
                  ),
                  pw.SizedBox(height: 12),
                  // Totals
                  pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      // Left: Empty
                      pw.Expanded(
                        child: pw.SizedBox(),
                      ),
                      // Right: Totals in one row
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.end,
                        children: [
                          pw.Text(
                            'Amount : ${fmtMoney(transaction.amount)}',
                            style: const pw.TextStyle(fontSize: 9),
                          ),
                        ],
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 8),
                  // Total in dark gray box
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.end,
                    children: [
                      pw.Container(
                        width: 180,
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: const pw.BoxDecoration(
                          color: PdfColor.fromInt(0xFF4A4A4A), // Dark gray
                        ),
                        child: pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text(
                              'Amount',
                              style: pw.TextStyle(
                                fontSize: 10,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColors.white,
                              ),
                            ),
                            pw.Text(
                              fmtMoney(transaction.amount),
                              style: pw.TextStyle(
                                fontSize: 10,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if ((transaction.narration ?? '').trim().isNotEmpty) ...[
                    pw.SizedBox(height: 12),
                    pw.Text(
                      'Notes:',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      transaction.narration!.trim(),
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                  ],
                ],
              ),
            ),
          ];
        },
      ),
    );

    return doc.save();
  }

  static pw.Widget _buildInfoItemInline(String label, String value) {
    return pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Text(
          '$label: ',
          style: pw.TextStyle(
            fontSize: 9,
            fontWeight: pw.FontWeight.normal,
          ),
        ),
        pw.Container(
          padding: const pw.EdgeInsets.only(bottom: 1),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(
                color: PdfColors.black,
                width: 1,
              ),
            ),
          ),
          child: pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildTableCell(String text, {bool isHeader = false}) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(6),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: isHeader ? 9 : 8,
          fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: isHeader ? PdfColors.white : PdfColors.black,
        ),
      ),
    );
  }
}
