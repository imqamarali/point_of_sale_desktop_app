import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/receipt.dart';
import '../services/account_management_service.dart';
import '../utils/pdf_header_footer_helper.dart';

class ReceiptPdfService {
  static Future<Uint8List> buildReceiptPdfBytes(
    Receipt receipt, {
    required String currencyCode,
  }) async {
    final doc = pw.Document();
    final generatedAt = DateTime.now();

    String fmtMoney(num v) => '$currencyCode ${v.toStringAsFixed(2)}';
    String two(int n) => n.toString().padLeft(2, '0');
    String fmtDate(DateTime dt) {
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

    // Get voucher number
    await AccountManagementService.initialize();
    final voucher = AccountManagementService.getTransactionByReference(
      referenceType: 'Receipt',
      referenceId: receipt.id,
    );
    final voucherNumber = voucher?.voucherNo ?? 'N/A';

    // Build header
    final header = await PdfHeaderFooterHelper.buildInvoiceHeader(
      documentTitle: 'RECEIPT',
      documentNumber: 'Receipt #${receipt.receiptNumber}',
      documentDate: 'Date: ${fmtDate(receipt.paymentDate)}',
    );

    // Build footer
    final footer = await PdfHeaderFooterHelper.buildInvoiceFooter(
      timestamp: generatedAt,
      paymentTerms: null,
    );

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
                  // First row: Customer Name, Payment Method, Payment Reference, Status
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.start,
                    children: [
                      _buildInfoItemInline(
                        'Customer Name',
                        receipt.customerName ?? 'Walk-in Customer',
                      ),
                      pw.SizedBox(width: 16),
                      _buildInfoItemInline(
                          'Payment Method', receipt.paymentMethod),
                      pw.SizedBox(width: 16),
                      _buildInfoItemInline(
                        'Payment Reference',
                        (receipt.paymentReference ?? '').trim().isEmpty
                            ? 'N/A'
                            : receipt.paymentReference!,
                      ),
                      pw.SizedBox(width: 16),
                      _buildInfoItemInline('Status', receipt.status),
                    ],
                  ),
                  if (receipt.bankName != null &&
                      receipt.bankName!.trim().isNotEmpty) ...[
                    pw.SizedBox(height: 8),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.start,
                      children: [
                        _buildInfoItemInline('Bank Name', receipt.bankName!),
                        if (receipt.checkNumber != null &&
                            receipt.checkNumber!.trim().isNotEmpty) ...[
                          pw.SizedBox(width: 16),
                          _buildInfoItemInline(
                              'Check Number', receipt.checkNumber!),
                        ],
                      ],
                    ),
                  ],
                  pw.SizedBox(height: 8),
                  // Second row: Voucher number (bold, primary color) on left, Date on right
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'Voucher #: $voucherNumber',
                        style: pw.TextStyle(
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                          color: primaryColor,
                        ),
                      ),
                      pw.Text(
                        'Date: ${fmtDate(receipt.paymentDate)}',
                        style: pw.TextStyle(
                          fontSize: 10,
                          fontWeight: pw.FontWeight.normal,
                        ),
                      ),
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
                            'Amount : ${fmtMoney(receipt.amount)}',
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
                              fmtMoney(receipt.amount),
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
                  if (receipt.notes != null &&
                      receipt.notes!.trim().isNotEmpty) ...[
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
                      receipt.notes!,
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
}
