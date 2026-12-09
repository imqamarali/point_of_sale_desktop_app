import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/sales_invoice.dart';
import '../services/account_management_service.dart';
import '../utils/pdf_header_footer_helper.dart';

class SalesInvoicePdfService {
  static Future<Uint8List> buildSalesInvoicePdfBytes(
    SalesInvoice invoice, {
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
      referenceType: 'SalesInvoice',
      referenceId: invoice.id,
    );
    final voucherNumber = voucher?.voucherNo ?? 'N/A';

    // Build header
    final header = await PdfHeaderFooterHelper.buildInvoiceHeader(
      documentTitle: 'INVOICE',
      documentNumber: 'Invoice #${invoice.invoiceNumber}',
      documentDate: 'Date: ${fmtDate(invoice.invoiceDate)}',
    );

    // Build footer
    final footer = await PdfHeaderFooterHelper.buildInvoiceFooter(
      timestamp: generatedAt,
      paymentTerms: invoice.paymentTerms,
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
                  // First row: Customer Name, Payment Terms, Status
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.start,
                    children: [
                      _buildInfoItemInline(
                        'Customer Name',
                        invoice.customerName ?? 'Walk-in Customer',
                      ),
                      pw.SizedBox(width: 16),
                      _buildInfoItemInline(
                        'Payment Terms',
                        invoice.paymentTerms ?? 'N/A',
                      ),
                      pw.SizedBox(width: 16),
                      _buildInfoItemInline('Status', invoice.status),
                      pw.SizedBox(width: 16),
                      _buildInfoItemInline(
                        'Due Date',
                        fmtDate(invoice.dueDate),
                      ),
                    ],
                  ),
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
                        'Date: ${fmtDate(invoice.invoiceDate)}',
                        style: pw.TextStyle(
                          fontSize: 10,
                          fontWeight: pw.FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 12),
                  // Items table
                  pw.Table(
                    border: pw.TableBorder.all(
                        color: PdfColors.grey300, width: 0.5),
                    columnWidths: {
                      0: const pw.FlexColumnWidth(0.6), // S#
                      1: const pw.FlexColumnWidth(3.0), // Description
                      2: const pw.FlexColumnWidth(1.0), // Items (Qty)
                      3: const pw.FlexColumnWidth(1.3), // Subtotal
                      4: const pw.FlexColumnWidth(1.3), // Tax
                      5: const pw.FlexColumnWidth(1.5), // Discount
                      6: const pw.FlexColumnWidth(1.4), // Total
                    },
                    children: [
                      // Header row with dark gray background and white text
                      pw.TableRow(
                        decoration: const pw.BoxDecoration(
                          color: PdfColor.fromInt(0xFF4A4A4A), // Dark gray
                        ),
                        children: [
                          _buildTableCell('S#', isHeader: true),
                          _buildTableCell('Description', isHeader: true),
                          _buildTableCell('Items', isHeader: true),
                          _buildTableCell('Subtotal', isHeader: true),
                          _buildTableCell('Tax', isHeader: true),
                          _buildTableCell('Discount', isHeader: true),
                          _buildTableCell('Total', isHeader: true),
                        ],
                      ),
                      // Data rows
                      ...invoice.items.asMap().entries.map((entry) {
                        final index = entry.key;
                        final item = entry.value;
                        // Calculate item subtotal, tax, discount, and total
                        final itemSubtotal = item.unitPrice * item.quantity;
                        final taxRate = invoice.subtotal > 0
                            ? (invoice.taxAmount / invoice.subtotal)
                            : 0.0;
                        final itemTax =
                            (itemSubtotal - item.discount) * taxRate;
                        final itemDiscount = item.discount;
                        final itemTotal = item.total;

                        return pw.TableRow(
                          children: [
                            _buildTableCell('${index + 1}'),
                            _buildTableCell(item.productName),
                            _buildTableCell(item.quantity.toString()),
                            _buildTableCell(fmtMoney(itemSubtotal)),
                            _buildTableCell(fmtMoney(itemTax)),
                            _buildTableCell(fmtMoney(itemDiscount)),
                            _buildTableCell(fmtMoney(itemTotal)),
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
                            'Sub total : ${fmtMoney(invoice.subtotal)}',
                            style: const pw.TextStyle(fontSize: 9),
                          ),
                          pw.SizedBox(width: 12),
                          pw.Text(
                            'Tax : ${fmtMoney(invoice.taxAmount)}',
                            style: const pw.TextStyle(fontSize: 9),
                          ),
                          if (invoice.discountAmount > 0) ...[
                            pw.SizedBox(width: 12),
                            pw.Text(
                              'Discount : ${fmtMoney(invoice.discountAmount)}',
                              style: const pw.TextStyle(fontSize: 9),
                            ),
                          ],
                          if (invoice.shippingAmount > 0) ...[
                            pw.SizedBox(width: 12),
                            pw.Text(
                              'Shipping : ${fmtMoney(invoice.shippingAmount)}',
                              style: const pw.TextStyle(fontSize: 9),
                            ),
                          ],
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
                              'Total',
                              style: pw.TextStyle(
                                fontSize: 10,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColors.white,
                              ),
                            ),
                            pw.Text(
                              fmtMoney(invoice.totalAmount),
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
                  if (invoice.notes != null &&
                      invoice.notes!.trim().isNotEmpty) ...[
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
                      invoice.notes!,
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
