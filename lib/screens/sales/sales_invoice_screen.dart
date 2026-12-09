import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:printing/printing.dart';
import '../../services/sales_management_service.dart';
import '../../services/inventory_management_service.dart';
import '../../services/settings_service.dart';
import '../../services/sales_invoice_pdf_service.dart';
import '../../services/pos_billing_pdf_service.dart';
import '../../services/account_management_service.dart';
import '../../services/transaction_voucher_pdf_service.dart';
import '../../services/user_management_service.dart';
import '../../models/sales_invoice.dart';
import '../../models/pos_billing.dart';
import '../../models/product.dart';
import '../../models/warehouse.dart';
import '../../widgets/custom_dialog.dart';
import '../../widgets/pdf_loading_dialog.dart';
import '../../widgets/pdf_style_modal_helper.dart';
import '../../providers/session_provider.dart';
import '../../providers/settings_provider.dart';
import 'package:point_of_sale/theme/ace.dart';

class SalesInvoiceScreen extends StatefulWidget {
  const SalesInvoiceScreen({super.key});

  @override
  State<SalesInvoiceScreen> createState() => _SalesInvoiceScreenState();
}

class _SalesInvoiceScreenState extends State<SalesInvoiceScreen> {
  List<SalesInvoice> _invoices = [];
  List<PosBilling> _posBillings = [];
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
      if (mounted) {
        setState(() {
          _currencySymbol = SettingsService.getCurrencySymbol();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _currencySymbol = '\$';
        });
      }
    }
  }

  Future<void> _printInvoice(SalesInvoice invoice) async {
    final closeLoading = PdfLoadingDialog.show(
      context,
      message: 'Preparing Sales Invoice PDF…',
    );
    try {
      await SettingsService.initializeSystemConfiguration();
      final currencyCode =
          SettingsService.getDefaultCurrency()?.currencyCode ?? 'USD';
      final pdfBytes = await SalesInvoicePdfService.buildSalesInvoicePdfBytes(
        invoice,
        currencyCode: currencyCode,
      );
      closeLoading();
      await Printing.layoutPdf(
        name: 'Sales_Invoice_${invoice.invoiceNumber}.pdf',
        onLayout: (_) async => pdfBytes,
      );
    } on MissingPluginException catch (e) {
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

  Future<void> _downloadInvoicePdf(SalesInvoice invoice) async {
    final closeLoading = PdfLoadingDialog.show(
      context,
      message: 'Preparing Sales Invoice PDF…',
    );
    try {
      await SettingsService.initializeSystemConfiguration();
      final currencyCode =
          SettingsService.getDefaultCurrency()?.currencyCode ?? 'USD';
      final pdfBytes = await SalesInvoicePdfService.buildSalesInvoicePdfBytes(
        invoice,
        currencyCode: currencyCode,
      );
      closeLoading();
      await Printing.sharePdf(
        bytes: pdfBytes,
        filename: 'Sales_Invoice_${invoice.invoiceNumber}.pdf',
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

  Future<void> _printInvoiceVoucher(SalesInvoice invoice) async {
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
        referenceType: 'SalesInvoice',
        referenceId: invoice.id,
      );
      if (txn == null) throw Exception('No voucher found for this invoice.');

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

  Future<void> _downloadInvoiceVoucher(SalesInvoice invoice) async {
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
        referenceType: 'SalesInvoice',
        referenceId: invoice.id,
      );
      if (txn == null) throw Exception('No voucher found for this invoice.');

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
        final filteredInvoices =
            await SalesManagementService.loadSalesInvoicesFiltered(
          searchQuery: _searchQuery.isEmpty ? null : _searchQuery,
          startDate: _startDate,
          endDate: _endDate,
        );
        final filteredBillings =
            await SalesManagementService.loadPosBillingsFiltered(
          searchQuery: _searchQuery.isEmpty ? null : _searchQuery,
          startDate: _startDate,
          endDate: _endDate,
        );
        setState(() {
          _invoices = filteredInvoices;
          _posBillings = filteredBillings;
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

  Future<void> _performSearch() async {
    setState(() {
      _isSearching = true;
    });
    try {
      final filteredInvoices =
          await SalesManagementService.loadSalesInvoicesFiltered(
        searchQuery: _searchQuery.isEmpty ? null : _searchQuery,
        startDate: _startDate,
        endDate: _endDate,
      );
      final filteredBillings =
          await SalesManagementService.loadPosBillingsFiltered(
        searchQuery: _searchQuery.isEmpty ? null : _searchQuery,
        startDate: _startDate,
        endDate: _endDate,
      );
      if (mounted) {
        setState(() {
          _invoices = filteredInvoices;
          _posBillings = filteredBillings;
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

  // Unified list item for display
  List<Map<String, dynamic>> get _combinedItems {
    final items = <Map<String, dynamic>>[];

    // Add Sales Invoices
    for (final invoice in _invoices) {
      items.add({
        'type': 'invoice',
        'invoice': invoice,
        'billing': null,
        'displayNumber': invoice.invoiceNumber,
        'customerName': invoice.customerName ?? '-',
        'itemCount': invoice.items.length,
        'subtotal': invoice.subtotal,
        'taxAmount': invoice.taxAmount,
        'totalAmount': invoice.totalAmount,
        'date': invoice.invoiceDate,
        'dueDate': invoice.dueDate,
        'status': invoice.status,
        'createdAt': invoice.createdAt,
      });
    }

    // Add POS Billings
    for (final billing in _posBillings) {
      items.add({
        'type': 'pos',
        'invoice': null,
        'billing': billing,
        'displayNumber': billing.saleNumber,
        'customerName': billing.customerName ?? '-',
        'itemCount': billing.items.length,
        'subtotal': billing.subtotal,
        'taxAmount': billing.taxAmount,
        'totalAmount': billing.totalAmount,
        'date': billing.createdAt,
        'dueDate':
            billing.createdAt, // POS doesn't have due date, use created date
        'status': billing.status,
        'createdAt': billing.createdAt,
      });
    }

    // Sort by date (newest first)
    items.sort((a, b) =>
        (b['createdAt'] as DateTime).compareTo(a['createdAt'] as DateTime));

    return items;
  }

  List<Map<String, dynamic>> get _filteredItems {
    return _combinedItems;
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

  Future<void> _showInvoiceForm({SalesInvoice? invoice}) async {
    // Prevent editing if invoice is from POS Billing
    if (invoice != null &&
        SalesManagementService.isSalesInvoiceFromPosBilling(invoice)) {
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Cannot Edit',
          message:
              'This invoice is related to a POS Billing entry and cannot be edited. You can only print or download it.',
        );
      }
      return;
    }

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _SalesInvoiceFormDialog(
        invoice: invoice,
        onSaved: () {
          Navigator.of(dialogContext).pop();
          _loadData();
        },
      ),
    );
  }

  Future<void> _deleteInvoice(SalesInvoice invoice) async {
    // Prevent deletion if invoice is from POS Billing
    if (SalesManagementService.isSalesInvoiceFromPosBilling(invoice)) {
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Cannot Delete',
          message:
              'This invoice is related to a POS Billing entry and cannot be deleted directly. Please delete the POS Billing entry instead.',
        );
      }
      return;
    }

    final confirm = await ConfirmationDialog.show(
      context: context,
      title: 'Delete Sales Invoice',
      message:
          'Are you sure you want to delete invoice "${invoice.invoiceNumber}"?',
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
        await SalesManagementService.deleteSalesInvoice(invoice.id,
            userId: currentUser?.id);
        // Immediately refresh data from server/files
        await SalesManagementService.refreshFromFiles();
        await AccountManagementService.refreshFromFiles();
        _loadData();
        if (mounted) {
          SuccessDialog.show(
            context: context,
            title: 'Success',
            message: 'Sales invoice deleted successfully.',
          );
        }
      } catch (e) {
        if (mounted) {
          ErrorDialog.show(
            context: context,
            title: 'Error',
            message: 'Failed to delete sales invoice: $e',
          );
        }
      }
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

      final pdfBytes = await PosBillingPdfService.buildPosSalePdfBytes(
        billing,
        currencySymbol: currencySymbol,
        currencyCode: currencyCode,
      );

      closeLoading();
      await Printing.layoutPdf(
        name: 'POS_Sale_${billing.saleNumber}.pdf',
        onLayout: (_) async => pdfBytes,
      );
    } on MissingPluginException catch (e) {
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

      final pdfBytes = await PosBillingPdfService.buildPosSalePdfBytes(
        billing,
        currencySymbol: currencySymbol,
        currencyCode: currencyCode,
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

  Future<void> _showBillingDetailsDialog(PosBilling billing) async {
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

  Future<void> _showInvoiceDetailsDialog(SalesInvoice invoice) async {
    // Get currency code
    await SettingsService.initializeSystemConfiguration();
    final currencyCode =
        SettingsService.getDefaultCurrency()?.currencyCode ?? 'USD';

    // Get voucher number
    final voucher = AccountManagementService.getTransactionByReference(
      referenceType: 'SalesInvoice',
      referenceId: invoice.id,
    );
    final voucherNumber = voucher?.voucherNo ?? 'N/A';

    // Build PDF-style header
    final header = await PdfStyleModalHelper.buildPdfHeader(
      documentTitle: 'INVOICE',
      documentDate: 'Date: ${PdfStyleModalHelper.fmtDate(invoice.invoiceDate)}',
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
            // First row: Customer Name, Payment Terms, Status, Due Date
            Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                PdfStyleModalHelper.buildInfoItemInline(
                  'Customer Name',
                  invoice.customerName ?? 'Walk-in Customer',
                ),
                const SizedBox(width: 16),
                PdfStyleModalHelper.buildInfoItemInline(
                  'Payment Terms',
                  invoice.paymentTerms ?? 'N/A',
                ),
                const SizedBox(width: 16),
                PdfStyleModalHelper.buildInfoItemInline(
                  'Status',
                  invoice.status,
                ),
                const SizedBox(width: 16),
                PdfStyleModalHelper.buildInfoItemInline(
                  'Due Date',
                  PdfStyleModalHelper.fmtDate(invoice.dueDate),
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
                  'Date: ${PdfStyleModalHelper.fmtDate(invoice.invoiceDate)}',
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
                ...invoice.items.asMap().entries.map((entry) {
                  final index = entry.key;
                  final item = entry.value;
                  // Calculate item subtotal, tax, discount, and total
                  final itemSubtotal = item.unitPrice * item.quantity;
                  final taxRate = invoice.subtotal > 0
                      ? (invoice.taxAmount / invoice.subtotal)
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
            // Totals
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Left: Empty
                const Expanded(
                  child: SizedBox(),
                ),
                // Right: Totals in one row
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      'Sub total : ${fmtMoney(invoice.subtotal)}',
                      style: const TextStyle(fontSize: 9),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Tax : ${fmtMoney(invoice.taxAmount)}',
                      style: const TextStyle(fontSize: 9),
                    ),
                    if (invoice.discountAmount > 0) ...[
                      const SizedBox(width: 12),
                      Text(
                        'Discount : ${fmtMoney(invoice.discountAmount)}',
                        style: const TextStyle(fontSize: 9),
                      ),
                    ],
                    if (invoice.shippingAmount > 0) ...[
                      const SizedBox(width: 12),
                      Text(
                        'Shipping : ${fmtMoney(invoice.shippingAmount)}',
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
                        fmtMoney(invoice.totalAmount),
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
            if (invoice.notes != null && invoice.notes!.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'Notes:',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                invoice.notes!,
                style: const TextStyle(fontSize: 9),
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
      '/sales/invoice',
      'pdf',
    );
    final canDownload = UserManagementService.hasRoutePermissionType(
      currentUser,
      '/sales/invoice',
      'download',
    );
    var canEdit = UserManagementService.hasRoutePermissionType(
      currentUser,
      '/sales/invoice',
      'edit',
    );
    var canDelete = UserManagementService.hasRoutePermissionType(
      currentUser,
      '/sales/invoice',
      'delete',
    );
    var canAdd = UserManagementService.hasRoutePermissionType(
      currentUser,
      '/sales/invoice',
      'add',
    );
    canEdit = false;
    canDelete = false;
    canAdd = false;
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
                      'Sales Invoice',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w400,
                        color: Ace.title,
                      ),
                    ),
                    const Spacer(),
                    if (canAdd)
                      ElevatedButton.icon(
                        onPressed: () => _showInvoiceForm(),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('New Invoice'),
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
                    // Search Field
                    Expanded(
                      child: SizedBox(
                        height: 40,
                        child: TextField(
                          controller: _searchController,
                          textAlignVertical: TextAlignVertical.center,
                          decoration: InputDecoration(
                            hintText:
                                'Search by invoice/sale number, customer, or status...',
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
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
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
                    // Date From
                    SizedBox(
                      height: 40,
                      width: 140,
                      child: OutlinedButton(
                        onPressed: () async {
                          await _pickStartDate();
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
                    // Date To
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
                    // Search/Refresh Button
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
                : _filteredItems.isEmpty
                    ? Center(
                        child: Text(
                          'No sales invoices or POS sales found',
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
                                        label: Text('Invoice #',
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
                                        label: Text('Total',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Invoice Date',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Due Date',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Status',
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
                                  rows: _filteredItems.map((item) {
                                    final isPos = item['type'] == 'pos';
                                    final invoice =
                                        item['invoice'] as SalesInvoice?;
                                    final billing =
                                        item['billing'] as PosBilling?;

                                    final voucher = AccountManagementService
                                        .getTransactionByReference(
                                      referenceType:
                                          isPos ? 'PosBilling' : 'SalesInvoice',
                                      referenceId:
                                          isPos ? billing!.id : invoice!.id,
                                    );

                                    final showDetails = isPos
                                        ? () =>
                                            _showBillingDetailsDialog(billing!)
                                        : () =>
                                            _showInvoiceDetailsDialog(invoice!);

                                    final displayNumber =
                                        item['displayNumber'] as String;
                                    final customerName =
                                        item['customerName'] as String;
                                    final itemCount = item['itemCount'] as int;
                                    final subtotal = item['subtotal'] as double;
                                    final taxAmount =
                                        item['taxAmount'] as double;
                                    final totalAmount =
                                        item['totalAmount'] as double;
                                    final date = item['date'] as DateTime;
                                    final dueDate = item['dueDate'] as DateTime;
                                    final status = item['status'] as String;

                                    return DataRow(
                                      cells: [
                                        DataCell(
                                          ConstrainedBox(
                                            constraints: const BoxConstraints(
                                                maxWidth: 120),
                                            child: Row(
                                              children: [
                                                if (isPos)
                                                  Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                            right: 4),
                                                    child: Icon(
                                                      Icons.point_of_sale,
                                                      size: 14,
                                                      color: theme.primaryColor,
                                                    ),
                                                  ),
                                                Expanded(
                                                  child: Text(
                                                    displayNumber,
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight: isPos
                                                          ? FontWeight.w500
                                                          : FontWeight.normal,
                                                    ),
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    maxLines: 1,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          onTap: showDetails,
                                        ),
                                        DataCell(
                                          ConstrainedBox(
                                            constraints: const BoxConstraints(
                                                maxWidth: 150),
                                            child: Text(customerName,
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
                                            child: Text('$itemCount',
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
                                                '$_currencySymbol${subtotal.toStringAsFixed(2)}',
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
                                                '$_currencySymbol${taxAmount.toStringAsFixed(2)}',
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
                                                '$_currencySymbol${totalAmount.toStringAsFixed(2)}',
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
                                            child: Text(
                                                '${date.day}/${date.month}/${date.year}',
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
                                                isPos
                                                    ? '-'
                                                    : '${dueDate.day}/${dueDate.month}/${dueDate.year}',
                                                style: TextStyle(
                                                    fontSize: 12,
                                                    color: !isPos &&
                                                            dueDate.isBefore(
                                                                DateTime
                                                                    .now()) &&
                                                            status != 'Paid'
                                                        ? Colors.red
                                                        : theme.textTheme
                                                            .bodyMedium?.color),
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
                                              color: status == 'Paid' ||
                                                      status == 'Completed'
                                                  ? Colors.green.shade50
                                                  : status == 'Sent'
                                                      ? Colors.blue.shade50
                                                      : status == 'Draft'
                                                          ? Colors.grey.shade50
                                                          : status == 'Overdue'
                                                              ? Colors
                                                                  .red.shade50
                                                              : status ==
                                                                      'Cancelled'
                                                                  ? Colors.grey
                                                                      .shade300
                                                                  : Colors
                                                                      .orange
                                                                      .shade50,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Text(status,
                                                style: TextStyle(
                                                    fontSize: 12,
                                                    color: status == 'Paid' ||
                                                            status ==
                                                                'Completed'
                                                        ? Colors.green.shade700
                                                        : status == 'Sent'
                                                            ? Colors
                                                                .blue.shade700
                                                            : status == 'Draft'
                                                                ? Colors.grey
                                                                    .shade700
                                                                : status ==
                                                                        'Overdue'
                                                                    ? Colors.red
                                                                        .shade700
                                                                    : status ==
                                                                            'Cancelled'
                                                                        ? Colors
                                                                            .grey
                                                                            .shade700
                                                                        : Colors
                                                                            .orange
                                                                            .shade700,
                                                    fontWeight:
                                                        FontWeight.w500)),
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
                                                onPressed: isPos
                                                    ? () =>
                                                        _printBilling(billing!)
                                                    : () =>
                                                        _printInvoice(invoice!),
                                                tooltip: 'Print / PDF',
                                              ),
                                            if (canDownload)
                                              IconButton(
                                                icon: Icon(Icons.download,
                                                    size: 18,
                                                    color: theme.primaryColor),
                                                onPressed: isPos
                                                    ? () => _downloadBillingPdf(
                                                        billing!)
                                                    : () => _downloadInvoicePdf(
                                                        invoice!),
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
                                                onPressed: isPos
                                                    ? () =>
                                                        _printBillingVoucher(
                                                            billing!)
                                                    : () =>
                                                        _printInvoiceVoucher(
                                                            invoice!),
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
                                                onPressed: isPos
                                                    ? () =>
                                                        _downloadBillingVoucher(
                                                            billing!)
                                                    : () =>
                                                        _downloadInvoiceVoucher(
                                                            invoice!),
                                                tooltip: 'Voucher Download',
                                              ),
                                            if (canEdit && !isPos)
                                              IconButton(
                                                icon: Icon(Icons.edit,
                                                    size: 18,
                                                    color: theme.primaryColor),
                                                onPressed: () =>
                                                    _showInvoiceForm(
                                                        invoice: invoice!),
                                                tooltip: 'Edit',
                                              ),
                                            if (canDelete && !isPos)
                                              IconButton(
                                                icon: const Icon(Icons.delete,
                                                    size: 18,
                                                    color: Colors.red),
                                                onPressed: () =>
                                                    _deleteInvoice(invoice!),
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

// Form Dialog for Sales Invoice
class _SalesInvoiceFormDialog extends StatefulWidget {
  final SalesInvoice? invoice;
  final VoidCallback onSaved;

  const _SalesInvoiceFormDialog({
    this.invoice,
    required this.onSaved,
  });

  @override
  State<_SalesInvoiceFormDialog> createState() =>
      _SalesInvoiceFormDialogState();
}

class _SalesInvoiceFormDialogState extends State<_SalesInvoiceFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _customerNameController;
  late TextEditingController _customerEmailController;
  late TextEditingController _customerPhoneController;
  late TextEditingController _customerAddressController;
  late TextEditingController _paymentTermsController;
  late TextEditingController _notesController;
  late DateTime _invoiceDate;
  late DateTime _dueDate;
  String? _selectedStatus;
  String? _selectedWarehouseId;
  List<SaleItem> _items = [];
  List<Product> _products = [];
  List<Warehouse> _warehouses = [];
  double _taxRate = 0.0;
  double _discountPercent = 0.0;
  double _shippingAmount = 0.0;
  String _currencySymbol = '\$';

  static const String _defaultsRoute = '/sales/invoice';
  String? _debitAccountId;
  String? _creditAccountId;
  String? _debitAccountName;
  String? _creditAccountName;

  final List<String> _statuses = [
    'Draft',
    'Sent',
    'Paid',
    'Overdue',
    'Cancelled'
  ];

  @override
  void initState() {
    super.initState();
    _customerNameController =
        TextEditingController(text: widget.invoice?.customerName ?? '');
    _customerEmailController =
        TextEditingController(text: widget.invoice?.customerEmail ?? '');
    _customerPhoneController =
        TextEditingController(text: widget.invoice?.customerPhone ?? '');
    _customerAddressController =
        TextEditingController(text: widget.invoice?.customerAddress ?? '');
    _paymentTermsController =
        TextEditingController(text: widget.invoice?.paymentTerms ?? 'Net 30');
    _notesController = TextEditingController(text: widget.invoice?.notes ?? '');
    _invoiceDate = widget.invoice?.invoiceDate ?? DateTime.now();
    _dueDate =
        widget.invoice?.dueDate ?? DateTime.now().add(const Duration(days: 30));
    _selectedStatus = widget.invoice?.status ?? 'Draft';
    _selectedWarehouseId = widget.invoice?.warehouseId;
    _items = widget.invoice != null ? List.from(widget.invoice!.items) : [];
    _taxRate = widget.invoice != null
        ? (widget.invoice!.taxAmount / widget.invoice!.subtotal * 100)
        : 0.0;
    _discountPercent = widget.invoice != null
        ? (widget.invoice!.discountAmount / widget.invoice!.subtotal * 100)
        : 0.0;
    _shippingAmount = widget.invoice?.shippingAmount ?? 0.0;
    _loadCurrencySymbol();
    _loadDefaultAccounts();
    _loadData();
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
        _debitAccountName = debitId == null
            ? null
            : AccountManagementService.getAccountById(debitId)?.name;
        _creditAccountName = creditId == null
            ? null
            : AccountManagementService.getAccountById(creditId)?.name;
      });
    } catch (_) {
      // ignore
    }
  }

  Widget _defaultAccountsChips(BuildContext context) {
    final theme = Theme.of(context);
    final debitLabel = _debitAccountName ?? 'Select Debit';
    final creditLabel = _creditAccountName ?? 'Select Credit';

    Color chipBg(bool isSet) => isSet
        ? theme.colorScheme.primary.withValues(alpha: 0.08)
        : theme.colorScheme.error.withValues(alpha: 0.08);
    Color chipFg(bool isSet) =>
        isSet ? theme.colorScheme.primary : theme.colorScheme.error;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'Accounts:',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.75),
          ),
        ),
        Chip(
          label: Text('Debit: $debitLabel',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: chipFg(_debitAccountId != null),
              )),
          backgroundColor: chipBg(_debitAccountId != null),
          side: BorderSide(color: theme.dividerColor),
        ),
        Chip(
          label: Text('Credit: $creditLabel',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: chipFg(_creditAccountId != null),
              )),
          backgroundColor: chipBg(_creditAccountId != null),
          side: BorderSide(color: theme.dividerColor),
        ),
      ],
    );
  }

  Future<void> _loadCurrencySymbol() async {
    try {
      await SettingsService.initializeSystemConfiguration();
      if (mounted) {
        setState(() {
          _currencySymbol = SettingsService.getCurrencySymbol();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _currencySymbol = '\$';
        });
      }
    }
  }

  Future<void> _loadData() async {
    try {
      await InventoryManagementService.initialize();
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
      // ignore
    }
  }

  @override
  void dispose() {
    _customerNameController.dispose();
    _customerEmailController.dispose();
    _customerPhoneController.dispose();
    _customerAddressController.dispose();
    _paymentTermsController.dispose();
    _notesController.dispose();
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
    return _subtotal + _taxAmount - _discountAmount + _shippingAmount;
  }

  void _addItem() {
    showDialog(
      context: context,
      builder: (context) => _AddItemDialog(
        products: _products,
        onItemAdded: (item) {
          setState(() {
            _items.add(item);
          });
        },
        currencySymbol: _currencySymbol,
      ),
    );
  }

  void _removeItem(int index) {
    setState(() {
      _items.removeAt(index);
    });
  }

  Future<void> _selectDate(BuildContext context, bool isInvoiceDate) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isInvoiceDate ? _invoiceDate : _dueDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        if (isInvoiceDate) {
          _invoiceDate = picked;
        } else {
          _dueDate = picked;
        }
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_items.isEmpty) {
      ErrorDialog.show(
        context: context,
        title: 'Validation Error',
        message: 'Please add at least one item to the invoice.',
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

      final invoice = SalesInvoice(
        id: widget.invoice?.id ??
            DateTime.now().millisecondsSinceEpoch.toString(),
        invoiceNumber: widget.invoice?.invoiceNumber ?? '',
        customerName: _customerNameController.text.isEmpty
            ? null
            : _customerNameController.text,
        customerEmail: _customerEmailController.text.isEmpty
            ? null
            : _customerEmailController.text,
        customerPhone: _customerPhoneController.text.isEmpty
            ? null
            : _customerPhoneController.text,
        customerAddress: _customerAddressController.text.isEmpty
            ? null
            : _customerAddressController.text,
        items: _items,
        subtotal: _subtotal,
        taxAmount: _taxAmount,
        discountAmount: _discountAmount,
        shippingAmount: _shippingAmount,
        totalAmount: _totalAmount,
        invoiceDate: _invoiceDate,
        dueDate: _dueDate,
        status: _selectedStatus!,
        paymentTerms: _paymentTermsController.text.isEmpty
            ? null
            : _paymentTermsController.text,
        notes: _notesController.text.isEmpty ? null : _notesController.text,
        warehouseId: _selectedWarehouseId,
        createdBy: currentUser?.id ?? '',
        createdAt: widget.invoice?.createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
      );

      // STEP 1: Get receivables account - ALWAYS required first
      final receivablesAccount =
          AccountManagementService.getAccounts().firstWhere(
        (acc) => acc.id == 'acc_receivables',
        orElse: () => AccountManagementService.getAccounts().firstWhere(
          (acc) => acc.name.toLowerCase().contains('receivable'),
          orElse: () => AccountManagementService.getAccounts().first,
        ),
      );

      if (widget.invoice == null) {
        final saved = await SalesManagementService.createSalesInvoice(invoice,
            userId: currentUser?.id);
        // STEP 2: ALWAYS create debit entry against receivables FIRST: Dr Receivables, Cr Sales
        await AccountManagementService.upsertTransactionForReference(
          type: 'SalesInvoice',
          referenceType: 'SalesInvoice',
          referenceId: saved.id,
          referenceNo: saved.invoiceNumber,
          voucherDate: saved.invoiceDate,
          debitAccountId: receivablesAccount.id,
          creditAccountId: _creditAccountId!,
          amount: saved.totalAmount,
          narration: 'Sales Invoice ${saved.invoiceNumber}',
          approvalStatus: 'Pending',
          userId: currentUser?.id,
        );
      } else {
        final saved = await SalesManagementService.updateSalesInvoice(invoice,
            userId: currentUser?.id);
        // STEP 2: ALWAYS update debit entry against receivables FIRST: Dr Receivables, Cr Sales
        await AccountManagementService.upsertTransactionForReference(
          type: 'SalesInvoice',
          referenceType: 'SalesInvoice',
          referenceId: saved.id,
          referenceNo: saved.invoiceNumber,
          voucherDate: saved.invoiceDate,
          debitAccountId: receivablesAccount.id,
          creditAccountId: _creditAccountId!,
          amount: saved.totalAmount,
          narration: 'Sales Invoice ${saved.invoiceNumber}',
          approvalStatus: 'Pending',
          userId: currentUser?.id,
        );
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
          message: 'Failed to save sales invoice: $e',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      backgroundColor: theme.scaffoldBackgroundColor,
      child: Container(
        width: 1000,
        height: 800,
        padding: const EdgeInsets.all(12),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    widget.invoice == null
                        ? 'New Sales Invoice'
                        : 'Edit Sales Invoice',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: theme.textTheme.titleLarge?.color,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Customer Information
                      Text(
                        'Customer Information',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: theme.textTheme.titleLarge?.color,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _customerNameController,
                              decoration: InputDecoration(
                                labelText: 'Customer Name *',
                                labelStyle: TextStyle(
                                  fontSize: 12,
                                  color: theme.textTheme.bodyMedium?.color
                                      ?.withValues(alpha: 0.7),
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(2),
                                  borderSide:
                                      BorderSide(color: theme.dividerColor),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(2),
                                  borderSide:
                                      BorderSide(color: theme.dividerColor),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(2),
                                  borderSide: BorderSide(
                                      color: theme.primaryColor, width: 2),
                                ),
                              ),
                              style: TextStyle(
                                fontSize: 14,
                                color: theme.textTheme.bodyMedium?.color,
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Customer name is required';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              controller: _customerEmailController,
                              decoration: InputDecoration(
                                labelText: 'Email',
                                labelStyle: TextStyle(
                                  fontSize: 12,
                                  color: theme.textTheme.bodyMedium?.color
                                      ?.withValues(alpha: 0.7),
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(2),
                                  borderSide:
                                      BorderSide(color: theme.dividerColor),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(2),
                                  borderSide:
                                      BorderSide(color: theme.dividerColor),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(2),
                                  borderSide: BorderSide(
                                      color: theme.primaryColor, width: 2),
                                ),
                              ),
                              style: TextStyle(
                                fontSize: 14,
                                color: theme.textTheme.bodyMedium?.color,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              controller: _customerPhoneController,
                              decoration: InputDecoration(
                                labelText: 'Phone',
                                labelStyle: TextStyle(
                                  fontSize: 12,
                                  color: theme.textTheme.bodyMedium?.color
                                      ?.withValues(alpha: 0.7),
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(2),
                                  borderSide:
                                      BorderSide(color: theme.dividerColor),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(2),
                                  borderSide:
                                      BorderSide(color: theme.dividerColor),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(2),
                                  borderSide: BorderSide(
                                      color: theme.primaryColor, width: 2),
                                ),
                              ),
                              style: TextStyle(
                                fontSize: 14,
                                color: theme.textTheme.bodyMedium?.color,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _customerAddressController,
                        decoration: InputDecoration(
                          labelText: 'Address',
                          labelStyle: TextStyle(
                            fontSize: 12,
                            color: theme.textTheme.bodyMedium?.color
                                ?.withValues(alpha: 0.7),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(2),
                            borderSide: BorderSide(color: theme.dividerColor),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(2),
                            borderSide: BorderSide(color: theme.dividerColor),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(2),
                            borderSide:
                                BorderSide(color: theme.primaryColor, width: 2),
                          ),
                        ),
                        maxLines: 2,
                        style: TextStyle(
                          fontSize: 14,
                          color: theme.textTheme.bodyMedium?.color,
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Invoice Details
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () => _selectDate(context, true),
                              child: InputDecorator(
                                decoration: InputDecoration(
                                  labelText: 'Invoice Date *',
                                  labelStyle: TextStyle(
                                    fontSize: 12,
                                    color: theme.textTheme.bodyMedium?.color
                                        ?.withValues(alpha: 0.7),
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(2),
                                    borderSide:
                                        BorderSide(color: theme.dividerColor),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(2),
                                    borderSide:
                                        BorderSide(color: theme.dividerColor),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(2),
                                    borderSide: BorderSide(
                                        color: theme.primaryColor, width: 2),
                                  ),
                                  suffixIcon: const Icon(Icons.calendar_today,
                                      size: 20),
                                ),
                                child: Text(
                                  '${_invoiceDate.day}/${_invoiceDate.month}/${_invoiceDate.year}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: theme.textTheme.bodyMedium?.color,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: InkWell(
                              onTap: () => _selectDate(context, false),
                              child: InputDecorator(
                                decoration: InputDecoration(
                                  labelText: 'Due Date *',
                                  labelStyle: TextStyle(
                                    fontSize: 12,
                                    color: theme.textTheme.bodyMedium?.color
                                        ?.withValues(alpha: 0.7),
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(2),
                                    borderSide:
                                        BorderSide(color: theme.dividerColor),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(2),
                                    borderSide:
                                        BorderSide(color: theme.dividerColor),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(2),
                                    borderSide: BorderSide(
                                        color: theme.primaryColor, width: 2),
                                  ),
                                  suffixIcon: const Icon(Icons.calendar_today,
                                      size: 20),
                                ),
                                child: Text(
                                  '${_dueDate.day}/${_dueDate.month}/${_dueDate.year}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: theme.textTheme.bodyMedium?.color,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _selectedStatus,
                              decoration: InputDecoration(
                                labelText: 'Status *',
                                labelStyle: TextStyle(
                                  fontSize: 12,
                                  color: theme.textTheme.bodyMedium?.color
                                      ?.withValues(alpha: 0.7),
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(2),
                                  borderSide:
                                      BorderSide(color: theme.dividerColor),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(2),
                                  borderSide:
                                      BorderSide(color: theme.dividerColor),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(2),
                                  borderSide: BorderSide(
                                      color: theme.primaryColor, width: 2),
                                ),
                              ),
                              items: _statuses.map((status) {
                                return DropdownMenuItem<String>(
                                  value: status,
                                  child: Text(status,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color:
                                            theme.textTheme.bodyMedium?.color,
                                      )),
                                );
                              }).toList(),
                              onChanged: (value) {
                                setState(() {
                                  _selectedStatus = value;
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _paymentTermsController,
                              decoration: InputDecoration(
                                labelText: 'Payment Terms',
                                labelStyle: TextStyle(
                                  fontSize: 12,
                                  color: theme.textTheme.bodyMedium?.color
                                      ?.withValues(alpha: 0.7),
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(2),
                                  borderSide:
                                      BorderSide(color: theme.dividerColor),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(2),
                                  borderSide:
                                      BorderSide(color: theme.dividerColor),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(2),
                                  borderSide: BorderSide(
                                      color: theme.primaryColor, width: 2),
                                ),
                              ),
                              style: TextStyle(
                                fontSize: 14,
                                color: theme.textTheme.bodyMedium?.color,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          if (_warehouses.isNotEmpty)
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                initialValue: _selectedWarehouseId,
                                decoration: InputDecoration(
                                  labelText: 'Warehouse',
                                  labelStyle: TextStyle(
                                    fontSize: 12,
                                    color: theme.textTheme.bodyMedium?.color
                                        ?.withValues(alpha: 0.7),
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(2),
                                    borderSide:
                                        BorderSide(color: theme.dividerColor),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(2),
                                    borderSide:
                                        BorderSide(color: theme.dividerColor),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(2),
                                    borderSide: BorderSide(
                                        color: theme.primaryColor, width: 2),
                                  ),
                                ),
                                items: _warehouses.map((warehouse) {
                                  return DropdownMenuItem<String>(
                                    value: warehouse.id,
                                    child: Text(warehouse.name,
                                        style: TextStyle(
                                          fontSize: 13,
                                          color:
                                              theme.textTheme.bodyMedium?.color,
                                        )),
                                  );
                                }).toList(),
                                onChanged: (value) {
                                  setState(() {
                                    _selectedWarehouseId = value;
                                  });
                                },
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _defaultAccountsChips(context),
                      const SizedBox(height: 12),
                      // Items Section
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Invoice Items',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: theme.textTheme.titleLarge?.color,
                            ),
                          ),
                          ElevatedButton.icon(
                            onPressed: _addItem,
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Add Item'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: theme.primaryColor,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (_items.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            border: Border.all(color: theme.dividerColor),
                            borderRadius: BorderRadius.circular(2),
                          ),
                          child: Center(
                            child: Text(
                              'No items added. Click "Add Item" to add products.',
                              style: TextStyle(
                                  color: theme.textTheme.bodyMedium?.color),
                            ),
                          ),
                        )
                      else
                        Container(
                          decoration: BoxDecoration(
                            border: Border.all(color: theme.dividerColor),
                            borderRadius: BorderRadius.circular(2),
                          ),
                          child: DataTable(
                            border: Ace.tableBorder(context),
                            columnSpacing: 12,
                            columns: const [
                              DataColumn(
                                  label: Text('Product',
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600))),
                              DataColumn(
                                  label: Text('SKU',
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600))),
                              DataColumn(
                                  label: Text('Price',
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600))),
                              DataColumn(
                                  label: Text('Qty',
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600))),
                              DataColumn(
                                  label: Text('Discount',
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600))),
                              DataColumn(
                                  label: Text('Total',
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600))),
                              DataColumn(
                                  label:
                                      Text('', style: TextStyle(fontSize: 12))),
                            ],
                            rows: _items.asMap().entries.map((entry) {
                              final index = entry.key;
                              final item = entry.value;
                              return DataRow(
                                cells: [
                                  DataCell(Text(item.productName,
                                      style: const TextStyle(fontSize: 12))),
                                  DataCell(Text(item.productSku,
                                      style: const TextStyle(fontSize: 12))),
                                  DataCell(Text(
                                      '$_currencySymbol${item.unitPrice.toStringAsFixed(2)}',
                                      style: const TextStyle(fontSize: 12))),
                                  DataCell(Text('${item.quantity}',
                                      style: const TextStyle(fontSize: 12))),
                                  DataCell(Text(
                                      '$_currencySymbol${item.discount.toStringAsFixed(2)}',
                                      style: const TextStyle(fontSize: 12))),
                                  DataCell(Text(
                                      '$_currencySymbol${item.total.toStringAsFixed(2)}',
                                      style: const TextStyle(fontSize: 12))),
                                  DataCell(IconButton(
                                    icon: const Icon(Icons.delete,
                                        size: 18, color: Colors.red),
                                    onPressed: () => _removeItem(index),
                                  )),
                                ],
                              );
                            }).toList(),
                          ),
                        ),
                      const SizedBox(height: 12),
                      // Totals Section
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: theme.cardColor,
                          border: Border.all(color: theme.dividerColor),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Subtotal:',
                                    style: TextStyle(
                                        fontSize: 14,
                                        color:
                                            theme.textTheme.bodyMedium?.color)),
                                Text(
                                    '$_currencySymbol${_subtotal.toStringAsFixed(2)}',
                                    style: TextStyle(
                                        fontSize: 14,
                                        color:
                                            theme.textTheme.bodyMedium?.color)),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    initialValue: _taxRate.toString(),
                                    decoration: InputDecoration(
                                      labelText: 'Tax Rate (%)',
                                      labelStyle: TextStyle(
                                        fontSize: 12,
                                        color: theme.textTheme.bodyMedium?.color
                                            ?.withValues(alpha: 0.7),
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(2),
                                        borderSide: BorderSide(
                                            color: theme.dividerColor),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(2),
                                        borderSide: BorderSide(
                                            color: theme.dividerColor),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(2),
                                        borderSide: BorderSide(
                                            color: theme.primaryColor,
                                            width: 2),
                                      ),
                                    ),
                                    keyboardType: TextInputType.number,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: theme.textTheme.bodyMedium?.color,
                                    ),
                                    onChanged: (value) {
                                      setState(() {
                                        _taxRate =
                                            double.tryParse(value) ?? 0.0;
                                      });
                                    },
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Text(
                                      'Tax Amount: $_currencySymbol${_taxAmount.toStringAsFixed(2)}',
                                      style: TextStyle(
                                          fontSize: 14,
                                          color: theme
                                              .textTheme.bodyMedium?.color)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    initialValue: _discountPercent.toString(),
                                    decoration: InputDecoration(
                                      labelText: 'Discount (%)',
                                      labelStyle: TextStyle(
                                        fontSize: 12,
                                        color: theme.textTheme.bodyMedium?.color
                                            ?.withValues(alpha: 0.7),
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(2),
                                        borderSide: BorderSide(
                                            color: theme.dividerColor),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(2),
                                        borderSide: BorderSide(
                                            color: theme.dividerColor),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(2),
                                        borderSide: BorderSide(
                                            color: theme.primaryColor,
                                            width: 2),
                                      ),
                                    ),
                                    keyboardType: TextInputType.number,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: theme.textTheme.bodyMedium?.color,
                                    ),
                                    onChanged: (value) {
                                      setState(() {
                                        _discountPercent =
                                            double.tryParse(value) ?? 0.0;
                                      });
                                    },
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Text(
                                      'Discount: $_currencySymbol${_discountAmount.toStringAsFixed(2)}',
                                      style: TextStyle(
                                          fontSize: 14,
                                          color: theme
                                              .textTheme.bodyMedium?.color)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    initialValue: _shippingAmount.toString(),
                                    decoration: InputDecoration(
                                      labelText: 'Shipping Amount',
                                      labelStyle: TextStyle(
                                        fontSize: 12,
                                        color: theme.textTheme.bodyMedium?.color
                                            ?.withValues(alpha: 0.7),
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(2),
                                        borderSide: BorderSide(
                                            color: theme.dividerColor),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(2),
                                        borderSide: BorderSide(
                                            color: theme.dividerColor),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(2),
                                        borderSide: BorderSide(
                                            color: theme.primaryColor,
                                            width: 2),
                                      ),
                                    ),
                                    keyboardType: TextInputType.number,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: theme.textTheme.bodyMedium?.color,
                                    ),
                                    onChanged: (value) {
                                      setState(() {
                                        _shippingAmount =
                                            double.tryParse(value) ?? 0.0;
                                      });
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 32),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Total Amount:',
                                    style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w600,
                                        color:
                                            theme.textTheme.titleLarge?.color)),
                                Text(
                                    '$_currencySymbol${_totalAmount.toStringAsFixed(2)}',
                                    style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w600,
                                        color: theme.primaryColor)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      // Notes
                      TextFormField(
                        controller: _notesController,
                        decoration: InputDecoration(
                          labelText: 'Notes (Optional)',
                          labelStyle: TextStyle(
                            fontSize: 12,
                            color: theme.textTheme.bodyMedium?.color
                                ?.withValues(alpha: 0.7),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(2),
                            borderSide: BorderSide(color: theme.dividerColor),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(2),
                            borderSide: BorderSide(color: theme.dividerColor),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(2),
                            borderSide:
                                BorderSide(color: theme.primaryColor, width: 2),
                          ),
                        ),
                        maxLines: 3,
                        style: TextStyle(
                          fontSize: 14,
                          color: theme.textTheme.bodyMedium?.color,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Action Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text('Cancel',
                        style: TextStyle(
                            color: theme.textTheme.bodyMedium?.color)),
                  ),
                  const SizedBox(width: 16),
                  ElevatedButton(
                    onPressed: _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.primaryColor,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Save'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Reuse AddItemDialog from pos_billing_screen.dart
class _AddItemDialog extends StatefulWidget {
  final List<Product> products;
  final Function(SaleItem) onItemAdded;
  final String currencySymbol;

  const _AddItemDialog({
    required this.products,
    required this.onItemAdded,
    required this.currencySymbol,
  });

  @override
  State<_AddItemDialog> createState() => _AddItemDialogState();
}

class _AddItemDialogState extends State<_AddItemDialog> {
  Product? _selectedProduct;
  final _quantityController = TextEditingController(text: '1');
  final _discountController = TextEditingController(text: '0');

  @override
  void dispose() {
    _quantityController.dispose();
    _discountController.dispose();
    super.dispose();
  }

  void _addItem() {
    if (_selectedProduct == null) {
      ErrorDialog.show(
        context: context,
        title: 'Validation Error',
        message: 'Please select a product.',
      );
      return;
    }

    final quantity = int.tryParse(_quantityController.text) ?? 1;
    if (quantity <= 0) {
      ErrorDialog.show(
        context: context,
        title: 'Validation Error',
        message: 'Quantity must be greater than 0.',
      );
      return;
    }

    final discount = double.tryParse(_discountController.text) ?? 0.0;
    final unitPrice = _selectedProduct!.price;
    final itemTotal = (unitPrice * quantity) - discount;

    final item = SaleItem(
      productId: _selectedProduct!.id,
      productName: _selectedProduct!.name,
      productSku: _selectedProduct!.sku,
      unitPrice: unitPrice,
      quantity: quantity,
      discount: discount,
      total: itemTotal,
    );

    widget.onItemAdded(item);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      backgroundColor: theme.scaffoldBackgroundColor,
      child: Container(
        width: 500,
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Add Item',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: theme.textTheme.titleLarge?.color,
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<Product>(
              initialValue: _selectedProduct,
              decoration: InputDecoration(
                labelText: 'Product *',
                labelStyle: TextStyle(
                  fontSize: 12,
                  color:
                      theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(2),
                  borderSide: BorderSide(color: theme.dividerColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(2),
                  borderSide: BorderSide(color: theme.dividerColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(2),
                  borderSide: BorderSide(color: theme.primaryColor, width: 2),
                ),
              ),
              items: widget.products.map((product) {
                return DropdownMenuItem<Product>(
                  value: product,
                  child: Text('${product.name} (SKU: ${product.sku})',
                      style: TextStyle(
                        fontSize: 13,
                        color: theme.textTheme.bodyMedium?.color,
                      )),
                );
              }).toList(),
              onChanged: (value) {
                setState(() {
                  _selectedProduct = value;
                });
              },
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _quantityController,
                    decoration: InputDecoration(
                      labelText: 'Quantity *',
                      labelStyle: TextStyle(
                        fontSize: 12,
                        color: theme.textTheme.bodyMedium?.color
                            ?.withValues(alpha: 0.7),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(2),
                        borderSide: BorderSide(color: theme.dividerColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(2),
                        borderSide: BorderSide(color: theme.dividerColor),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(2),
                        borderSide:
                            BorderSide(color: theme.primaryColor, width: 2),
                      ),
                    ),
                    keyboardType: TextInputType.number,
                    style: TextStyle(
                      fontSize: 14,
                      color: theme.textTheme.bodyMedium?.color,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextFormField(
                    controller: _discountController,
                    decoration: InputDecoration(
                      labelText: 'Discount (${widget.currencySymbol})',
                      labelStyle: TextStyle(
                        fontSize: 12,
                        color: theme.textTheme.bodyMedium?.color
                            ?.withValues(alpha: 0.7),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(2),
                        borderSide: BorderSide(color: theme.dividerColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(2),
                        borderSide: BorderSide(color: theme.dividerColor),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(2),
                        borderSide:
                            BorderSide(color: theme.primaryColor, width: 2),
                      ),
                    ),
                    keyboardType: TextInputType.number,
                    style: TextStyle(
                      fontSize: 14,
                      color: theme.textTheme.bodyMedium?.color,
                    ),
                  ),
                ),
              ],
            ),
            if (_selectedProduct != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(2),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Unit Price:',
                        style: TextStyle(
                            fontSize: 14,
                            color: theme.textTheme.bodyMedium?.color)),
                    Text(
                        '${widget.currencySymbol}${_selectedProduct!.price.toStringAsFixed(2)}',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: theme.textTheme.bodyMedium?.color)),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text('Cancel',
                      style:
                          TextStyle(color: theme.textTheme.bodyMedium?.color)),
                ),
                const SizedBox(width: 16),
                ElevatedButton(
                  onPressed: _addItem,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.primaryColor,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Add'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
