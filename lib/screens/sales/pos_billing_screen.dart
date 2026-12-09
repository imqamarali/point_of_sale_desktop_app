import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:provider/provider.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:printing/printing.dart';
import '../../services/sales_management_service.dart';
import '../../services/inventory_management_service.dart';
import '../../services/settings_service.dart';
import '../../services/pos_billing_pdf_service.dart';
import '../../services/account_management_service.dart';
import '../../services/transaction_voucher_pdf_service.dart';
import '../../services/user_management_service.dart';
import '../../services/crm_management_service.dart';
import '../../models/customer.dart';
import '../../models/customer_group.dart';
import '../../models/pos_billing.dart';
import '../../models/sales_return.dart';
import '../../models/product.dart';
import '../../models/warehouse.dart';
import '../../widgets/custom_dialog.dart';
import '../../widgets/pdf_loading_dialog.dart';
import '../../widgets/pdf_style_modal_helper.dart';
import '../../providers/session_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/notification_provider.dart';
import 'package:point_of_sale/theme/ace.dart';

class PosBillingScreen extends StatefulWidget {
  const PosBillingScreen({super.key});

  @override
  State<PosBillingScreen> createState() => _PosBillingScreenState();
}

class _PosBillingScreenState extends State<PosBillingScreen> {
  List<PosBilling> _billings = [];
  List<SalesReturn> _salesReturns = [];
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isLoading = true;
  bool _isSearching = false;
  String _currencySymbol = '\$';
  DateTime _startDate = DateTime.now().subtract(const Duration(days: 30));
  DateTime _endDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      _searchQuery = _searchController.text;
    });
    _loadCurrencySymbol();
    _loadData();
  }

  Future<void> _loadCurrencySymbol() async {
    try {
      await SettingsService.initializeSystemConfiguration();
      if (!mounted) return;
      setState(() {
        _currencySymbol = SettingsService.getCurrencySymbol();
      });
    } catch (e) {
      // Use default symbol if anything fails
      _currencySymbol = '\$';
    }
  }

  Future<void> _printBilling(PosBilling billing) async {
    final closeLoading = PdfLoadingDialog.show(
      context,
      message: 'Preparing POS Sale PDF…',
    );
    try {
      await SettingsService.initializeSystemConfiguration();
      final currencySymbol = SettingsService.getCurrencySymbol();
      final currencyCode =
          SettingsService.getDefaultCurrency()?.currencyCode ?? 'USD';

      // Get linked return if exists
      final linkedReturn = _returnForBilling(billing);

      final pdfBytes = await PosBillingPdfService.buildPosSalePdfBytes(
        billing,
        currencySymbol: currencySymbol,
        currencyCode: currencyCode,
        linkedReturn: linkedReturn,
      );

      closeLoading();
      await Printing.layoutPdf(
        name: 'POS_Sale_${billing.saleNumber}.pdf',
        onLayout: (_) async => pdfBytes,
      );
    } on MissingPluginException catch (e) {
      // Happens if the app wasn’t fully restarted after adding a plugin, or if the
      // current platform doesn't have a printing implementation.
      closeLoading();
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Print Error',
          message: 'Printing plugin is not available on this run.\n\n'
              'Please fully restart the app and try again.\n\n'
              'Details: $e',
        );
      }
    } catch (e) {
      closeLoading();
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Print Error',
          message: 'Failed to prepare PDF for printing: $e',
        );
      }
    } finally {
      closeLoading();
    }
  }

  Future<void> _downloadBillingPdf(PosBilling billing) async {
    final closeLoading = PdfLoadingDialog.show(
      context,
      message: 'Preparing POS Sale PDF…',
    );
    try {
      await SettingsService.initializeSystemConfiguration();
      final currencySymbol = SettingsService.getCurrencySymbol();
      final currencyCode =
          SettingsService.getDefaultCurrency()?.currencyCode ?? 'USD';

      // Get linked return if exists
      final linkedReturn = _returnForBilling(billing);

      final pdfBytes = await PosBillingPdfService.buildPosSalePdfBytes(
        billing,
        currencySymbol: currencySymbol,
        currencyCode: currencyCode,
        linkedReturn: linkedReturn,
      );

      closeLoading();
      await Printing.sharePdf(
        bytes: pdfBytes,
        filename: 'POS_Sale_${billing.saleNumber}.pdf',
      );
    } on MissingPluginException catch (e) {
      closeLoading();
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Download Error',
          message: 'Printing plugin is not available on this run.\n\n'
              'Please fully restart the app and try again.\n\n'
              'Details: $e',
        );
      }
    } catch (e) {
      closeLoading();
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Download Error',
          message: 'Failed to prepare PDF for download: $e',
        );
      }
    } finally {
      closeLoading();
    }
  }

  Future<void> _printBillingVoucher(PosBilling billing) async {
    final closeLoading = PdfLoadingDialog.show(
      context,
      message: 'Preparing Voucher PDF…',
    );
    var closed = false;
    void safeClose() {
      if (closed) return;
      closed = true;
      closeLoading();
    }

    try {
      await SettingsService.initializeSystemConfiguration();
      await AccountManagementService.initialize();

      final txn = AccountManagementService.getTransactionByReference(
        referenceType: 'PosBilling',
        referenceId: billing.id,
      );
      if (txn == null) {
        throw Exception('No voucher found for this sale.');
      }

      final debit = AccountManagementService.getAccountById(txn.debitAccountId);
      final credit =
          AccountManagementService.getAccountById(txn.creditAccountId);
      if (debit == null || credit == null) {
        throw Exception('Debit/Credit account not found for this voucher.');
      }
      final entries =
          AccountManagementService.getPaymentsByTransactionId(txn.id);

      final currencyCode =
          SettingsService.getDefaultCurrency()?.currencyCode ?? 'USD';
      final bytes = await TransactionVoucherPdfService.buildVoucherPdfBytes(
        transaction: txn,
        debitAccount: debit,
        creditAccount: credit,
        entries: entries,
        currencyCode: currencyCode,
      );

      safeClose();
      await Printing.layoutPdf(
        name: 'Voucher_${txn.voucherNo}.pdf',
        onLayout: (_) async => bytes,
      );
    } on MissingPluginException catch (e) {
      safeClose();
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Print Error',
          message: 'Printing plugin is not available on this run.\n\n'
              'Please fully restart the app and try again.\n\n'
              'Details: $e',
        );
      }
    } catch (e) {
      safeClose();
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Voucher Error',
          message: 'Failed to prepare voucher PDF: $e',
        );
      }
    } finally {
      safeClose();
    }
  }

  Future<void> _downloadBillingVoucher(PosBilling billing) async {
    final closeLoading = PdfLoadingDialog.show(
      context,
      message: 'Preparing Voucher PDF…',
    );
    var closed = false;
    void safeClose() {
      if (closed) return;
      closed = true;
      closeLoading();
    }

    try {
      await SettingsService.initializeSystemConfiguration();
      await AccountManagementService.initialize();

      final txn = AccountManagementService.getTransactionByReference(
        referenceType: 'PosBilling',
        referenceId: billing.id,
      );
      if (txn == null) {
        throw Exception('No voucher found for this sale.');
      }

      final debit = AccountManagementService.getAccountById(txn.debitAccountId);
      final credit =
          AccountManagementService.getAccountById(txn.creditAccountId);
      if (debit == null || credit == null) {
        throw Exception('Debit/Credit account not found for this voucher.');
      }
      final entries =
          AccountManagementService.getPaymentsByTransactionId(txn.id);

      final currencyCode =
          SettingsService.getDefaultCurrency()?.currencyCode ?? 'USD';
      final bytes = await TransactionVoucherPdfService.buildVoucherPdfBytes(
        transaction: txn,
        debitAccount: debit,
        creditAccount: credit,
        entries: entries,
        currencyCode: currencyCode,
      );

      safeClose();
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'Voucher_${txn.voucherNo}.pdf',
      );
    } on MissingPluginException catch (e) {
      safeClose();
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Download Error',
          message: 'Printing plugin is not available on this run.\n\n'
              'Please fully restart the app and try again.\n\n'
              'Details: $e',
        );
      }
    } catch (e) {
      safeClose();
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Voucher Error',
          message: 'Failed to prepare voucher PDF: $e',
        );
      }
    } finally {
      safeClose();
    }
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });
    try {
      // Always refresh from server/files to get latest data
      await SalesManagementService.refreshFromFiles();
      await AccountManagementService.initialize();
      if (mounted) {
        // Load filtered data on-demand
        final filtered = await SalesManagementService.loadPosBillingsFiltered(
          searchQuery: _searchQuery.isEmpty ? null : _searchQuery,
          startDate: _startDate,
          endDate: _endDate,
        );
        final refreshedReturns =
            await SalesManagementService.getSalesReturnsRefreshed();

        setState(() {
          _billings = filtered;
          _salesReturns = refreshedReturns;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  SalesReturn? _returnForBilling(PosBilling billing) {
    // Prefer matching by originalSaleId (most reliable), fallback to saleNumber.
    final byId = _salesReturns.where((r) => r.originalSaleId == billing.id);
    if (byId.isNotEmpty) {
      final list = byId.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list.first;
    }
    final byNum = _salesReturns.where(
      (r) => (r.originalSaleNumber ?? '') == billing.saleNumber,
    );
    if (byNum.isNotEmpty) {
      final list = byNum.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list.first;
    }
    return null;
  }

  Color _returnBgColor(BuildContext context, String status) {
    switch (status) {
      case 'Completed':
        return Colors.green.withValues(alpha: 0.06);
      case 'Approved':
        return Colors.blue.withValues(alpha: 0.06);
      case 'Rejected':
        return Colors.red.withValues(alpha: 0.06);
      case 'Pending':
      default:
        return Colors.orange.withValues(alpha: 0.06);
    }
  }

  Color _returnFgColor(String status) {
    switch (status) {
      case 'Completed':
        return Colors.green.shade700;
      case 'Approved':
        return Colors.blue.shade700;
      case 'Rejected':
        return Colors.red.shade700;
      case 'Pending':
      default:
        return Colors.orange.shade700;
    }
  }

  List<PosBilling> get _filteredBillings {
    return _billings;
  }

  Future<void> _performSearch() async {
    setState(() {
      _isSearching = true;
    });
    try {
      final filtered = await SalesManagementService.loadPosBillingsFiltered(
        searchQuery: _searchQuery.isEmpty ? null : _searchQuery,
        startDate: _startDate,
        endDate: _endDate,
      );
      if (mounted) {
        setState(() {
          _billings = filtered;
          _isSearching = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSearching = false;
        });
      }
    }
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2000),
      lastDate: _endDate,
    );
    if (picked != null && picked != _startDate) {
      setState(() {
        _startDate = picked;
      });
    }
  }

  Future<void> _pickEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate,
      firstDate: _startDate,
      lastDate: DateTime.now(),
    );
    if (picked != null && picked != _endDate) {
      setState(() {
        _endDate = picked;
      });
    }
  }

  Future<void> _showBillingForm({PosBilling? billing}) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _PosBillingFormDialog(
        billing: billing,
        onSaved: () {
          Navigator.of(dialogContext).pop();
          _loadData();
        },
      ),
    );
  }

  Future<void> _deleteBilling(PosBilling billing) async {
    final confirm = await ConfirmationDialog.show(
      context: context,
      title: 'Delete POS Sale',
      message: 'Are you sure you want to delete sale "${billing.saleNumber}"?',
      confirmText: 'Delete',
      cancelText: 'Cancel',
      isDanger: true,
      icon: Icons.delete_outline,
    );

    if (confirm == true && mounted) {
      try {
        final sessionProvider =
            Provider.of<SessionProvider>(context, listen: false);
        final currentUser = sessionProvider.currentUser;
        await SalesManagementService.deletePosBilling(billing.id,
            userId: currentUser?.id);
        // Immediately refresh data from server/files
        await SalesManagementService.refreshFromFiles();
        await AccountManagementService.refreshFromFiles();
        _loadData();
        if (mounted) {
          SuccessDialog.show(
            context: context,
            title: 'Success',
            message: 'POS sale deleted successfully.',
          );
        }
      } catch (e) {
        if (mounted) {
          ErrorDialog.show(
            context: context,
            title: 'Error',
            message: 'Failed to delete POS sale: $e',
          );
        }
      }
    }
  }

  Future<void> _showBillingDetailsDialog(
    PosBilling billing, {
    SalesReturn? linkedReturn,
  }) async {
    // Get currency code
    await SettingsService.initializeSystemConfiguration();
    final currencyCode =
        SettingsService.getDefaultCurrency()?.currencyCode ?? 'USD';

    // Get voucher number
    final voucher = AccountManagementService.getTransactionByReference(
      referenceType: 'PosBilling',
      referenceId: billing.id,
    );
    final voucherNumber = voucher?.voucherNo ?? 'N/A';

    // Build PDF-style header
    final header = await PdfStyleModalHelper.buildPdfHeader(
      documentTitle: 'POS SALE',
      documentDate: 'Date: ${PdfStyleModalHelper.fmtDate(billing.createdAt)}',
    );

    // Build PDF-style footer
    final footer = await PdfStyleModalHelper.buildPdfFooter();

    // Helper to format money
    String fmtMoney(num v) => PdfStyleModalHelper.fmtMoney(v, currencyCode);

    // Build main content with border
    Widget buildMainContent() {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
                color: Colors.grey.shade400,
                width: PdfStyleModalHelper.borderWidth),
            right: BorderSide(
                color: Colors.grey.shade400,
                width: PdfStyleModalHelper.borderWidth),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            // First row: Customer Name, Payment Method, Payment Reference, Status
            Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                PdfStyleModalHelper.buildInfoItemInline(
                  'Customer Name',
                  billing.customerName ?? 'Walk-in Customer',
                ),
                const SizedBox(width: 16),
                PdfStyleModalHelper.buildInfoItemInline(
                  'Payment Method',
                  billing.paymentMethod,
                ),
                const SizedBox(width: 16),
                PdfStyleModalHelper.buildInfoItemInline(
                  'Payment Reference',
                  (billing.paymentReference ?? '').trim().isEmpty
                      ? 'N/A'
                      : billing.paymentReference!,
                ),
                const SizedBox(width: 16),
                PdfStyleModalHelper.buildInfoItemInline(
                  'Status',
                  billing.status,
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Second row: Voucher number (bold, primary color) on left, Date on right
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Voucher #: $voucherNumber',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: PdfStyleModalHelper.primaryColor,
                  ),
                ),
                Text(
                  'Date: ${PdfStyleModalHelper.fmtDate(billing.createdAt)}',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.normal,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Items table
            Table(
              border: TableBorder.all(
                color: Colors.grey.shade300,
                width: 0.5,
              ),
              columnWidths: const {
                0: FlexColumnWidth(0.6), // S#
                1: FlexColumnWidth(3.0), // Description
                2: FlexColumnWidth(1.0), // Items (Qty)
                3: FlexColumnWidth(1.3), // Subtotal
                4: FlexColumnWidth(1.3), // Tax
                5: FlexColumnWidth(1.5), // Discount
                6: FlexColumnWidth(1.4), // Total
              },
              children: [
                // Header row with dark gray background and white text
                TableRow(
                  decoration: const BoxDecoration(
                    color: PdfStyleModalHelper.tableHeaderColor,
                  ),
                  children: [
                    PdfStyleModalHelper.buildTableCell('S#', isHeader: true),
                    PdfStyleModalHelper.buildTableCell('Description',
                        isHeader: true),
                    PdfStyleModalHelper.buildTableCell('Items', isHeader: true),
                    PdfStyleModalHelper.buildTableCell('Subtotal',
                        isHeader: true),
                    PdfStyleModalHelper.buildTableCell('Tax', isHeader: true),
                    PdfStyleModalHelper.buildTableCell('Discount',
                        isHeader: true),
                    PdfStyleModalHelper.buildTableCell('Total', isHeader: true),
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
                  final itemTax = (itemSubtotal - item.discount) * taxRate;
                  final itemDiscount = item.discount;
                  final itemTotal = item.total;

                  return TableRow(
                    children: [
                      PdfStyleModalHelper.buildTableCell('${index + 1}'),
                      PdfStyleModalHelper.buildTableCell(item.productName),
                      PdfStyleModalHelper.buildTableCell(
                          item.quantity.toString()),
                      PdfStyleModalHelper.buildTableCell(
                          fmtMoney(itemSubtotal)),
                      PdfStyleModalHelper.buildTableCell(fmtMoney(itemTax)),
                      PdfStyleModalHelper.buildTableCell(
                          fmtMoney(itemDiscount)),
                      PdfStyleModalHelper.buildTableCell(fmtMoney(itemTotal)),
                    ],
                  );
                }),
              ],
            ),
            const SizedBox(height: 12),
            // Thank you message and totals
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Left: Empty space
                const Expanded(
                  child: SizedBox(),
                ),
                // Right: Totals in one row
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      'Sub total : ${fmtMoney(billing.subtotal)}',
                      style: const TextStyle(fontSize: 9),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Tax : ${fmtMoney(billing.taxAmount)}',
                      style: const TextStyle(fontSize: 9),
                    ),
                    if (billing.discountAmount > 0) ...[
                      const SizedBox(width: 12),
                      Text(
                        'Discount : ${fmtMoney(billing.discountAmount)}',
                        style: const TextStyle(fontSize: 9),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Total in dark gray box
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Container(
                  width: 180,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: const BoxDecoration(
                    color: PdfStyleModalHelper.tableHeaderColor,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        fmtMoney(billing.totalAmount),
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (billing.notes != null && billing.notes!.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Notes: ${billing.notes!.trim()}',
                style: const TextStyle(fontSize: 9),
              ),
            ],
            // Linked Sales Return section
            if (linkedReturn != null) ...[
              const SizedBox(height: 10),
              Divider(color: Colors.grey.shade400, height: 1),
              const SizedBox(height: 10),
              const Text(
                'Linked Sales Return Details',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              // Return info row
              Row(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  PdfStyleModalHelper.buildInfoItemInline(
                    'Return Number',
                    linkedReturn.returnNumber,
                  ),
                  const SizedBox(width: 16),
                  PdfStyleModalHelper.buildInfoItemInline(
                    'Status',
                    linkedReturn.status,
                  ),
                  if (linkedReturn.reason.isNotEmpty) ...[
                    const SizedBox(width: 16),
                    PdfStyleModalHelper.buildInfoItemInline(
                      'Reason',
                      linkedReturn.reason,
                    ),
                  ],
                ],
              ),
              if (linkedReturn.notes != null &&
                  linkedReturn.notes!.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    PdfStyleModalHelper.buildInfoItemInline(
                      'Notes',
                      linkedReturn.notes!,
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              // Return Items table
              Table(
                border: TableBorder.all(
                  color: Colors.grey.shade300,
                  width: 0.5,
                ),
                columnWidths: const {
                  0: FlexColumnWidth(0.6), // S#
                  1: FlexColumnWidth(3.0), // Description
                  2: FlexColumnWidth(1.0), // Items (Qty)
                  3: FlexColumnWidth(1.3), // Subtotal
                  4: FlexColumnWidth(1.3), // Tax
                  5: FlexColumnWidth(1.5), // Discount
                  6: FlexColumnWidth(1.4), // Total
                },
                children: [
                  // Header row with dark gray background and white text
                  TableRow(
                    decoration: const BoxDecoration(
                      color: PdfStyleModalHelper.tableHeaderColor,
                    ),
                    children: [
                      PdfStyleModalHelper.buildTableCell('S#', isHeader: true),
                      PdfStyleModalHelper.buildTableCell('Description',
                          isHeader: true),
                      PdfStyleModalHelper.buildTableCell('Items',
                          isHeader: true),
                      PdfStyleModalHelper.buildTableCell('Subtotal',
                          isHeader: true),
                      PdfStyleModalHelper.buildTableCell('Tax', isHeader: true),
                      PdfStyleModalHelper.buildTableCell('Discount',
                          isHeader: true),
                      PdfStyleModalHelper.buildTableCell('Total',
                          isHeader: true),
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

                    return TableRow(
                      children: [
                        PdfStyleModalHelper.buildTableCell('${index + 1}'),
                        PdfStyleModalHelper.buildTableCell(item.productName),
                        PdfStyleModalHelper.buildTableCell(
                            item.quantity.toString()),
                        PdfStyleModalHelper.buildTableCell(
                            fmtMoney(itemSubtotal)),
                        PdfStyleModalHelper.buildTableCell(fmtMoney(itemTax)),
                        PdfStyleModalHelper.buildTableCell(
                            fmtMoney(itemDiscount)),
                        PdfStyleModalHelper.buildTableCell(fmtMoney(itemTotal)),
                      ],
                    );
                  }),
                ],
              ),
              const SizedBox(height: 12),
              // Return totals
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Left: Empty space
                  const Expanded(
                    child: SizedBox(),
                  ),
                  // Right: Totals in one row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        'Sub total : ${fmtMoney(linkedReturn.subtotal)}',
                        style: const TextStyle(fontSize: 9),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Tax : ${fmtMoney(linkedReturn.taxAmount)}',
                        style: const TextStyle(fontSize: 9),
                      ),
                      if (linkedReturn.discountAmount > 0) ...[
                        const SizedBox(width: 12),
                        Text(
                          'Discount : ${fmtMoney(linkedReturn.discountAmount)}',
                          style: const TextStyle(fontSize: 9),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Return Total in dark gray box
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Container(
                    width: 180,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: const BoxDecoration(
                      color: PdfStyleModalHelper.tableHeaderColor,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Return Total',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          fmtMoney(linkedReturn.totalAmount),
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      );
    }

    await CustomDialog.show(
      context: context,
      title: '',
      width: 900,
      showCloseButton: false,
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            header,
            buildMainContent(),
            footer,
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentUser = Provider.of<SessionProvider>(context).currentUser;
    final canPdf = UserManagementService.hasRoutePermissionType(
      currentUser,
      '/sales/pos',
      'pdf',
    );
    final canDownload = UserManagementService.hasRoutePermissionType(
      currentUser,
      '/sales/pos',
      'download',
    );
    final canEdit = UserManagementService.hasRoutePermissionType(
      currentUser,
      '/sales/pos',
      'edit',
    );
    final canDelete = UserManagementService.hasRoutePermissionType(
      currentUser,
      '/sales/pos',
      'delete',
    );
    final canAdd = UserManagementService.hasRoutePermissionType(
      currentUser,
      '/sales/pos',
      'add',
    );
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Column(
        children: [
          // Header with Search and Filters
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: theme.cardColor,
              border: Border(
                bottom: BorderSide(color: theme.dividerColor, width: 1),
              ),
            ),
            child: Column(
              children: [
                // Title and Action Button Row
                Row(
                  children: [
                    const Text(
                      'POS Billing',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w400,
                        color: Ace.title,
                      ),
                    ),
                    const Spacer(),
                    if (canAdd)
                      ElevatedButton.icon(
                        onPressed: () => _showBillingForm(),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('New Sale'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.primaryColor,
                          foregroundColor: Colors.white,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                // Search and Date Filters Row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // 🔍 Search Field
                    Expanded(
                      child: SizedBox(
                        height: 40,
                        child: TextField(
                          controller: _searchController,
                          textAlignVertical: TextAlignVertical.center,
                          decoration: InputDecoration(
                            hintText:
                                'Search by sale number, customer, or payment method...',
                            hintStyle: TextStyle(
                              fontSize: 11,
                              color: theme.textTheme.bodyMedium?.color
                                  ?.withValues(alpha: 0.6),
                            ),
                            prefixIcon: Icon(
                              Icons.search,
                              size: 16,
                              color: theme.textTheme.bodyMedium?.color
                                  ?.withValues(alpha: 0.6),
                            ),
                            prefixIconConstraints: const BoxConstraints(
                              minWidth: 36,
                              minHeight: 36,
                            ),
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(2),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(2),
                              borderSide: BorderSide(color: theme.dividerColor),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(2),
                              borderSide: BorderSide(
                                  color: theme.primaryColor, width: 1.2),
                            ),
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.0,
                            color: theme.textTheme.bodyMedium?.color,
                          ),
                          onChanged: (v) => _searchQuery = v,
                          onSubmitted: (_) => _performSearch(),
                        ),
                      ),
                    ),

                    const SizedBox(width: 10),

                    // 📅 Date From
                    SizedBox(
                      height: 40,
                      width: 140,
                      child: OutlinedButton(
                        onPressed: () async {
                          await _pickStartDate();
                          _performSearch();
                        },
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero, // 🔑 important
                          side: BorderSide(color: theme.dividerColor),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.calendar_today, size: 14),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                _startDate.toString().split(' ')[0],
                                style: const TextStyle(fontSize: 11),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(width: 10),

                    // 📅 Date To
                    SizedBox(
                      height: 40,
                      width: 140,
                      child: OutlinedButton(
                        onPressed: () async {
                          await _pickEndDate();
                          _performSearch();
                        },
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          side: BorderSide(color: theme.dividerColor),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.calendar_today, size: 14),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                _endDate.toString().split(' ')[0],
                                style: const TextStyle(fontSize: 11),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(width: 10),

                    // 🔄 Search Button
                    SizedBox(
                      height: 40,
                      width: 40,
                      child: IconButton(
                        onPressed: _performSearch,
                        icon: _isSearching
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                      theme.primaryColor),
                                ),
                              )
                            : const Icon(Icons.search, size: 18),
                        style: IconButton.styleFrom(
                          padding: EdgeInsets.zero,
                          backgroundColor:
                              theme.primaryColor.withValues(alpha: 0.1),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Data Table
          Expanded(
            child: _isLoading || _isSearching
                ? const Center(child: CircularProgressIndicator())
                : _filteredBillings.isEmpty
                    ? Center(
                        child: Text(
                          'No POS sales found',
                          style: TextStyle(
                              color: theme.textTheme.bodyMedium?.color),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          return Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              border: Border.all(color: theme.dividerColor),
                              borderRadius: BorderRadius.circular(2),
                            ),
                            margin: const EdgeInsets.all(12),
                            child: SingleChildScrollView(
                              scrollDirection: Axis.vertical,
                              child: SizedBox(
                                width: constraints.maxWidth,
                                child: DataTable(
                                  border: Ace.tableBorder(context),
                                  columnSpacing: 12,
                                  horizontalMargin: 16,
                                  columns: const [
                                    DataColumn(
                                        label: Text('Sale #',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Customer',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Items',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Subtotal',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Tax',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Discount',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Total',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Payment',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Status',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Date',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Voucher #',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Actions',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                  ],
                                  rows: _filteredBillings.map((billing) {
                                    final salesReturn =
                                        _returnForBilling(billing);
                                    final voucher = AccountManagementService
                                        .getTransactionByReference(
                                      referenceType: 'PosBilling',
                                      referenceId: billing.id,
                                    );
                                    Future<void> showDetails() =>
                                        _showBillingDetailsDialog(
                                          billing,
                                          linkedReturn: salesReturn,
                                        );
                                    return DataRow(
                                      color: salesReturn == null
                                          ? null
                                          : WidgetStateProperty.all(
                                              _returnBgColor(
                                                  context, salesReturn.status),
                                            ),
                                      cells: [
                                        DataCell(
                                          ConstrainedBox(
                                            constraints: const BoxConstraints(
                                                maxWidth: 120),
                                            child: Text(billing.saleNumber,
                                                style: const TextStyle(
                                                    fontSize: 12),
                                                overflow: TextOverflow.ellipsis,
                                                maxLines: 1),
                                          ),
                                          onTap: showDetails,
                                        ),
                                        DataCell(
                                          ConstrainedBox(
                                            constraints: const BoxConstraints(
                                                maxWidth: 150),
                                            child: Text(
                                                billing.customerName ??
                                                    'Walk-in',
                                                style: const TextStyle(
                                                    fontSize: 12),
                                                overflow: TextOverflow.ellipsis,
                                                maxLines: 1),
                                          ),
                                          onTap: showDetails,
                                        ),
                                        DataCell(
                                          ConstrainedBox(
                                            constraints: const BoxConstraints(
                                                maxWidth: 80),
                                            child: Text(
                                                '${billing.items.length}',
                                                style: const TextStyle(
                                                    fontSize: 12),
                                                overflow: TextOverflow.ellipsis,
                                                maxLines: 1),
                                          ),
                                          onTap: showDetails,
                                        ),
                                        DataCell(
                                          ConstrainedBox(
                                            constraints: const BoxConstraints(
                                                maxWidth: 100),
                                            child: Text(
                                                '$_currencySymbol${billing.subtotal.toStringAsFixed(2)}',
                                                style: const TextStyle(
                                                    fontSize: 12),
                                                overflow: TextOverflow.ellipsis,
                                                maxLines: 1),
                                          ),
                                          onTap: showDetails,
                                        ),
                                        DataCell(
                                          ConstrainedBox(
                                            constraints: const BoxConstraints(
                                                maxWidth: 80),
                                            child: Text(
                                                '$_currencySymbol${billing.taxAmount.toStringAsFixed(2)}',
                                                style: const TextStyle(
                                                    fontSize: 12),
                                                overflow: TextOverflow.ellipsis,
                                                maxLines: 1),
                                          ),
                                          onTap: showDetails,
                                        ),
                                        DataCell(
                                          ConstrainedBox(
                                            constraints: const BoxConstraints(
                                                maxWidth: 80),
                                            child: Text(
                                                '$_currencySymbol${billing.discountAmount.toStringAsFixed(2)}',
                                                style: const TextStyle(
                                                    fontSize: 12),
                                                overflow: TextOverflow.ellipsis,
                                                maxLines: 1),
                                          ),
                                          onTap: showDetails,
                                        ),
                                        DataCell(
                                          ConstrainedBox(
                                            constraints: const BoxConstraints(
                                                maxWidth: 100),
                                            child: Text(
                                                '$_currencySymbol${billing.totalAmount.toStringAsFixed(2)}',
                                                style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                    color: theme.primaryColor),
                                                overflow: TextOverflow.ellipsis,
                                                maxLines: 1),
                                          ),
                                          onTap: showDetails,
                                        ),
                                        DataCell(
                                          ConstrainedBox(
                                            constraints: const BoxConstraints(
                                                maxWidth: 100),
                                            child: Text(billing.paymentMethod,
                                                style: const TextStyle(
                                                    fontSize: 12),
                                                overflow: TextOverflow.ellipsis,
                                                maxLines: 1),
                                          ),
                                          onTap: showDetails,
                                        ),
                                        DataCell(
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: billing.status ==
                                                      'Completed'
                                                  ? Colors.green.shade50
                                                  : billing.status == 'Pending'
                                                      ? Colors.orange.shade50
                                                      : Colors.red.shade50,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: salesReturn == null
                                                ? Text(billing.status,
                                                    style: TextStyle(
                                                        fontSize: 12,
                                                        color: billing.status ==
                                                                'Completed'
                                                            ? Colors
                                                                .green.shade700
                                                            : billing.status ==
                                                                    'Pending'
                                                                ? Colors.orange
                                                                    .shade700
                                                                : Colors.red
                                                                    .shade700,
                                                        fontWeight:
                                                            FontWeight.w500))
                                                : Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 8,
                                                        vertical: 4),
                                                    decoration: BoxDecoration(
                                                      border: Border.all(
                                                        color: _returnFgColor(
                                                            salesReturn.status),
                                                        width: 1,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              6),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Icon(
                                                          Icons.undo,
                                                          size: 14,
                                                          color: _returnFgColor(
                                                              salesReturn
                                                                  .status),
                                                        ),
                                                        const SizedBox(
                                                            width: 6),
                                                        Text(
                                                          salesReturn.status,
                                                          style: TextStyle(
                                                            fontSize: 12,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            color:
                                                                _returnFgColor(
                                                                    salesReturn
                                                                        .status),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                          ),
                                          onTap: showDetails,
                                        ),
                                        DataCell(
                                          ConstrainedBox(
                                            constraints: const BoxConstraints(
                                                maxWidth: 100),
                                            child: Text(
                                                '${billing.createdAt.day}/${billing.createdAt.month}/${billing.createdAt.year}',
                                                style: const TextStyle(
                                                    fontSize: 12),
                                                overflow: TextOverflow.ellipsis,
                                                maxLines: 1),
                                          ),
                                          onTap: showDetails,
                                        ),
                                        DataCell(
                                          ConstrainedBox(
                                            constraints: const BoxConstraints(
                                                maxWidth: 120),
                                            child: Text(
                                              voucher?.voucherNo ?? '-',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: voucher == null
                                                    ? theme.textTheme.bodyMedium
                                                        ?.color
                                                    : theme.primaryColor,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 1,
                                            ),
                                          ),
                                          onTap: showDetails,
                                        ),
                                        DataCell(Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (canPdf)
                                              IconButton(
                                                icon: Icon(Icons.print,
                                                    size: 18,
                                                    color: theme.primaryColor),
                                                onPressed: () =>
                                                    _printBilling(billing),
                                                tooltip: 'Print / PDF',
                                              ),
                                            if (canDownload)
                                              IconButton(
                                                icon: Icon(Icons.download,
                                                    size: 18,
                                                    color: theme.primaryColor),
                                                onPressed: () =>
                                                    _downloadBillingPdf(
                                                        billing),
                                                tooltip: 'Download PDF',
                                              ),
                                            if (canPdf)
                                              IconButton(
                                                icon: Icon(
                                                  Icons.receipt_long_outlined,
                                                  size: 18,
                                                  color: theme
                                                      .colorScheme.secondary,
                                                ),
                                                onPressed: () =>
                                                    _printBillingVoucher(
                                                        billing),
                                                tooltip: 'Voucher PDF',
                                              ),
                                            if (canDownload)
                                              IconButton(
                                                icon: Icon(
                                                  Icons
                                                      .download_for_offline_outlined,
                                                  size: 18,
                                                  color: theme
                                                      .colorScheme.secondary,
                                                ),
                                                onPressed: () =>
                                                    _downloadBillingVoucher(
                                                        billing),
                                                tooltip: 'Voucher Download',
                                              ),
                                            if (canEdit)
                                              IconButton(
                                                icon: Icon(Icons.edit,
                                                    size: 18,
                                                    color: theme.primaryColor),
                                                onPressed: () =>
                                                    _showBillingForm(
                                                        billing: billing),
                                                tooltip: 'Edit',
                                              ),
                                            if (canDelete)
                                              IconButton(
                                                icon: const Icon(Icons.delete,
                                                    size: 18,
                                                    color: Colors.red),
                                                onPressed: () =>
                                                    _deleteBilling(billing),
                                                tooltip: 'Delete',
                                              ),
                                          ],
                                        )),
                                      ],
                                    );
                                  }).toList(),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

// Form Dialog for POS Billing
class _PosBillingFormDialog extends StatefulWidget {
  final PosBilling? billing;
  final VoidCallback onSaved;

  const _PosBillingFormDialog({
    this.billing,
    required this.onSaved,
  });

  @override
  State<_PosBillingFormDialog> createState() => _PosBillingFormDialogState();
}

class _PosBillingFormDialogState extends State<_PosBillingFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _customerNameController;
  late TextEditingController _notesController;
  late TextEditingController _paymentReferenceController;
  // Product search controllers
  final _productSearchController = TextEditingController();
  final _quantityController = TextEditingController(text: '1');
  final _discountController = TextEditingController(text: '0');
  late TextEditingController _taxRateController;
  late TextEditingController _discountPercentController;
  final FocusNode _productSearchFocus = FocusNode();
  String? _selectedPaymentMethod;
  String? _selectedWarehouseId;
  List<SaleItem> _items = [];
  List<Product> _products = [];
  List<Warehouse> _warehouses = [];
  Product? _selectedProduct;
  List<Product> _filteredProducts = [];
  bool _showProductSuggestions = false;
  double _taxRate = 0.0;
  double _discountPercent = 0.0;
  String _currencySymbol = '\$';
  Customer? _foundCustomer;
  CustomerGroup? _customerGroup;
  bool _isSearchingCustomer = false;

  static const String _defaultsRoute = '/sales/pos';
  String? _debitAccountId;
  String? _creditAccountId;

  final List<String> _paymentMethods = [
    'Cash',
    'Card',
    'Mobile Payment',
    'Bank Transfer',
    'Check',
    'Other'
  ];

  @override
  void initState() {
    super.initState();
    _customerNameController =
        TextEditingController(text: widget.billing?.customerName ?? '');
    _notesController = TextEditingController(text: widget.billing?.notes ?? '');
    _paymentReferenceController =
        TextEditingController(text: widget.billing?.paymentReference ?? '');
    _selectedPaymentMethod = widget.billing?.paymentMethod ?? 'Cash';
    _selectedWarehouseId = widget.billing?.warehouseId;
    _items = widget.billing != null ? List.from(widget.billing!.items) : [];
    // Calculate tax rate and discount percent from billing if exists
    if (widget.billing != null && widget.billing!.subtotal > 0) {
      _taxRate = widget.billing!.taxAmount > 0
          ? (widget.billing!.taxAmount / widget.billing!.subtotal) * 100
          : 0.0;
      _discountPercent = widget.billing!.discountAmount > 0
          ? (widget.billing!.discountAmount / widget.billing!.subtotal) * 100
          : 0.0;
    }
    _taxRateController = TextEditingController(text: _taxRate.toString());
    _discountPercentController =
        TextEditingController(text: _discountPercent.toString());
    _productSearchController.addListener(_onProductSearchChanged);
    _customerNameController.addListener(_onCustomerNameChanged);
    _loadCurrencySymbol();
    _loadDefaultAccounts();
    _loadData();
  }

  void _onCustomerNameChanged() {
    final customerName = _customerNameController.text.trim();
    if (customerName.isEmpty) {
      setState(() {
        _foundCustomer = null;
        _customerGroup = null;
      });
      return;
    }

    // Search for customer
    _searchCustomer(customerName);
  }

  Future<void> _searchCustomer(String name) async {
    setState(() {
      _isSearchingCustomer = true;
    });

    try {
      await CrmManagementService.initialize();
      if (!mounted) return;

      // Find customer by name (case-insensitive)
      final customers = CrmManagementService.getCustomers();
      final found = customers.firstWhere(
        (c) => c.name.toLowerCase() == name.toLowerCase(),
        orElse: () => Customer(
          id: '',
          name: '',
          createdAt: DateTime.now(),
        ),
      );

      if (found.id.isNotEmpty && mounted) {
        CustomerGroup? group;
        if (found.customerGroupId != null) {
          group =
              CrmManagementService.getCustomerGroupById(found.customerGroupId!);
        }

        setState(() {
          _foundCustomer = found;
          _customerGroup = group;
          _isSearchingCustomer = false;
        });
      } else {
        setState(() {
          _foundCustomer = null;
          _customerGroup = null;
          _isSearchingCustomer = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _foundCustomer = null;
          _customerGroup = null;
          _isSearchingCustomer = false;
        });
      }
    }
  }

  Future<void> _loadDefaultAccounts() async {
    try {
      await AccountManagementService.initialize();
      if (!mounted) return;
      final settingsProvider =
          Provider.of<SettingsProvider>(context, listen: false);
      final defaults =
          settingsProvider.settings.salesBillingAccountDefaults[_defaultsRoute];

      final debitId = defaults?['debitAccountId'];
      final creditId = defaults?['creditAccountId'];
      setState(() {
        _debitAccountId = debitId;
        _creditAccountId = creditId;
      });
    } catch (_) {
      // ignore
    }
  }

  Future<void> _loadCurrencySymbol() async {
    try {
      await SettingsService.initializeSystemConfiguration();
      setState(() {
        _currencySymbol = SettingsService.getCurrencySymbol();
      });
    } catch (e) {
      // Use default if error
      _currencySymbol = '\$';
    }
  }

  Future<void> _loadData() async {
    try {
      await InventoryManagementService.initialize();
      await CrmManagementService.initialize();
      if (mounted) {
        setState(() {
          _products = InventoryManagementService.getProducts();
          _warehouses = InventoryManagementService.getWarehouses();
          if (_warehouses.isNotEmpty && _selectedWarehouseId == null) {
            _selectedWarehouseId = _warehouses.first.id;
          }
        });
      }
    } catch (e) {
      // Handle error silently
    }
  }

  int _availableStockForItem(SaleItem item) {
    for (final p in _products) {
      if (p.id == item.productId) return p.stock;
    }
    return 0;
  }

  @override
  void dispose() {
    _customerNameController.removeListener(_onCustomerNameChanged);
    _customerNameController.dispose();
    _notesController.dispose();
    _paymentReferenceController.dispose();
    _productSearchController.dispose();
    _quantityController.dispose();
    _discountController.dispose();
    _taxRateController.dispose();
    _discountPercentController.dispose();
    _productSearchFocus.dispose();
    super.dispose();
  }

  double get _subtotal {
    return _items.fold(0.0, (sum, item) => sum + item.total);
  }

  double get _taxAmount {
    return _subtotal * (_taxRate / 100);
  }

  double get _discountAmount {
    return _subtotal * (_discountPercent / 100);
  }

  double get _totalAmount {
    return _subtotal + _taxAmount - _discountAmount;
  }

  void _onProductSearchChanged() {
    final query = _productSearchController.text.toLowerCase().trim();
    if (query.isEmpty) {
      setState(() {
        _filteredProducts = [];
        _showProductSuggestions = false;
        _selectedProduct = null;
      });
      return;
    }

    setState(() {
      _filteredProducts = _products.where((product) {
        return product.name.toLowerCase().contains(query) ||
            product.sku.toLowerCase().contains(query) ||
            (product.barcode?.toLowerCase().contains(query) ?? false);
      }).toList();
      _showProductSuggestions = _filteredProducts.isNotEmpty;

      // Auto-select if there's an exact match by name, SKU, or barcode
      if (_filteredProducts.length == 1) {
        final product = _filteredProducts.first;
        final productNameLower = product.name.toLowerCase();
        final productSkuLower = product.sku.toLowerCase();
        final productBarcodeLower = product.barcode?.toLowerCase() ?? '';

        if (productNameLower == query ||
            productSkuLower == query ||
            productBarcodeLower == query) {
          // Exact match found - auto-select it
          _selectedProduct = product;
        } else {
          _selectedProduct = null;
        }
      } else {
        // Check for exact match in multiple results
        final exactMatch = _filteredProducts.firstWhere(
          (product) {
            final productNameLower = product.name.toLowerCase();
            final productSkuLower = product.sku.toLowerCase();
            final productBarcodeLower = product.barcode?.toLowerCase() ?? '';
            return productNameLower == query ||
                productSkuLower == query ||
                productBarcodeLower == query;
          },
          orElse: () => Product(
            id: '',
            name: '',
            sku: '',
            price: 0,
            costPrice: 0,
            createdAt: DateTime.now(),
          ),
        );

        if (exactMatch.id.isNotEmpty) {
          _selectedProduct = exactMatch;
        } else {
          _selectedProduct = null;
        }
      }
    });
  }

  void _selectProduct(Product product) {
    setState(() {
      _selectedProduct = product;
      _productSearchController.text = product.name;
      _showProductSuggestions = false;
      _productSearchFocus.unfocus();
    });
  }

  void _scanQRCode() async {
    final result = await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => _QRScannerScreen(),
      ),
    );

    if (result != null && result is String) {
      // Search for product by barcode
      final product = _products.firstWhere(
        (p) => p.barcode == result,
        orElse: () => Product(
          id: '',
          name: '',
          sku: '',
          price: 0,
          costPrice: 0,
          createdAt: DateTime.now(),
        ),
      );

      if (product.id.isNotEmpty) {
        _selectProduct(product);
      } else {
        if (mounted) {
          ErrorDialog.show(
            context: context,
            title: 'Product Not Found',
            message: 'No product found with barcode: $result',
          );
        }
      }
    }
  }

  Future<void> _showProductDetailsDialog(
      Product product, BuildContext dialogContext) async {
    // Get all sales where this product was used
    await SalesManagementService.initialize();
    // Refresh to get latest data
    await SalesManagementService.refreshFromFiles();
    final allBillings = await SalesManagementService.getPosBillingsRefreshed();
    final allInvoices =
        await SalesManagementService.getSalesInvoicesRefreshed();

    // Find sales containing this product
    final salesWithProduct = <Map<String, dynamic>>[];

    for (final billing in allBillings) {
      final hasProduct =
          billing.items.any((item) => item.productId == product.id);
      if (hasProduct) {
        salesWithProduct.add({
          'type': 'POS',
          'number': billing.saleNumber,
          'date': billing.createdAt,
          'customer': billing.customerName ?? 'Walk-in',
          'amount': billing.totalAmount,
        });
      }
    }

    for (final invoice in allInvoices) {
      final hasProduct =
          invoice.items.any((item) => item.productId == product.id);
      if (hasProduct) {
        salesWithProduct.add({
          'type': 'Invoice',
          'number': invoice.invoiceNumber,
          'date': invoice.invoiceDate,
          'customer': invoice.customerName ?? '-',
          'amount': invoice.totalAmount,
        });
      }
    }

    // Sort by date descending
    salesWithProduct.sort(
        (a, b) => (b['date'] as DateTime).compareTo(a['date'] as DateTime));

    if (!mounted) return;
    final theme = Theme.of(context);

    await showDialog(
      context: context,
      builder: (context) => Dialog(
        child: Container(
          width: 700,
          constraints: const BoxConstraints(maxHeight: 600),
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      product.name,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: theme.textTheme.titleLarge?.color,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
              const Divider(height: 20),
              // Product Details
              Text(
                'Product Details',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: theme.textTheme.titleMedium?.color,
                ),
              ),
              const SizedBox(height: 10),
              _detailRow('SKU:', product.sku, theme),
              _detailRow('Barcode:', product.barcode ?? '-', theme),
              _detailRow('Price:',
                  '$_currencySymbol${product.price.toStringAsFixed(2)}', theme),
              _detailRow(
                  'Cost Price:',
                  '$_currencySymbol${product.costPrice.toStringAsFixed(2)}',
                  theme),
              _detailRow(
                'Stock:',
                product.stock.toString(),
                theme,
                textColor: product.stock > 0
                    ? Colors.green.shade700
                    : Colors.red.shade700,
              ),
              if (product.description != null &&
                  product.description!.isNotEmpty) ...[
                const SizedBox(height: 8),
                _detailRow('Description:', product.description!, theme),
              ],
              const Divider(height: 24),
              // Sales History
              Row(
                children: [
                  Text(
                    'Sales History (${salesWithProduct.length})',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: theme.textTheme.titleMedium?.color,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Flexible(
                child: salesWithProduct.isEmpty
                    ? Center(
                        child: Text(
                          'No sales found for this product',
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.textTheme.bodyMedium?.color,
                          ),
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: salesWithProduct.length,
                        itemBuilder: (context, index) {
                          final sale = salesWithProduct[index];
                          return InkWell(
                            onTap: () {
                              // Copy sale number to clipboard
                              Clipboard.setData(ClipboardData(
                                  text: sale['number'] as String));
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                      'Sale number "${sale['number']}" copied to clipboard'),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              margin: const EdgeInsets.only(bottom: 4),
                              decoration: BoxDecoration(
                                border: Border.all(color: theme.dividerColor),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: sale['type'] == 'POS'
                                          ? Colors.blue.shade100
                                          : Colors.green.shade100,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                    child: Text(
                                      sale['type'] as String,
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w600,
                                        color: sale['type'] == 'POS'
                                            ? Colors.blue.shade800
                                            : Colors.green.shade800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              sale['number'] as String,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: theme.primaryColor,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Icon(
                                              Icons.copy,
                                              size: 12,
                                              color: theme.primaryColor,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Customer: ${sale['customer']} | Date: ${(sale['date'] as DateTime).day}/${(sale['date'] as DateTime).month}/${(sale['date'] as DateTime).year}',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: theme
                                                .textTheme.bodyMedium?.color,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '$_currencySymbol${(sale['amount'] as double).toStringAsFixed(2)}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: theme.textTheme.bodyLarge?.color,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      Navigator.of(dialogContext).pop();
                      _addProductDirectly(product);
                    },
                    child: const Text('Add to Sale'),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value, ThemeData theme,
      {Color? textColor}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color:
                    theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12,
                color: textColor ?? theme.textTheme.bodyLarge?.color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openProductsPicker() async {
    if (_products.isEmpty) {
      if (mounted) {
        InfoDialog.show(
          context: context,
          title: 'Products',
          message: 'No products available.',
        );
      }
      return;
    }

    final searchController = TextEditingController();
    var filtered = List<Product>.from(_products);

    await showDialog(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        return StatefulBuilder(
          builder: (context, setLocalState) {
            void applyFilter(String q) {
              final query = q.toLowerCase().trim();
              setLocalState(() {
                if (query.isEmpty) {
                  filtered = List<Product>.from(_products);
                } else {
                  filtered = _products.where((p) {
                    return p.name.toLowerCase().contains(query) ||
                        p.sku.toLowerCase().contains(query) ||
                        (p.barcode?.toLowerCase().contains(query) ?? false);
                  }).toList();
                }
              });
            }

            return AlertDialog(
              titlePadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              actionsPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              title: Row(
                children: [
                  const Icon(Icons.inventory_2_outlined, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    'Products',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: theme.textTheme.titleLarge?.color,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
              content: SizedBox(
                width: 640,
                height: 420,
                child: Column(
                  children: [
                    TextField(
                      controller: searchController,
                      decoration: InputDecoration(
                        labelText: 'Search products',
                        labelStyle: const TextStyle(fontSize: 11),
                        prefixIcon: const Icon(Icons.search, size: 18),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(2),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 10),
                      ),
                      style: const TextStyle(fontSize: 12),
                      onChanged: applyFilter,
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: theme.dividerColor),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: filtered.isEmpty
                            ? Center(
                                child: Text(
                                  'No products found',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: theme.textTheme.bodyMedium?.color,
                                  ),
                                ),
                              )
                            : Column(
                                children: [
                                  // Header row
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: theme.primaryColor
                                          .withValues(alpha: 0.1),
                                      border: Border(
                                        bottom: BorderSide(
                                            color: theme.dividerColor),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          flex: 3,
                                          child: Text(
                                            'Product',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: theme
                                                  .textTheme.titleLarge?.color,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 2,
                                          child: Text(
                                            'SKU',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: theme
                                                  .textTheme.titleLarge?.color,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 1,
                                          child: Text(
                                            'Stock',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: theme
                                                  .textTheme.titleLarge?.color,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 1,
                                          child: Text(
                                            'Price',
                                            textAlign: TextAlign.right,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: theme
                                                  .textTheme.titleLarge?.color,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 40),
                                      ],
                                    ),
                                  ),
                                  // Products list
                                  Expanded(
                                    child: ListView.separated(
                                      itemCount: filtered.length,
                                      separatorBuilder: (_, __) => Divider(
                                        height: 1,
                                        color: theme.dividerColor,
                                      ),
                                      itemBuilder: (context, index) {
                                        final product = filtered[index];
                                        return InkWell(
                                          onTap: () {
                                            _showProductDetailsDialog(
                                                product, dialogContext);
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 12, vertical: 8),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  flex: 3,
                                                  child: Text(
                                                    product.name,
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: theme.textTheme
                                                          .bodyLarge?.color,
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                Expanded(
                                                  flex: 2,
                                                  child: Text(
                                                    product.sku,
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      color: theme.textTheme
                                                          .bodyMedium?.color,
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                Expanded(
                                                  flex: 1,
                                                  child: Center(
                                                    child: Container(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                          horizontal: 6,
                                                          vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: product.stock > 0
                                                            ? Colors
                                                                .green.shade100
                                                            : Colors
                                                                .red.shade100,
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(4),
                                                        border: Border.all(
                                                          color:
                                                              product.stock > 0
                                                                  ? Colors.green
                                                                      .shade300
                                                                  : Colors.red
                                                                      .shade300,
                                                        ),
                                                      ),
                                                      child: Text(
                                                        product.stock
                                                            .toString(),
                                                        style: TextStyle(
                                                          fontSize: 10,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color:
                                                              product.stock > 0
                                                                  ? Colors.green
                                                                      .shade800
                                                                  : Colors.red
                                                                      .shade800,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                Expanded(
                                                  flex: 1,
                                                  child: Text(
                                                    '$_currencySymbol${product.price.toStringAsFixed(2)}',
                                                    textAlign: TextAlign.right,
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      color: theme.textTheme
                                                          .bodyLarge?.color,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                IconButton(
                                                  icon: Icon(
                                                      Icons.add_circle_outline,
                                                      size: 18,
                                                      color:
                                                          theme.primaryColor),
                                                  onPressed: () {
                                                    Navigator.of(dialogContext)
                                                        .pop();
                                                    _addProductDirectly(
                                                        product);
                                                  },
                                                  padding: EdgeInsets.zero,
                                                  constraints:
                                                      const BoxConstraints(),
                                                  tooltip: 'Add to Sale',
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Close'),
                ),
              ],
            );
          },
        );
      },
    );

    searchController.dispose();
  }

  void _removeItem(int index) {
    setState(() {
      _items.removeAt(index);
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_items.isEmpty) {
      ErrorDialog.show(
        context: context,
        title: 'Validation Error',
        message: 'Please add at least one item to the sale.',
      );
      return;
    }
    if (_debitAccountId == null || _creditAccountId == null) {
      ErrorDialog.show(
        context: context,
        title: 'Validation Error',
        message:
            'Please set default Debit and Credit accounts in Settings → System Controls → Default Accounts, then try again.',
      );
      return;
    }

    try {
      final sessionProvider =
          Provider.of<SessionProvider>(context, listen: false);
      final currentUser = sessionProvider.currentUser;

      final billing = PosBilling(
        id: widget.billing?.id ??
            DateTime.now().millisecondsSinceEpoch.toString(),
        saleNumber: widget.billing?.saleNumber ?? '',
        customerName: _customerNameController.text.isEmpty
            ? null
            : _customerNameController.text,
        items: _items,
        subtotal: _subtotal,
        taxAmount: _taxAmount,
        discountAmount: _discountAmount,
        totalAmount: _totalAmount,
        paymentMethod: _selectedPaymentMethod!,
        paymentReference: _paymentReferenceController.text.isEmpty
            ? null
            : _paymentReferenceController.text,
        status: widget.billing?.status ?? 'Completed',
        notes: _notesController.text.isEmpty ? null : _notesController.text,
        warehouseId: _selectedWarehouseId,
        createdBy: currentUser?.id ?? '',
        createdAt: widget.billing?.createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
      );

      PosBilling savedBilling;
      if (widget.billing == null) {
        savedBilling = await SalesManagementService.createPosBilling(billing,
            userId: currentUser?.id);

        // Update customer purchases and loyalty points if customer exists
        if (billing.customerName != null && billing.customerName!.isNotEmpty) {
          try {
            await CrmManagementService.initialize();
            await CrmManagementService.updateCustomerFromSale(
              customerName: billing.customerName!,
              saleAmount: billing.totalAmount,
              saleDate: savedBilling.createdAt,
              saleReference: savedBilling.saleNumber,
              userId: currentUser?.id,
            );
          } catch (e) {
            // Log error but don't fail the sale
            print('Error updating customer from sale: $e');
          }
        }

        // Create accounting transaction using debit and credit accounts from System Controls
        await AccountManagementService.upsertTransactionForReference(
          type: 'SalesPOS',
          referenceType: 'PosBilling',
          referenceId: savedBilling.id,
          referenceNo: savedBilling.saleNumber,
          voucherDate: savedBilling.createdAt,
          debitAccountId: _debitAccountId!,
          creditAccountId: _creditAccountId!,
          amount: savedBilling.totalAmount,
          narration: 'POS Sale ${savedBilling.saleNumber}',
          approvalStatus: 'Pending',
          userId: currentUser?.id,
        );
      } else {
        savedBilling = await SalesManagementService.updatePosBilling(billing,
            userId: currentUser?.id);

        // Update accounting transaction using debit and credit accounts from System Controls
        await AccountManagementService.upsertTransactionForReference(
          type: 'SalesPOS',
          referenceType: 'PosBilling',
          referenceId: savedBilling.id,
          referenceNo: savedBilling.saleNumber,
          voucherDate: savedBilling.createdAt,
          debitAccountId: _debitAccountId!,
          creditAccountId: _creditAccountId!,
          amount: savedBilling.totalAmount,
          narration: 'POS Billing ${savedBilling.saleNumber}',
          approvalStatus: 'Pending',
          userId: currentUser?.id,
        );
      }

      // Refresh notification count after creating transaction
      if (mounted) {
        final notificationProvider =
            Provider.of<NotificationProvider>(context, listen: false);
        await notificationProvider.refreshCount();
      }

      // Immediately refresh data from server/files to ensure latest records
      await SalesManagementService.refreshFromFiles();
      await AccountManagementService.refreshFromFiles();

      widget.onSaved();
    } catch (e) {
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Error',
          message: 'Failed to save POS sale: $e',
        );
      }
    }
  }

  void _updateItemQuantity(int index, String value) {
    // Allow empty string for clearing
    if (value.isEmpty) {
      setState(() {
        final item = _items[index];
        _items[index] = SaleItem(
          productId: item.productId,
          productName: item.productName,
          productSku: item.productSku,
          unitPrice: item.unitPrice,
          quantity: 0,
          discount: item.discount,
          total: 0.0,
        );
      });
      return;
    }

    // Only allow numbers
    if (!RegExp(r'^\d+$').hasMatch(value)) return;

    final quantity = int.tryParse(value) ?? 0;
    if (quantity <= 0) {
      setState(() {
        final item = _items[index];
        _items[index] = SaleItem(
          productId: item.productId,
          productName: item.productName,
          productSku: item.productSku,
          unitPrice: item.unitPrice,
          quantity: 0,
          discount: item.discount,
          total: 0.0,
        );
      });
      return;
    }

    // Check stock availability
    final availableStock = _availableStockForItem(_items[index]);
    if (quantity > availableStock) {
      // Show error message immediately
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Out of stock! Available: $availableStock',
              style: const TextStyle(color: Colors.white),
            ),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 2),
          ),
        );
      }
      // Set to max available stock
      final maxQuantity = availableStock > 0 ? availableStock : 1;
      setState(() {
        final item = _items[index];
        final itemTotal = (item.unitPrice * maxQuantity) - item.discount;
        _items[index] = SaleItem(
          productId: item.productId,
          productName: item.productName,
          productSku: item.productSku,
          unitPrice: item.unitPrice,
          quantity: maxQuantity,
          discount: item.discount,
          total: itemTotal,
        );
      });
      return;
    }

    setState(() {
      final item = _items[index];
      final itemTotal = (item.unitPrice * quantity) - item.discount;
      _items[index] = SaleItem(
        productId: item.productId,
        productName: item.productName,
        productSku: item.productSku,
        unitPrice: item.unitPrice,
        quantity: quantity,
        discount: item.discount,
        total: itemTotal,
      );
    });
  }

  void _increaseItemQuantity(int index) {
    final item = _items[index];
    final currentQty = item.quantity;
    final availableStock = _availableStockForItem(item);
    final newQty = currentQty + 1;

    if (newQty > availableStock) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Out of stock! Available: $availableStock',
              style: const TextStyle(color: Colors.white),
            ),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return;
    }

    setState(() {
      final itemTotal = (item.unitPrice * newQty) - item.discount;
      _items[index] = SaleItem(
        productId: item.productId,
        productName: item.productName,
        productSku: item.productSku,
        unitPrice: item.unitPrice,
        quantity: newQty,
        discount: item.discount,
        total: itemTotal,
      );
    });
  }

  void _decreaseItemQuantity(int index) {
    final item = _items[index];
    final currentQty = item.quantity;
    if (currentQty <= 1) {
      _removeItem(index);
      return;
    }

    final newQty = currentQty - 1;
    setState(() {
      final itemTotal = (item.unitPrice * newQty) - item.discount;
      _items[index] = SaleItem(
        productId: item.productId,
        productName: item.productName,
        productSku: item.productSku,
        unitPrice: item.unitPrice,
        quantity: newQty,
        discount: item.discount,
        total: itemTotal,
      );
    });
  }

  void _updateItemDiscount(int index, String value) {
    // Allow empty string for clearing
    if (value.isEmpty) {
      setState(() {
        final item = _items[index];
        final itemTotal = (item.unitPrice * item.quantity);
        _items[index] = SaleItem(
          productId: item.productId,
          productName: item.productName,
          productSku: item.productSku,
          unitPrice: item.unitPrice,
          quantity: item.quantity,
          discount: 0.0,
          total: itemTotal,
        );
      });
      return;
    }

    // Only allow numbers and decimal point
    if (!RegExp(r'^\d*\.?\d*$').hasMatch(value)) return;

    final discount = double.tryParse(value) ?? 0.0;

    setState(() {
      final item = _items[index];
      // Ensure discount doesn't exceed line total
      final maxDiscount = item.unitPrice * item.quantity;
      final finalDiscount = discount > maxDiscount
          ? maxDiscount
          : (discount < 0 ? 0.0 : discount);
      final itemTotal = (item.unitPrice * item.quantity) - finalDiscount;
      _items[index] = SaleItem(
        productId: item.productId,
        productName: item.productName,
        productSku: item.productSku,
        unitPrice: item.unitPrice,
        quantity: item.quantity,
        discount: finalDiscount,
        total: itemTotal > 0 ? itemTotal : 0.0,
      );
    });
  }

  void _addProductDirectly(Product product) {
    // Check if product already exists in items
    final existingIndex =
        _items.indexWhere((item) => item.productId == product.id);

    if (existingIndex >= 0) {
      // Product already exists, increase quantity if stock allows
      final existingItem = _items[existingIndex];
      final availableStock = _availableStockForItem(existingItem);
      final newQty = existingItem.quantity + 1;

      if (newQty > availableStock) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Out of stock! Available: $availableStock',
                style: const TextStyle(color: Colors.white),
              ),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 2),
            ),
          );
        }
        return;
      }

      setState(() {
        final itemTotal =
            (existingItem.unitPrice * newQty) - existingItem.discount;
        _items[existingIndex] = SaleItem(
          productId: existingItem.productId,
          productName: existingItem.productName,
          productSku: existingItem.productSku,
          unitPrice: existingItem.unitPrice,
          quantity: newQty,
          discount: existingItem.discount,
          total: itemTotal,
        );
      });
    } else {
      // Check stock before adding
      if (product.stock <= 0) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Out of stock!',
                style: TextStyle(color: Colors.white),
              ),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 2),
            ),
          );
        }
        return;
      }

      final item = SaleItem(
        productId: product.id,
        productName: product.name,
        productSku: product.sku,
        unitPrice: product.price,
        quantity: 1,
        discount: 0.0,
        total: product.price,
      );

      setState(() {
        _items.add(item);
        _productSearchController.clear();
        _showProductSuggestions = false;
        _productSearchFocus.unfocus();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screenSize = MediaQuery.of(context).size;
    print(screenSize);
    return Dialog(
      backgroundColor: theme.scaffoldBackgroundColor,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final dialogWidth =
              screenSize.width > 900 ? 900.0 : screenSize.width * 0.95;
          final dialogHeight = screenSize.height * 0.9;

          return Container(
            width: dialogWidth,
            constraints: BoxConstraints(
              maxHeight: dialogHeight,
              maxWidth: dialogWidth,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    border: Border(
                      bottom: BorderSide(color: theme.dividerColor, width: 1),
                    ),
                  ),
                  child: Row(
                    children: [
                      Text(
                        widget.billing == null
                            ? 'New POS Sale'
                            : 'Edit POS Sale',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: theme.textTheme.titleLarge?.color,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => Navigator.of(context).pop(),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                ),
                // Content
                Flexible(
                  child: GestureDetector(
                    onTap: () {
                      if (_showProductSuggestions) {
                        setState(() {
                          _showProductSuggestions = false;
                          _productSearchFocus.unfocus();
                        });
                      }
                    },
                    child: SingleChildScrollView(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Row 1: Customer
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextFormField(
                                    controller: _customerNameController,
                                    decoration: InputDecoration(
                                      labelText: 'Customer',
                                      labelStyle: const TextStyle(fontSize: 11),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(2),
                                        borderSide: BorderSide(
                                            color: theme.dividerColor),
                                      ),
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 10),
                                      suffixIcon: _isSearchingCustomer
                                          ? const SizedBox(
                                              width: 20,
                                              height: 20,
                                              child: Padding(
                                                padding: EdgeInsets.all(12),
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                ),
                                              ),
                                            )
                                          : _foundCustomer != null
                                              ? const Icon(
                                                  Icons.check_circle,
                                                  color: Colors.green,
                                                  size: 20,
                                                )
                                              : null,
                                    ),
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  // Customer Info Card
                                  if (_foundCustomer != null) ...[
                                    const SizedBox(height: 8),
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: Colors.green.shade50,
                                        border: Border.all(
                                          color: Colors.green.shade200,
                                          width: 1,
                                        ),
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Icon(
                                                Icons.person,
                                                size: 16,
                                                color: Colors.green.shade700,
                                              ),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  _foundCustomer!.name,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                    color:
                                                        Colors.green.shade900,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (_foundCustomer!.email != null ||
                                              _foundCustomer!.phone !=
                                                  null) ...[
                                            const SizedBox(height: 4),
                                            if (_foundCustomer!.phone != null)
                                              Text(
                                                'Phone: ${_foundCustomer!.phone}',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.green.shade800,
                                                ),
                                              ),
                                            if (_foundCustomer!.email != null)
                                              Text(
                                                'Email: ${_foundCustomer!.email}',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.green.shade800,
                                                ),
                                              ),
                                          ],
                                          if (_customerGroup != null) ...[
                                            const SizedBox(height: 4),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2),
                                              decoration: BoxDecoration(
                                                color: Colors.green.shade100,
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                'Group: ${_customerGroup!.name} (${_customerGroup!.discountPercent.toStringAsFixed(0)}% discount)',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w500,
                                                  color: Colors.green.shade900,
                                                ),
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              Text(
                                                'Total Purchases: ',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.green.shade800,
                                                ),
                                              ),
                                              Text(
                                                '$_currencySymbol${_foundCustomer!.totalPurchases.toStringAsFixed(2)}',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: Colors.green.shade900,
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Text(
                                                'Points: ',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.green.shade800,
                                                ),
                                              ),
                                              Text(
                                                '${_foundCustomer!.loyaltyPoints}',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: Colors.green.shade900,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 10),
                              // Row 2: Payment, Cash, and Warehouse
                              Row(
                                children: [
                                  Expanded(
                                    child: DropdownButtonFormField<String>(
                                      initialValue: _selectedPaymentMethod,
                                      decoration: InputDecoration(
                                        labelText: 'Payment',
                                        labelStyle:
                                            const TextStyle(fontSize: 11),
                                        border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(2),
                                          borderSide: BorderSide(
                                              color: theme.dividerColor),
                                        ),
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 10),
                                      ),
                                      items: _paymentMethods.map((method) {
                                        return DropdownMenuItem<String>(
                                          value: method,
                                          child: Text(method,
                                              style: const TextStyle(
                                                  fontSize: 12)),
                                        );
                                      }).toList(),
                                      onChanged: (value) {
                                        setState(() {
                                          _selectedPaymentMethod = value;
                                        });
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _paymentReferenceController,
                                      decoration: InputDecoration(
                                        labelText: 'Reference',
                                        labelStyle:
                                            const TextStyle(fontSize: 11),
                                        border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(2),
                                          borderSide: BorderSide(
                                              color: theme.dividerColor),
                                        ),
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 10),
                                      ),
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _warehouses.isNotEmpty
                                        ? DropdownButtonFormField<String>(
                                            initialValue: _selectedWarehouseId,
                                            decoration: InputDecoration(
                                              labelText: 'Warehouse',
                                              labelStyle:
                                                  const TextStyle(fontSize: 11),
                                              border: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(2),
                                                borderSide: BorderSide(
                                                    color: theme.dividerColor),
                                              ),
                                              contentPadding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 10),
                                            ),
                                            items: _warehouses.map((warehouse) {
                                              return DropdownMenuItem<String>(
                                                value: warehouse.id,
                                                child: Text(warehouse.name,
                                                    style: const TextStyle(
                                                        fontSize: 12)),
                                              );
                                            }).toList(),
                                            onChanged: (value) {
                                              setState(() {
                                                _selectedWarehouseId = value;
                                              });
                                            },
                                          )
                                        : Container(),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              // Two Column Layout: Left (Products/Items) and Right (Subtotal)
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxHeight: screenSize.height * 0.5,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Left Column: Add Product and Sale Items
                                    Expanded(
                                      flex: 3,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          // Add Product Section
                                          Text(
                                            'Add Product',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: theme
                                                  .textTheme.titleLarge?.color,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Stack(
                                            children: [
                                              TextField(
                                                controller:
                                                    _productSearchController,
                                                focusNode: _productSearchFocus,
                                                decoration: InputDecoration(
                                                  labelText: 'Search Product',
                                                  labelStyle: const TextStyle(
                                                      fontSize: 11),
                                                  border: OutlineInputBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            6),
                                                    borderSide: BorderSide(
                                                        color:
                                                            theme.dividerColor),
                                                  ),
                                                  contentPadding:
                                                      const EdgeInsets
                                                          .symmetric(
                                                          horizontal: 10,
                                                          vertical: 10),
                                                  prefixIcon: const Icon(
                                                      Icons.search,
                                                      size: 18),
                                                  suffixIcon: SizedBox(
                                                    width: 72,
                                                    child: Row(
                                                      mainAxisAlignment:
                                                          MainAxisAlignment.end,
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        IconButton(
                                                          icon: Icon(
                                                              Icons
                                                                  .inventory_2_outlined,
                                                              size: 18,
                                                              color: theme
                                                                  .primaryColor),
                                                          onPressed:
                                                              _openProductsPicker,
                                                          tooltip:
                                                              'View Products',
                                                          padding:
                                                              EdgeInsets.zero,
                                                          constraints:
                                                              const BoxConstraints(),
                                                        ),
                                                        const SizedBox(
                                                            width: 6),
                                                        IconButton(
                                                          icon: Icon(
                                                              Icons
                                                                  .qr_code_scanner,
                                                              size: 18,
                                                              color: theme
                                                                  .primaryColor),
                                                          onPressed:
                                                              _scanQRCode,
                                                          tooltip: 'Scan QR',
                                                          padding:
                                                              EdgeInsets.zero,
                                                          constraints:
                                                              const BoxConstraints(),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                                style: const TextStyle(
                                                    fontSize: 12),
                                                onChanged: (value) {
                                                  // Suggestions will show automatically via listener
                                                  setState(() {
                                                    if (value.isNotEmpty) {
                                                      _showProductSuggestions =
                                                          true;
                                                    }
                                                  });
                                                },
                                                onTap: () {
                                                  setState(() {
                                                    if (_productSearchController
                                                        .text.isNotEmpty) {
                                                      _showProductSuggestions =
                                                          true;
                                                    }
                                                  });
                                                },
                                                onSubmitted: (value) {
                                                  // When Enter is pressed, add the first suggestion or exact match
                                                  if (_selectedProduct !=
                                                      null) {
                                                    _addProductDirectly(
                                                        _selectedProduct!);
                                                  } else if (_filteredProducts
                                                      .isNotEmpty) {
                                                    _addProductDirectly(
                                                        _filteredProducts
                                                            .first);
                                                  }
                                                },
                                              ),
                                              // Product Suggestions Dropdown
                                              if (_showProductSuggestions &&
                                                  _filteredProducts.isNotEmpty)
                                                Positioned(
                                                  top: 48,
                                                  left: 0,
                                                  right: 0,
                                                  child: Container(
                                                    constraints:
                                                        const BoxConstraints(
                                                            maxHeight: 150),
                                                    decoration: BoxDecoration(
                                                      color: theme.cardColor,
                                                      border: Border.all(
                                                          color: theme
                                                              .dividerColor),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              6),
                                                      boxShadow: [
                                                        BoxShadow(
                                                          color: Colors.black
                                                              .withValues(
                                                                  alpha: 0.1),
                                                          blurRadius: 8,
                                                          offset: const Offset(
                                                              0, 2),
                                                        ),
                                                      ],
                                                    ),
                                                    child: ListView.builder(
                                                      shrinkWrap: true,
                                                      itemCount:
                                                          _filteredProducts
                                                              .length,
                                                      itemBuilder:
                                                          (context, index) {
                                                        final product =
                                                            _filteredProducts[
                                                                index];
                                                        final isSelected =
                                                            _selectedProduct
                                                                    ?.id ==
                                                                product.id;
                                                        return InkWell(
                                                          onTap: () =>
                                                              _addProductDirectly(
                                                                  product),
                                                          child: Container(
                                                            color: isSelected
                                                                ? theme
                                                                    .primaryColor
                                                                    .withValues(
                                                                        alpha:
                                                                            0.1)
                                                                : Colors
                                                                    .transparent,
                                                            padding:
                                                                const EdgeInsets
                                                                    .all(10),
                                                            child: Row(
                                                              children: [
                                                                Expanded(
                                                                  child: Column(
                                                                    crossAxisAlignment:
                                                                        CrossAxisAlignment
                                                                            .start,
                                                                    children: [
                                                                      Row(
                                                                        children: [
                                                                          Expanded(
                                                                            child:
                                                                                Text(
                                                                              product.name,
                                                                              style: TextStyle(
                                                                                fontSize: 11,
                                                                                fontWeight: FontWeight.w500,
                                                                                color: isSelected ? theme.primaryColor : theme.textTheme.bodyLarge?.color,
                                                                              ),
                                                                            ),
                                                                          ),
                                                                          if (isSelected)
                                                                            Icon(
                                                                              Icons.check_circle,
                                                                              size: 14,
                                                                              color: theme.primaryColor,
                                                                            ),
                                                                        ],
                                                                      ),
                                                                      const SizedBox(
                                                                          height:
                                                                              2),
                                                                      Text(
                                                                        'SKU: ${product.sku} | $_currencySymbol${product.price.toStringAsFixed(2)}',
                                                                        style:
                                                                            TextStyle(
                                                                          fontSize:
                                                                              10,
                                                                          color: theme
                                                                              .textTheme
                                                                              .bodyMedium
                                                                              ?.color,
                                                                        ),
                                                                      ),
                                                                    ],
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        );
                                                      },
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 12),
                                          // Sale Items Section
                                          Row(
                                            children: [
                                              Text(
                                                'Sale Items',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: theme.textTheme
                                                      .titleLarge?.color,
                                                ),
                                              ),
                                              const Spacer(),
                                              Text(
                                                '${_items.length} item${_items.length != 1 ? 's' : ''}',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  color: theme.textTheme
                                                      .bodyMedium?.color,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          // Sale Items List
                                          ConstrainedBox(
                                            constraints: BoxConstraints(
                                              maxHeight:
                                                  screenSize.height * 0.35,
                                            ),
                                            child: _items.isEmpty
                                                ? Container(
                                                    padding:
                                                        const EdgeInsets.all(
                                                            16),
                                                    decoration: BoxDecoration(
                                                      border: Border.all(
                                                          color: theme
                                                              .dividerColor),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              6),
                                                    ),
                                                    child: Center(
                                                      child: Text(
                                                        'No items added',
                                                        style: TextStyle(
                                                          fontSize: 11,
                                                          color: theme
                                                              .textTheme
                                                              .bodyMedium
                                                              ?.color,
                                                        ),
                                                      ),
                                                    ),
                                                  )
                                                : Container(
                                                    decoration: BoxDecoration(
                                                      border: Border.all(
                                                          color: theme
                                                              .dividerColor),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              6),
                                                    ),
                                                    child: ListView.separated(
                                                      shrinkWrap: true,
                                                      itemCount: _items.length,
                                                      separatorBuilder:
                                                          (_, __) => Divider(
                                                              height: 1,
                                                              color: theme
                                                                  .dividerColor),
                                                      itemBuilder:
                                                          (context, index) {
                                                        final item =
                                                            _items[index];
                                                        final availableStock =
                                                            _availableStockForItem(
                                                                item);
                                                        return Padding(
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                                  horizontal: 8,
                                                                  vertical: 6),
                                                          child: Row(
                                                            children: [
                                                              // Product Info
                                                              Expanded(
                                                                flex: 2,
                                                                child: Column(
                                                                  crossAxisAlignment:
                                                                      CrossAxisAlignment
                                                                          .start,
                                                                  children: [
                                                                    Text(
                                                                      item.productName,
                                                                      style:
                                                                          TextStyle(
                                                                        fontSize:
                                                                            11,
                                                                        fontWeight:
                                                                            FontWeight.w700,
                                                                        color: theme
                                                                            .textTheme
                                                                            .bodyLarge
                                                                            ?.color,
                                                                      ),
                                                                      maxLines:
                                                                          1,
                                                                      overflow:
                                                                          TextOverflow
                                                                              .ellipsis,
                                                                    ),
                                                                    const SizedBox(
                                                                        height:
                                                                            2),
                                                                    Text(
                                                                      'SKU: ${item.productSku} | Avl: $availableStock',
                                                                      style:
                                                                          TextStyle(
                                                                        fontSize:
                                                                            9,
                                                                        color: theme
                                                                            .textTheme
                                                                            .bodyMedium
                                                                            ?.color,
                                                                      ),
                                                                    ),
                                                                  ],
                                                                ),
                                                              ),
                                                              // Quantity Input with Up/Down arrows
                                                              Container(
                                                                width: 80,
                                                                decoration:
                                                                    BoxDecoration(
                                                                  border: Border.all(
                                                                      color: theme
                                                                          .dividerColor),
                                                                  borderRadius:
                                                                      BorderRadius
                                                                          .circular(
                                                                              4),
                                                                ),
                                                                child: Row(
                                                                  children: [
                                                                    SizedBox(
                                                                      width: 50,
                                                                      child:
                                                                          TextField(
                                                                        controller: TextEditingController(
                                                                            text: item.quantity
                                                                                .toString())
                                                                          ..selection =
                                                                              TextSelection.collapsed(offset: item.quantity.toString().length),
                                                                        decoration:
                                                                            const InputDecoration(
                                                                          labelText:
                                                                              'Qty',
                                                                          labelStyle:
                                                                              TextStyle(fontSize: 10),
                                                                          border:
                                                                              InputBorder.none,
                                                                          contentPadding: EdgeInsets.symmetric(
                                                                              horizontal: 6,
                                                                              vertical: 6),
                                                                        ),
                                                                        keyboardType:
                                                                            TextInputType.number,
                                                                        inputFormatters: [
                                                                          FilteringTextInputFormatter
                                                                              .digitsOnly,
                                                                        ],
                                                                        style: const TextStyle(
                                                                            fontSize:
                                                                                11),
                                                                        textAlign:
                                                                            TextAlign.center,
                                                                        onChanged: (value) => _updateItemQuantity(
                                                                            index,
                                                                            value),
                                                                      ),
                                                                    ),
                                                                    Column(
                                                                      mainAxisSize:
                                                                          MainAxisSize
                                                                              .min,
                                                                      children: [
                                                                        InkWell(
                                                                          onTap: () =>
                                                                              _increaseItemQuantity(index),
                                                                          child:
                                                                              Container(
                                                                            width:
                                                                                28,
                                                                            height:
                                                                                16,
                                                                            decoration:
                                                                                BoxDecoration(
                                                                              border: Border(
                                                                                left: BorderSide(color: theme.dividerColor),
                                                                                bottom: BorderSide(color: theme.dividerColor),
                                                                              ),
                                                                            ),
                                                                            child:
                                                                                Icon(
                                                                              Icons.keyboard_arrow_up,
                                                                              size: 14,
                                                                              color: theme.primaryColor,
                                                                            ),
                                                                          ),
                                                                        ),
                                                                        InkWell(
                                                                          onTap: () =>
                                                                              _decreaseItemQuantity(index),
                                                                          child:
                                                                              Container(
                                                                            width:
                                                                                28,
                                                                            height:
                                                                                16,
                                                                            decoration:
                                                                                BoxDecoration(
                                                                              border: Border(
                                                                                left: BorderSide(color: theme.dividerColor),
                                                                              ),
                                                                            ),
                                                                            child:
                                                                                Icon(
                                                                              Icons.keyboard_arrow_down,
                                                                              size: 14,
                                                                              color: theme.primaryColor,
                                                                            ),
                                                                          ),
                                                                        ),
                                                                      ],
                                                                    ),
                                                                  ],
                                                                ),
                                                              ),
                                                              const SizedBox(
                                                                  width: 6),
                                                              // Discount Input
                                                              SizedBox(
                                                                width: 75,
                                                                child:
                                                                    TextField(
                                                                  controller: TextEditingController(
                                                                      text: item.discount >
                                                                              0
                                                                          ? item.discount.toStringAsFixed(
                                                                              2)
                                                                          : '')
                                                                    ..selection = TextSelection.collapsed(
                                                                        offset: item.discount >
                                                                                0
                                                                            ? item.discount.toStringAsFixed(2).length
                                                                            : 0),
                                                                  decoration:
                                                                      InputDecoration(
                                                                    labelText:
                                                                        'Disc',
                                                                    labelStyle: const TextStyle(
                                                                        fontSize:
                                                                            10),
                                                                    border:
                                                                        OutlineInputBorder(
                                                                      borderRadius:
                                                                          BorderRadius.circular(
                                                                              4),
                                                                      borderSide:
                                                                          BorderSide(
                                                                              color: theme.dividerColor),
                                                                    ),
                                                                    contentPadding: const EdgeInsets
                                                                        .symmetric(
                                                                        horizontal:
                                                                            6,
                                                                        vertical:
                                                                            6),
                                                                    suffixText: item.discount >
                                                                            0
                                                                        ? _currencySymbol
                                                                        : null,
                                                                    suffixStyle:
                                                                        TextStyle(
                                                                      fontSize:
                                                                          9,
                                                                      color: theme
                                                                          .textTheme
                                                                          .bodyMedium
                                                                          ?.color,
                                                                    ),
                                                                  ),
                                                                  keyboardType: const TextInputType
                                                                      .numberWithOptions(
                                                                      decimal:
                                                                          true),
                                                                  inputFormatters: [
                                                                    FilteringTextInputFormatter
                                                                        .allow(RegExp(
                                                                            r'^\d*\.?\d*')),
                                                                  ],
                                                                  style: const TextStyle(
                                                                      fontSize:
                                                                          11),
                                                                  textAlign:
                                                                      TextAlign
                                                                          .center,
                                                                  onChanged: (value) =>
                                                                      _updateItemDiscount(
                                                                          index,
                                                                          value),
                                                                ),
                                                              ),
                                                              const SizedBox(
                                                                  width: 6),
                                                              // Total
                                                              SizedBox(
                                                                width: 70,
                                                                child: Text(
                                                                  '$_currencySymbol${item.total.toStringAsFixed(2)}',
                                                                  style:
                                                                      TextStyle(
                                                                    fontSize:
                                                                        11,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                    color: theme
                                                                        .primaryColor,
                                                                  ),
                                                                  textAlign:
                                                                      TextAlign
                                                                          .right,
                                                                ),
                                                              ),
                                                              const SizedBox(
                                                                  width: 4),
                                                              // Delete Button
                                                              IconButton(
                                                                icon: const Icon(
                                                                    Icons
                                                                        .delete_outline,
                                                                    size: 16,
                                                                    color: Colors
                                                                        .red),
                                                                onPressed: () =>
                                                                    _removeItem(
                                                                        index),
                                                                padding:
                                                                    EdgeInsets
                                                                        .zero,
                                                                constraints:
                                                                    const BoxConstraints(),
                                                              ),
                                                            ],
                                                          ),
                                                        );
                                                      },
                                                    ),
                                                  ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    // Right Column: Subtotal Details
                                    Expanded(
                                      flex: 2,
                                      child: SingleChildScrollView(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              'Summary',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: theme.textTheme
                                                    .titleLarge?.color,
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            Container(
                                              padding: const EdgeInsets.all(12),
                                              decoration: BoxDecoration(
                                                color: theme.cardColor,
                                                border: Border.all(
                                                    color: theme.dividerColor),
                                                borderRadius:
                                                    BorderRadius.circular(2),
                                              ),
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .spaceBetween,
                                                    children: [
                                                      Text('Subtotal:',
                                                          style: TextStyle(
                                                              fontSize: 11,
                                                              color: theme
                                                                  .textTheme
                                                                  .bodyMedium
                                                                  ?.color)),
                                                      Text(
                                                          '$_currencySymbol${_subtotal.toStringAsFixed(2)}',
                                                          style: TextStyle(
                                                              fontSize: 11,
                                                              color: theme
                                                                  .textTheme
                                                                  .bodyMedium
                                                                  ?.color)),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 8),
                                                  TextFormField(
                                                    controller:
                                                        _taxRateController,
                                                    decoration: InputDecoration(
                                                      labelText: 'Tax %',
                                                      labelStyle:
                                                          const TextStyle(
                                                              fontSize: 10),
                                                      border:
                                                          OutlineInputBorder(
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(6),
                                                        borderSide: BorderSide(
                                                            color: theme
                                                                .dividerColor),
                                                      ),
                                                      contentPadding:
                                                          const EdgeInsets
                                                              .symmetric(
                                                              horizontal: 8,
                                                              vertical: 8),
                                                    ),
                                                    keyboardType:
                                                        TextInputType.number,
                                                    style: const TextStyle(
                                                        fontSize: 11),
                                                    onChanged: (value) {
                                                      setState(() {
                                                        _taxRate =
                                                            double.tryParse(
                                                                    value) ??
                                                                0.0;
                                                      });
                                                    },
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .spaceBetween,
                                                    children: [
                                                      Text('Tax:',
                                                          style: TextStyle(
                                                              fontSize: 10,
                                                              color: theme
                                                                  .textTheme
                                                                  .bodyMedium
                                                                  ?.color)),
                                                      Text(
                                                          '$_currencySymbol${_taxAmount.toStringAsFixed(2)}',
                                                          style: TextStyle(
                                                              fontSize: 10,
                                                              color: theme
                                                                  .textTheme
                                                                  .bodyMedium
                                                                  ?.color)),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 8),
                                                  TextFormField(
                                                    controller:
                                                        _discountPercentController,
                                                    decoration: InputDecoration(
                                                      labelText: 'Discount %',
                                                      labelStyle:
                                                          const TextStyle(
                                                              fontSize: 10),
                                                      border:
                                                          OutlineInputBorder(
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(6),
                                                        borderSide: BorderSide(
                                                            color: theme
                                                                .dividerColor),
                                                      ),
                                                      contentPadding:
                                                          const EdgeInsets
                                                              .symmetric(
                                                              horizontal: 8,
                                                              vertical: 8),
                                                    ),
                                                    keyboardType:
                                                        TextInputType.number,
                                                    style: const TextStyle(
                                                        fontSize: 11),
                                                    onChanged: (value) {
                                                      setState(() {
                                                        _discountPercent =
                                                            double.tryParse(
                                                                    value) ??
                                                                0.0;
                                                      });
                                                    },
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .spaceBetween,
                                                    children: [
                                                      Text('Discount:',
                                                          style: TextStyle(
                                                              fontSize: 10,
                                                              color: theme
                                                                  .textTheme
                                                                  .bodyMedium
                                                                  ?.color)),
                                                      Text(
                                                          '$_currencySymbol${_discountAmount.toStringAsFixed(2)}',
                                                          style: TextStyle(
                                                              fontSize: 10,
                                                              color: theme
                                                                  .textTheme
                                                                  .bodyMedium
                                                                  ?.color)),
                                                    ],
                                                  ),
                                                  const Divider(height: 12),
                                                  Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .spaceBetween,
                                                    children: [
                                                      Text('Total:',
                                                          style: TextStyle(
                                                              fontSize: 13,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                              color: theme
                                                                  .textTheme
                                                                  .titleLarge
                                                                  ?.color)),
                                                      Text(
                                                          '$_currencySymbol${_totalAmount.toStringAsFixed(2)}',
                                                          style: TextStyle(
                                                              fontSize: 13,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                              color: theme
                                                                  .primaryColor)),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(height: 12),
                                            // Details/Notes Field
                                            Text(
                                              'Notes',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: theme.textTheme
                                                    .titleLarge?.color,
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            ConstrainedBox(
                                              constraints: const BoxConstraints(
                                                minHeight: 80,
                                                maxHeight: 150,
                                              ),
                                              child: TextFormField(
                                                controller: _notesController,
                                                decoration: InputDecoration(
                                                  labelText: 'Details / Notes',
                                                  labelStyle: const TextStyle(
                                                      fontSize: 10),
                                                  border: OutlineInputBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            6),
                                                    borderSide: BorderSide(
                                                        color:
                                                            theme.dividerColor),
                                                  ),
                                                  contentPadding:
                                                      const EdgeInsets
                                                          .symmetric(
                                                          horizontal: 10,
                                                          vertical: 10),
                                                ),
                                                maxLines: null,
                                                textAlignVertical:
                                                    TextAlignVertical.top,
                                                style: const TextStyle(
                                                    fontSize: 11),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // Footer with Action Buttons
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    border: Border(
                      top: BorderSide(color: theme.dividerColor, width: 1),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text('Cancel',
                            style: TextStyle(
                                fontSize: 12,
                                color: theme.textTheme.bodyMedium?.color)),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        onPressed: _save,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 24, vertical: 10),
                        ),
                        child:
                            const Text('Save', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// QR Code Scanner Screen
class _QRScannerScreen extends StatefulWidget {
  @override
  State<_QRScannerScreen> createState() => _QRScannerScreenState();
}

class _QRScannerScreenState extends State<_QRScannerScreen> {
  final MobileScannerController controller = MobileScannerController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Scan QR Code'),
        backgroundColor: theme.primaryColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.flash_on),
            onPressed: () => controller.toggleTorch(),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: controller,
            onDetect: (capture) {
              final List<Barcode> barcodes = capture.barcodes;
              for (final barcode in barcodes) {
                if (barcode.rawValue != null) {
                  Navigator.of(context).pop(barcode.rawValue);
                  break;
                }
              }
            },
          ),
          // Overlay
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: Colors.white, width: 2),
              borderRadius: BorderRadius.circular(20),
            ),
            margin: const EdgeInsets.all(100),
          ),
        ],
      ),
    );
  }
}
