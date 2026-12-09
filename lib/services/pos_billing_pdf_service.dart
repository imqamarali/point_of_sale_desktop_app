import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/pos_billing.dart';
import '../models/sales_return.dart';
import '../services/account_management_service.dart';
import '../utils/pdf_header_footer_helper.dart';

class PosBillingPdfService {
  static Future<Uint8List> buildPosSalePdfBytes(
    PosBilling billing, {
    required String currencySymbol,
    required String currencyCode,
    SalesReturn? linkedReturn,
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
    AccountManagementService.initializeSync();
    final voucher = AccountManagementService.getTransactionByReference(
      referenceType: 'PosBilling',
      referenceId: billing.id,
    );
    final voucherNumber = voucher?.voucherNo ?? 'N/A';

    // Build header
    final header = await PdfHeaderFooterHelper.buildInvoiceHeader(
      documentTitle: 'POS SALE',
      documentNumber: 'Sale #${billing.saleNumber}',
      documentDate: 'Date: ${fmtDate(billing.createdAt)}',
    );

    // Build footer
    final footer = await PdfHeaderFooterHelper.buildInvoiceFooter(
      timestamp: generatedAt,
      paymentTerms: null,
    );

    // Primary color for voucher number (dark gray)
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
                      _buildInfoItemInline('Customer Name',
                          billing.customerName ?? 'Walk-in Customer'),
                      pw.SizedBox(width: 16),
                      _buildInfoItemInline(
                          'Payment Method', billing.paymentMethod),
                      pw.SizedBox(width: 16),
                      _buildInfoItemInline(
                        'Payment Reference',
                        (billing.paymentReference ?? '').trim().isEmpty
                            ? 'N/A'
                            : billing.paymentReference!,
                      ),
                      pw.SizedBox(width: 16),
                      _buildInfoItemInline('Status', billing.status),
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
                        'Date: ${fmtDate(billing.createdAt)}',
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
                      ...billing.items.asMap().entries.map((entry) {
                        final index = entry.key;
                        final item = entry.value;
                        // Calculate item subtotal, tax, discount, and total
                        final itemSubtotal = item.unitPrice * item.quantity;
                        final taxRate = billing.subtotal > 0
                            ? (billing.taxAmount / billing.subtotal)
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
                  // Thank you message and totals
                  pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      // Left: Thank you message
                      pw.Expanded(
                        child: pw.Text(
                          '',
                          style: const pw.TextStyle(fontSize: 9),
                        ),
                      ),
                      // Right: Totals in one row
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.end,
                        children: [
                          pw.Text(
                            'Sub total : ${fmtMoney(billing.subtotal)}',
                            style: const pw.TextStyle(fontSize: 9),
                          ),
                          pw.SizedBox(width: 12),
                          pw.Text(
                            'Tax : ${fmtMoney(billing.taxAmount)}',
                            style: const pw.TextStyle(fontSize: 9),
                          ),
                          if (billing.discountAmount > 0) ...[
                            pw.SizedBox(width: 12),
                            pw.Text(
                              'Discount : ${fmtMoney(billing.discountAmount)}',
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
                              fmtMoney(billing.totalAmount),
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
                  if (billing.notes != null &&
                      billing.notes!.trim().isNotEmpty) ...[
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
                      billing.notes!,
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                  ],
                  // Sales Return Section (if linked) - in table format
                  if (linkedReturn != null) ...[
                    pw.SizedBox(height: 16),
                    pw.Divider(color: PdfColors.grey400, height: 1),
                    pw.SizedBox(height: 10),
                    pw.Text(
                      'Linked Sales Return Details',
                      style: pw.TextStyle(
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 8),
                    // Return info row
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.start,
                      children: [
                        _buildInfoItemInline(
                            'Return Number', linkedReturn.returnNumber),
                        pw.SizedBox(width: 16),
                        _buildInfoItemInline('Status', linkedReturn.status),
                        if (linkedReturn.reason.isNotEmpty) ...[
                          pw.SizedBox(width: 16),
                          _buildInfoItemInline('Reason', linkedReturn.reason),
                        ],
                      ],
                    ),
                    if (linkedReturn.notes != null &&
                        linkedReturn.notes!.trim().isNotEmpty) ...[
                      pw.SizedBox(height: 6),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.start,
                        children: [
                          _buildInfoItemInline('Notes', linkedReturn.notes!),
                        ],
                      ),
                    ],
                    pw.SizedBox(height: 12),
                    // Return Items table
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
                        ...linkedReturn.items.asMap().entries.map((entry) {
                          final index = entry.key;
                          final item = entry.value;
                          // Calculate item subtotal, tax, discount, and total
                          final itemSubtotal = item.unitPrice * item.quantity;
                          final taxRate = linkedReturn.subtotal > 0
                              ? (linkedReturn.taxAmount / linkedReturn.subtotal)
                              : 0.0;
                          final itemTax = itemSubtotal * taxRate;
                          final itemDiscount = linkedReturn.discountAmount > 0
                              ? (itemSubtotal *
                                  (linkedReturn.discountAmount /
                                      linkedReturn.subtotal))
                              : 0.0;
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
                    // Return totals
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        // Left: Empty or message
                        pw.Expanded(
                          child: pw.SizedBox(),
                        ),
                        // Right: Totals in one row
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.end,
                          children: [
                            pw.Text(
                              'Sub total : ${fmtMoney(linkedReturn.subtotal)}',
                              style: const pw.TextStyle(fontSize: 9),
                            ),
                            pw.SizedBox(width: 12),
                            pw.Text(
                              'Tax : ${fmtMoney(linkedReturn.taxAmount)}',
                              style: const pw.TextStyle(fontSize: 9),
                            ),
                            if (linkedReturn.discountAmount > 0) ...[
                              pw.SizedBox(width: 12),
                              pw.Text(
                                'Discount : ${fmtMoney(linkedReturn.discountAmount)}',
                                style: const pw.TextStyle(fontSize: 9),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 8),
                    // Return Total in dark gray box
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
                            mainAxisAlignment:
                                pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text(
                                'Return Total',
                                style: pw.TextStyle(
                                  fontSize: 10,
                                  fontWeight: pw.FontWeight.bold,
                                  color: PdfColors.white,
                                ),
                              ),
                              pw.Text(
                                fmtMoney(linkedReturn.totalAmount),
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
                  ],
                ],
              ),
            ),
          ];
        },
      ),
    );

    return await doc.save();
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
