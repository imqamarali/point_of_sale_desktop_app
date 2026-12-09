import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:printing/printing.dart';
import '../../services/sales_management_service.dart';
import '../../services/inventory_management_service.dart';
import '../../services/settings_service.dart';
import '../../services/sales_return_pdf_service.dart';
import '../../services/account_management_service.dart';
import '../../services/transaction_voucher_pdf_service.dart';
import '../../services/user_management_service.dart';
import '../../models/sales_return.dart';
import '../../models/product.dart';
import '../../models/warehouse.dart';
import '../../models/pos_billing.dart';
import '../../models/sales_invoice.dart';
import '../../widgets/custom_dialog.dart';
import '../../widgets/pdf_loading_dialog.dart';
import '../../widgets/pdf_style_modal_helper.dart';
import '../../providers/session_provider.dart';
import 'package:point_of_sale/theme/ace.dart';

class SalesReturnScreen extends StatefulWidget {
  const SalesReturnScreen({super.key});

  @override
  State<SalesReturnScreen> createState() => _SalesReturnScreenState();
}

class _SalesReturnScreenState extends State<SalesReturnScreen> {
  List<SalesReturn> _returns = [];
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isLoading = true;
  bool _isSearching = false;
  String _currencyCode = 'USD';
  DateTime _startDate = DateTime.now().subtract(const Duration(days: 30));
  DateTime _endDate = DateTime.now();
  static const List<String> _returnStatuses = [
    'Pending',
    'Approved',
    'Rejected',
    'Completed',
  ];

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      _searchQuery = _searchController.text;
    });
    _loadCurrencyCode();
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCurrencyCode() async {
    try {
      await SettingsService.initializeSystemConfiguration();
      if (!mounted) return;
      setState(() {
        _currencyCode =
            SettingsService.getDefaultCurrency()?.currencyCode ?? 'USD';
      });
    } catch (_) {
      _currencyCode = 'USD';
    }
  }

  Future<void> _printSalesReturn(SalesReturn salesReturn) async {
    final closeLoading = PdfLoadingDialog.show(
      context,
      message: 'Preparing Sales Return PDF…',
    );
    try {
      await SettingsService.initializeSystemConfiguration();
      final currencyCode =
          SettingsService.getDefaultCurrency()?.currencyCode ?? _currencyCode;
      final pdfBytes = await SalesReturnPdfService.buildSalesReturnPdfBytes(
        salesReturn,
        currencyCode: currencyCode,
      );
      closeLoading();
      await Printing.layoutPdf(
        name: 'Sales_Return_${salesReturn.returnNumber}.pdf',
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

  Future<void> _downloadSalesReturnPdf(SalesReturn salesReturn) async {
    final closeLoading = PdfLoadingDialog.show(
      context,
      message: 'Preparing Sales Return PDF…',
    );
    try {
      await SettingsService.initializeSystemConfiguration();
      final currencyCode =
          SettingsService.getDefaultCurrency()?.currencyCode ?? _currencyCode;
      final pdfBytes = await SalesReturnPdfService.buildSalesReturnPdfBytes(
        salesReturn,
        currencyCode: currencyCode,
      );
      closeLoading();
      await Printing.sharePdf(
        bytes: pdfBytes,
        filename: 'Sales_Return_${salesReturn.returnNumber}.pdf',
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

  Future<void> _printSalesReturnVoucher(SalesReturn salesReturn) async {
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
        referenceType: 'SalesReturn',
        referenceId: salesReturn.id,
      );
      if (txn == null) throw Exception('No voucher found for this return.');

      final debit = AccountManagementService.getAccountById(txn.debitAccountId);
      final credit =
          AccountManagementService.getAccountById(txn.creditAccountId);
      if (debit == null || credit == null) {
        throw Exception('Debit/Credit account not found for this voucher.');
      }
      final entries =
          AccountManagementService.getPaymentsByTransactionId(txn.id);

      final currencyCode =
          SettingsService.getDefaultCurrency()?.currencyCode ?? _currencyCode;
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

  Future<void> _downloadSalesReturnVoucher(SalesReturn salesReturn) async {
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
        referenceType: 'SalesReturn',
        referenceId: salesReturn.id,
      );
      if (txn == null) throw Exception('No voucher found for this return.');

      final debit = AccountManagementService.getAccountById(txn.debitAccountId);
      final credit =
          AccountManagementService.getAccountById(txn.creditAccountId);
      if (debit == null || credit == null) {
        throw Exception('Debit/Credit account not found for this voucher.');
      }
      final entries =
          AccountManagementService.getPaymentsByTransactionId(txn.id);

      final currencyCode =
          SettingsService.getDefaultCurrency()?.currencyCode ?? _currencyCode;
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

  Color _returnStatusBg(String status) {
    switch (status) {
      case 'Completed':
        return Colors.green.shade50;
      case 'Approved':
        return Colors.blue.shade50;
      case 'Rejected':
        return Colors.red.shade50;
      case 'Pending':
      default:
        return Colors.orange.shade50;
    }
  }

  Color _returnStatusFg(String status) {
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

  Future<void> _confirmAndUpdateReturnStatus(
    SalesReturn salesReturn,
    String newStatus,
  ) async {
    if (newStatus == salesReturn.status) return;

    final ok = await ConfirmationDialog.show(
      context: context,
      title: 'Change Status',
      message: 'Change return "${salesReturn.returnNumber}" status from '
          '"${salesReturn.status}" to "$newStatus"?',
      confirmText: 'Change',
      cancelText: 'Cancel',
      icon: Icons.swap_horiz,
    );
    if (ok != true) return;
    if (!mounted) return;

    try {
      final sessionProvider =
          Provider.of<SessionProvider>(context, listen: false);
      final currentUser = sessionProvider.currentUser;
      await SalesManagementService.updateSalesReturn(
        salesReturn.copyWith(status: newStatus),
        userId: currentUser?.id,
      );
      // Immediately refresh data from server/files
      await SalesManagementService.refreshFromFiles();
      await AccountManagementService.refreshFromFiles();
      await _loadData();
      if (mounted) {
        SuccessDialog.show(
          context: context,
          title: 'Success',
          message: 'Status updated to "$newStatus".',
        );
      }
    } catch (e) {
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Error',
          message: 'Failed to update status: $e',
        );
      }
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

      // Check each sales return - if any related transaction is approved, approve the return
      final allReturns =
          await SalesManagementService.getSalesReturnsRefreshed();
      final transactions = AccountManagementService.getTransactions();
      final sessionProvider =
          Provider.of<SessionProvider>(context, listen: false);
      final currentUser = sessionProvider.currentUser;

      for (final salesReturn in allReturns) {
        final relatedTransactions = transactions
            .where((t) =>
                t.referenceType == 'SalesReturn' &&
                t.referenceId == salesReturn.id)
            .toList();

        if (relatedTransactions.isNotEmpty &&
            relatedTransactions.any((t) => t.approvalStatus == 'Approved') &&
            salesReturn.status != 'Approved') {
          // Update sales return status to Approved if any transaction is approved
          await SalesManagementService.updateSalesReturn(
            salesReturn.copyWith(status: 'Approved'),
            userId: currentUser?.id,
          );
        }
      }

      if (mounted) {
        // Load filtered data on-demand
        final filtered = await SalesManagementService.loadSalesReturnsFiltered(
          searchQuery: _searchQuery.isEmpty ? null : _searchQuery,
          startDate: _startDate,
          endDate: _endDate,
        );
        setState(() {
          _returns = filtered;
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
      final filtered = await SalesManagementService.loadSalesReturnsFiltered(
        searchQuery: _searchQuery.isEmpty ? null : _searchQuery,
        startDate: _startDate,
        endDate: _endDate,
      );
      if (mounted) {
        setState(() {
          _returns = filtered;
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

  List<SalesReturn> get _filteredReturns {
    return _returns;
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

  Future<void> _showReturnForm({SalesReturn? salesReturn}) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _SalesReturnFormDialog(
        salesReturn: salesReturn,
        onSaved: () {
          Navigator.of(dialogContext).pop();
          _loadData();
        },
      ),
    );
  }

  Future<void> _deleteReturn(SalesReturn salesReturn) async {
    final confirm = await ConfirmationDialog.show(
      context: context,
      title: 'Delete Sales Return',
      message:
          'Are you sure you want to delete return "${salesReturn.returnNumber}"? This will also delete all related accounting vouchers.',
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

        // Initialize account service to access transactions
        await AccountManagementService.initialize();

        // Find and delete all related transactions (both SalesReturn and Payment vouchers)
        final allTransactions = AccountManagementService.getTransactions();
        final relatedTransactions = allTransactions.where((t) {
          return t.referenceType == 'SalesReturn' &&
              t.referenceId == salesReturn.id;
        }).toList();

        // Delete each related transaction
        for (final transaction in relatedTransactions) {
          try {
            await AccountManagementService.deleteTransaction(
              transaction.id,
              userId: currentUser?.id,
            );
          } catch (e) {
            // Log error but continue deleting other transactions
            print('Error deleting transaction ${transaction.id}: $e');
          }
        }

        // Delete the sales return
        await SalesManagementService.deleteSalesReturn(salesReturn.id,
            userId: currentUser?.id);
        // Immediately refresh data from server/files
        await SalesManagementService.refreshFromFiles();
        await AccountManagementService.refreshFromFiles();
        _loadData();
        if (mounted) {
          SuccessDialog.show(
            context: context,
            title: 'Success',
            message: 'Sales return and related vouchers deleted successfully.',
          );
        }
      } catch (e) {
        if (mounted) {
          ErrorDialog.show(
            context: context,
            title: 'Error',
            message: 'Failed to delete sales return: $e',
          );
        }
      }
    }
  }

  Future<void> _showReturnDetailsDialog(SalesReturn r) async {
    // Get currency code
    await SettingsService.initializeSystemConfiguration();
    final currencyCode =
        SettingsService.getDefaultCurrency()?.currencyCode ?? 'USD';

    // Get voucher number
    final voucher = AccountManagementService.getTransactionByReference(
      referenceType: 'SalesReturn',
      referenceId: r.id,
    );
    final voucherNumber = voucher?.voucherNo ?? 'N/A';

    // Build PDF-style header
    final header = await PdfStyleModalHelper.buildPdfHeader(
      documentTitle: 'SALES RETURN',
      documentDate: 'Date: ${PdfStyleModalHelper.fmtDate(r.createdAt)}',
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
            // First row: Customer Name, Status, Reason
            Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                PdfStyleModalHelper.buildInfoItemInline(
                  'Customer Name',
                  r.customerName ?? 'Walk-in Customer',
                ),
                const SizedBox(width: 16),
                PdfStyleModalHelper.buildInfoItemInline('Status', r.status),
                if (r.reason.isNotEmpty) ...[
                  const SizedBox(width: 16),
                  PdfStyleModalHelper.buildInfoItemInline('Reason', r.reason),
                ],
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
                  'Date: ${PdfStyleModalHelper.fmtDate(r.createdAt)}',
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
                ...r.items.asMap().entries.map((entry) {
                  final index = entry.key;
                  final item = entry.value;
                  // Calculate item subtotal, tax, discount, and total
                  final itemSubtotal = item.unitPrice * item.quantity;
                  final taxRate =
                      r.subtotal > 0 ? (r.taxAmount / r.subtotal) : 0.0;
                  final itemTax = itemSubtotal * taxRate;
                  const itemDiscount =
                      0.0; // Return items don't have discount in model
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
                      'Sub total : ${fmtMoney(r.subtotal)}',
                      style: const TextStyle(fontSize: 9),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Tax : ${fmtMoney(r.taxAmount)}',
                      style: const TextStyle(fontSize: 9),
                    ),
                    if (r.discountAmount > 0) ...[
                      const SizedBox(width: 12),
                      Text(
                        'Discount : ${fmtMoney(r.discountAmount)}',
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
                        fmtMoney(r.totalAmount),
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
            if (r.notes != null && r.notes!.trim().isNotEmpty) ...[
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
                r.notes!,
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
      '/sales/return',
      'pdf',
    );
    final canDownload = UserManagementService.hasRoutePermissionType(
      currentUser,
      '/sales/return',
      'download',
    );
    final canEdit = UserManagementService.hasRoutePermissionType(
      currentUser,
      '/sales/return',
      'edit',
    );
    final canDelete = UserManagementService.hasRoutePermissionType(
      currentUser,
      '/sales/return',
      'delete',
    );
    final canAdd = UserManagementService.hasRoutePermissionType(
      currentUser,
      '/sales/return',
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
                      'Sales Return',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w400,
                        color: Ace.title,
                      ),
                    ),
                    const Spacer(),
                    if (canAdd)
                      ElevatedButton.icon(
                        onPressed: () => _showReturnForm(),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('New Return'),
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
                                'Search by return number, customer, reason, or status...',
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
                : _filteredReturns.isEmpty
                    ? Center(
                        child: Text(
                          'No sales returns found',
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
                                        label: Text('Return #',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Original Sale',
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
                                  rows: _filteredReturns.map((returnItem) {
                                    final voucher = AccountManagementService
                                        .getTransactionByReference(
                                      referenceType: 'SalesReturn',
                                      referenceId: returnItem.id,
                                    );
                                    Future<void> showDetails() =>
                                        _showReturnDetailsDialog(returnItem);
                                    return DataRow(
                                      cells: [
                                        DataCell(
                                          ConstrainedBox(
                                            constraints: const BoxConstraints(
                                                maxWidth: 120),
                                            child: Text(returnItem.returnNumber,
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
                                                returnItem.originalSaleNumber ??
                                                    returnItem.originalSaleId,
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
                                                returnItem.customerName ?? '-',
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
                                                '${returnItem.items.length}',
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
                                                '$_currencyCode ${returnItem.subtotal.toStringAsFixed(2)}',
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
                                                '$_currencyCode ${returnItem.taxAmount.toStringAsFixed(2)}',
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
                                                '$_currencyCode ${returnItem.totalAmount.toStringAsFixed(2)}',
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
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 0),
                                            decoration: BoxDecoration(
                                              color: _returnStatusBg(
                                                  returnItem.status),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: DropdownButtonHideUnderline(
                                              child: DropdownButton<String>(
                                                value: returnItem.status,
                                                isDense: true,
                                                icon: Icon(
                                                  Icons.arrow_drop_down,
                                                  size: 18,
                                                  color: _returnStatusFg(
                                                      returnItem.status),
                                                ),
                                                items: _returnStatuses
                                                    .map((status) {
                                                  return DropdownMenuItem(
                                                    value: status,
                                                    child: Text(
                                                      status,
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: _returnStatusFg(
                                                            status),
                                                      ),
                                                    ),
                                                  );
                                                }).toList(),
                                                selectedItemBuilder: (ctx) {
                                                  return _returnStatuses
                                                      .map((status) {
                                                    return Align(
                                                      alignment:
                                                          Alignment.centerLeft,
                                                      child: Text(
                                                        status,
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color:
                                                              _returnStatusFg(
                                                                  status),
                                                        ),
                                                      ),
                                                    );
                                                  }).toList();
                                                },
                                                onChanged: canEdit
                                                    ? (v) {
                                                        if (v == null) return;
                                                        _confirmAndUpdateReturnStatus(
                                                          returnItem,
                                                          v,
                                                        );
                                                      }
                                                    : null,
                                              ),
                                            ),
                                          ),
                                        ),
                                        DataCell(
                                          ConstrainedBox(
                                            constraints: const BoxConstraints(
                                                maxWidth: 100),
                                            child: Text(
                                                '${returnItem.createdAt.day}/${returnItem.createdAt.month}/${returnItem.createdAt.year}',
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
                                        DataCell(Wrap(
                                          spacing: 1,
                                          runSpacing: 0,
                                          children: [
                                            if (canPdf)
                                              IconButton(
                                                icon: Icon(Icons.print,
                                                    size: 18,
                                                    color: theme.primaryColor),
                                                onPressed: () =>
                                                    _printSalesReturn(
                                                        returnItem),
                                                tooltip: 'Print',
                                              ),
                                            if (canDownload)
                                              IconButton(
                                                icon: Icon(Icons.download,
                                                    size: 18,
                                                    color: theme.primaryColor),
                                                onPressed: () =>
                                                    _downloadSalesReturnPdf(
                                                        returnItem),
                                                tooltip: 'Download',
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
                                                    _printSalesReturnVoucher(
                                                        returnItem),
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
                                                    _downloadSalesReturnVoucher(
                                                        returnItem),
                                                tooltip: 'Voucher Download',
                                              ),
                                            if (canEdit)
                                              IconButton(
                                                icon: Icon(Icons.edit,
                                                    size: 18,
                                                    color: theme.primaryColor),
                                                onPressed: () =>
                                                    _showReturnForm(
                                                        salesReturn:
                                                            returnItem),
                                                tooltip: 'Edit',
                                              ),
                                            if (canDelete)
                                              IconButton(
                                                icon: const Icon(Icons.delete,
                                                    size: 18,
                                                    color: Colors.red),
                                                onPressed: () =>
                                                    _deleteReturn(returnItem),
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

// Form Dialog for Sales Return
class _SalesReturnFormDialog extends StatefulWidget {
  final SalesReturn? salesReturn;
  final VoidCallback onSaved;

  const _SalesReturnFormDialog({
    this.salesReturn,
    required this.onSaved,
  });

  @override
  State<_SalesReturnFormDialog> createState() => _SalesReturnFormDialogState();
}

// Helper class to track available items from original sale
class _AvailableItem {
  final SaleItem saleItem;
  int returnQuantity;
  bool isSelected;

  _AvailableItem({
    required this.saleItem,
    this.returnQuantity = 0,
    this.isSelected = false,
  });
}

class _SalesReturnFormDialogState extends State<_SalesReturnFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _reasonController;
  late TextEditingController _notesController;
  String? _selectedOriginalSaleId;
  String? _selectedStatus;
  String? _selectedWarehouseId;
  String? _customerName;
  List<ReturnItem> _items = [];
  List<PosBilling> _posBillings = [];
  List<SalesInvoice> _salesInvoices = [];
  List<Warehouse> _warehouses = [];
  List<_AvailableItem> _availableItems = [];
  double _taxRate = 0.0;
  double _deductionAmount = 0.0;
  String _currencyCode = 'USD';
  late TextEditingController _deductionAmountController;

  // Accounts from original sale transaction (will be reversed)
  String? _originalDebitAccountId;
  String? _originalCreditAccountId;

  // Store original sale for discount calculation
  PosBilling? _originalPosBilling;
  SalesInvoice? _originalSalesInvoice;

  @override
  void initState() {
    super.initState();
    _loadCurrencyCode();
    _reasonController =
        TextEditingController(text: widget.salesReturn?.reason ?? '');
    _notesController =
        TextEditingController(text: widget.salesReturn?.notes ?? '');
    _deductionAmountController = TextEditingController(text: '0.0');
    _selectedOriginalSaleId = widget.salesReturn?.originalSaleId;
    _selectedStatus = widget.salesReturn?.status ?? 'Pending';
    _selectedWarehouseId = widget.salesReturn?.warehouseId;
    _customerName = widget.salesReturn?.customerName;
    _items =
        widget.salesReturn != null ? List.from(widget.salesReturn!.items) : [];
    _taxRate = widget.salesReturn != null
        ? (widget.salesReturn!.taxAmount / widget.salesReturn!.subtotal * 100)
        : 0.0;
    _deductionAmount = 0.0; // Will be loaded from saved return if editing
    _loadData();
    // Load items if editing existing return
    if (_selectedOriginalSaleId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadOriginalSaleItems();
      });
    }
  }

  Future<void> _loadOriginalSaleItems() async {
    if (_selectedOriginalSaleId == null) {
      setState(() {
        _availableItems = [];
        _items = [];
        _originalDebitAccountId = null;
        _originalCreditAccountId = null;
      });
      return;
    }

    try {
      await AccountManagementService.initialize();

      // Find the sale and load its items
      PosBilling posBilling;
      SalesInvoice? salesInvoice;
      String? saleType;
      String? referenceType;

      posBilling = _posBillings.firstWhere(
        (b) => b.id == _selectedOriginalSaleId,
        orElse: () => PosBilling(
          id: '',
          saleNumber: '',
          items: [],
          subtotal: 0,
          totalAmount: 0,
          paymentMethod: '',
          createdBy: '',
          createdAt: DateTime.now(),
        ),
      );

      if (posBilling.id.isEmpty) {
        salesInvoice = _salesInvoices.firstWhere(
          (i) => i.id == _selectedOriginalSaleId,
          orElse: () => SalesInvoice(
            id: '',
            invoiceNumber: '',
            items: [],
            subtotal: 0,
            totalAmount: 0,
            invoiceDate: DateTime.now(),
            dueDate: DateTime.now(),
            createdBy: '',
            createdAt: DateTime.now(),
          ),
        );
        if (salesInvoice.id.isNotEmpty) {
          saleType = 'invoice';
          referenceType = 'SalesInvoice';
        }
      } else {
        saleType = 'pos';
        referenceType = 'PosBilling';
      }

      if (saleType == null) {
        if (mounted) {
          ErrorDialog.show(
            context: context,
            title: 'Error',
            message: 'Selected sale not found.',
          );
        }
        return;
      }

      // Load items from the selected sale
      final saleItems =
          saleType == 'pos' ? posBilling.items : (salesInvoice?.items ?? []);
      final availableItems = saleItems
          .map((item) => _AvailableItem(
                saleItem: item,
                returnQuantity: item.quantity, // Default to full quantity
                isSelected: false,
              ))
          .toList();

      // Get original transaction to find accounts
      final originalTransaction =
          AccountManagementService.getTransactionByReference(
        referenceType: referenceType!,
        referenceId: _selectedOriginalSaleId!,
      );

      String? originalDebitId;
      String? originalCreditId;

      if (originalTransaction != null) {
        originalDebitId = originalTransaction.debitAccountId;
        originalCreditId = originalTransaction.creditAccountId;
      }

      // Extract customer name from the selected sale
      String? customerName;
      if (saleType == 'pos' && posBilling.id.isNotEmpty) {
        customerName = posBilling.customerName;
      } else if (saleType == 'invoice' &&
          salesInvoice != null &&
          salesInvoice.id.isNotEmpty) {
        customerName = salesInvoice.customerName;
      }

      if (!mounted) return;
      setState(() {
        _availableItems = availableItems;
        _items =
            []; // Clear existing items, user will select from available items
        _originalDebitAccountId = originalDebitId;
        _originalCreditAccountId = originalCreditId;
        _customerName = customerName;
        // Store original sale for discount calculation
        if (saleType == 'pos' && posBilling.id.isNotEmpty) {
          _originalPosBilling = posBilling;
          _originalSalesInvoice = null;
        } else if (saleType == 'invoice' &&
            salesInvoice != null &&
            salesInvoice.id.isNotEmpty) {
          _originalSalesInvoice = salesInvoice;
          _originalPosBilling = null;
        }
      });
    } catch (e) {
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Error',
          message: 'Failed to load sale items: $e',
        );
      }
    }
  }

  Future<void> _loadCurrencyCode() async {
    try {
      await SettingsService.initializeSystemConfiguration();
      if (!mounted) return;
      setState(() {
        _currencyCode =
            SettingsService.getDefaultCurrency()?.currencyCode ?? 'USD';
      });
    } catch (_) {
      _currencyCode = 'USD';
    }
  }

  Future<void> _loadData() async {
    try {
      // Always refresh from server/files to get latest data
      await SalesManagementService.refreshFromFiles();
      await InventoryManagementService.initialize();
      if (mounted) {
        final refreshedBillings =
            await SalesManagementService.getPosBillingsRefreshed();
        final refreshedInvoices =
            await SalesManagementService.getSalesInvoicesRefreshed();
        setState(() {
          _posBillings = refreshedBillings;
          _salesInvoices = refreshedInvoices;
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
    _reasonController.dispose();
    _notesController.dispose();
    _deductionAmountController.dispose();
    super.dispose();
  }

  // Calculate subtotal before discount (using original unit prices)
  double get _subtotalBeforeDiscount {
    double total = 0.0;
    for (final item in _items) {
      // Find the original sale item to get unit price before discount
      for (final availableItem in _availableItems) {
        if (availableItem.saleItem.productId == item.productId &&
            availableItem.isSelected) {
          total += availableItem.saleItem.unitPrice * item.quantity;
          break;
        }
      }
    }
    return total;
  }

  double get _discountAmount {
    // Calculate proportional discount from original sale
    if (_selectedOriginalSaleId == null) return 0.0;

    double originalDiscount = 0.0;
    double originalSubtotal = 0.0;

    if (_originalPosBilling != null && _originalPosBilling!.id.isNotEmpty) {
      originalDiscount = _originalPosBilling!.discountAmount;
      originalSubtotal = _originalPosBilling!.subtotal;
    } else if (_originalSalesInvoice != null &&
        _originalSalesInvoice!.id.isNotEmpty) {
      originalDiscount = _originalSalesInvoice!.discountAmount;
      originalSubtotal = _originalSalesInvoice!.subtotal;
    }

    if (originalSubtotal == 0.0) return 0.0;

    // Calculate proportional discount based on returned subtotal before discount
    final subtotalBeforeDiscount = _subtotalBeforeDiscount;
    if (subtotalBeforeDiscount == 0.0) return 0.0;
    return (subtotalBeforeDiscount / originalSubtotal) * originalDiscount;
  }

  // Subtotal (after discount) - calculated from items which already have discounted prices
  double get _subtotal {
    return _items.fold(0.0, (sum, item) => sum + item.total);
  }

  double get _taxAmount {
    // Calculate tax on subtotal after discount
    return _subtotal * (_taxRate / 100);
  }

  double get _totalAmount {
    return _subtotal + _taxAmount;
  }

  double get _netRefund {
    return _totalAmount - _deductionAmount;
  }

  String? _getOriginalSaleNumber() {
    if (_selectedOriginalSaleId == null) return null;
    final posBilling =
        _posBillings.firstWhere((b) => b.id == _selectedOriginalSaleId,
            orElse: () => PosBilling(
                  id: '',
                  saleNumber: '',
                  items: [],
                  subtotal: 0,
                  totalAmount: 0,
                  paymentMethod: '',
                  createdBy: '',
                  createdAt: DateTime.now(),
                ));
    if (posBilling.id.isNotEmpty) return posBilling.saleNumber;

    final invoice =
        _salesInvoices.firstWhere((i) => i.id == _selectedOriginalSaleId,
            orElse: () => SalesInvoice(
                  id: '',
                  invoiceNumber: '',
                  items: [],
                  subtotal: 0,
                  totalAmount: 0,
                  invoiceDate: DateTime.now(),
                  dueDate: DateTime.now(),
                  createdBy: '',
                  createdAt: DateTime.now(),
                ));
    if (invoice.id.isNotEmpty) return invoice.invoiceNumber;

    return null;
  }

  void _toggleItemSelection(int index) {
    setState(() {
      final availableItem = _availableItems[index];
      availableItem.isSelected = !availableItem.isSelected;
      if (!availableItem.isSelected) {
        availableItem.returnQuantity = 0;
      } else {
        availableItem.returnQuantity = availableItem.saleItem.quantity;
      }
      _updateReturnItems();
    });
  }

  void _updateReturnQuantity(int index, int quantity) {
    setState(() {
      final availableItem = _availableItems[index];
      availableItem.returnQuantity = quantity;
      if (quantity > 0 && !availableItem.isSelected) {
        availableItem.isSelected = true;
      } else if (quantity == 0) {
        availableItem.isSelected = false;
      }
      _updateReturnItems();
    });
  }

  void _updateReturnItems() {
    _items = _availableItems
        .where((ai) => ai.isSelected && ai.returnQuantity > 0)
        .map((ai) {
      final saleItem = ai.saleItem;
      final effectivePrice =
          saleItem.total / saleItem.quantity; // Price per unit after discount
      final returnTotal = effectivePrice * ai.returnQuantity;
      return ReturnItem(
        productId: saleItem.productId,
        productName: saleItem.productName,
        productSku: saleItem.productSku,
        unitPrice: effectivePrice,
        quantity: ai.returnQuantity,
        total: returnTotal,
      );
    }).toList();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_items.isEmpty) {
      ErrorDialog.show(
        context: context,
        title: 'Validation Error',
        message: 'Please add at least one item to the return.',
      );
      return;
    }
    if (_selectedOriginalSaleId == null) {
      ErrorDialog.show(
        context: context,
        title: 'Validation Error',
        message: 'Please select the original sale.',
      );
      return;
    }
    if (_originalDebitAccountId == null || _originalCreditAccountId == null) {
      ErrorDialog.show(
        context: context,
        title: 'Validation Error',
        message:
            'Unable to find accounts from the original sale transaction. Please ensure the original sale has been processed.',
      );
      return;
    }

    try {
      final sessionProvider =
          Provider.of<SessionProvider>(context, listen: false);
      final currentUser = sessionProvider.currentUser;

      final salesReturn = SalesReturn(
        id: widget.salesReturn?.id ??
            DateTime.now().millisecondsSinceEpoch.toString(),
        returnNumber: widget.salesReturn?.returnNumber ?? '',
        originalSaleId: _selectedOriginalSaleId!,
        originalSaleNumber: _getOriginalSaleNumber(),
        customerName: _customerName,
        items: _items,
        subtotal: _subtotal,
        discountAmount: _discountAmount,
        taxAmount: _taxAmount,
        totalAmount: _totalAmount,
        reason: _reasonController.text,
        status: _selectedStatus!,
        notes: _notesController.text.isEmpty ? null : _notesController.text,
        warehouseId: _selectedWarehouseId,
        createdBy: currentUser?.id ?? '',
        createdAt: widget.salesReturn?.createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
      );

      // Profit account ID for deductions
      const profitAccountId = 'acc_profit';

      SalesReturn saved;

      if (widget.salesReturn == null) {
        saved = await SalesManagementService.createSalesReturn(
          salesReturn,
          userId: currentUser?.id,
        );

        // Calculate net refund amount (return amount - deduction)
        final netRefundAmount = saved.totalAmount - _deductionAmount;

        if (_deductionAmount > 0 && netRefundAmount > 0) {
          // Split credit side: Net refund to Receivables, Deduction to Profit
          // Transaction 1: Dr Cash (net refund), Cr Receivables (net refund)
          await AccountManagementService.upsertTransactionForReference(
            type: 'SalesReturn',
            referenceType: 'SalesReturn',
            referenceId: saved.id,
            referenceNo: saved.returnNumber,
            voucherDate: saved.createdAt,
            debitAccountId:
                _originalCreditAccountId!, // Debit Cash (net refund amount)
            creditAccountId:
                _originalDebitAccountId!, // Credit Receivables (net refund amount)
            amount: netRefundAmount, // Net refund after deduction
            narration:
                'Sales Return ${saved.returnNumber} - Net Refund Amount ${netRefundAmount.toStringAsFixed(2)}',
            approvalStatus: 'Pending',
            userId: currentUser?.id,
          );

          // Transaction 2: Payment Voucher - Dr Cash (deduction), Cr Profit (deduction)
          // Total Cash debit = net refund + deduction = full return amount
          await AccountManagementService.upsertTransactionForReference(
            type: 'Payment',
            referenceType: 'SalesReturn',
            referenceId: saved.id,
            referenceNo: '${saved.returnNumber}-DED',
            voucherDate: saved.createdAt,
            debitAccountId:
                _originalCreditAccountId!, // Debit Cash (deduction amount)
            creditAccountId:
                profitAccountId, // Credit Profit Account (deduction amount)
            amount: _deductionAmount,
            narration:
                'Sales Return ${saved.returnNumber} - Deduction Amount (${_deductionAmount.toStringAsFixed(2)}) credited to Profit Account',
            approvalStatus: 'Pending',
            userId: currentUser?.id,
          );
        } else if (_deductionAmount > 0 && netRefundAmount <= 0) {
          // If deduction equals or exceeds return amount, only credit profit account
          // Payment Voucher - Dr Cash (full amount), Cr Profit (full amount)
          await AccountManagementService.upsertTransactionForReference(
            type: 'Payment',
            referenceType: 'SalesReturn',
            referenceId: saved.id,
            referenceNo: '${saved.returnNumber}-DED',
            voucherDate: saved.createdAt,
            debitAccountId:
                _originalCreditAccountId!, // Debit Cash (full amount)
            creditAccountId: profitAccountId, // Credit Profit Account
            amount: saved.totalAmount, // Use total return amount as deduction
            narration:
                'Sales Return ${saved.returnNumber} - Full Amount (${saved.totalAmount.toStringAsFixed(2)}) credited to Profit Account',
            approvalStatus: 'Pending',
            userId: currentUser?.id,
          );
        } else {
          // No deduction: Single entry - Debit Sales, Credit Receivables (full return amount)
          await AccountManagementService.upsertTransactionForReference(
            type: 'SalesReturn',
            referenceType: 'SalesReturn',
            referenceId: saved.id,
            referenceNo: saved.returnNumber,
            voucherDate: saved.createdAt,
            debitAccountId:
                _originalCreditAccountId!, // Reverse: debit what was credited (Sales)
            creditAccountId:
                _originalDebitAccountId!, // Reverse: credit what was debited (Receivables)
            amount: saved.totalAmount,
            narration: 'Sales Return ${saved.returnNumber}',
            approvalStatus: 'Pending',
            userId: currentUser?.id,
          );
        }
      } else {
        saved = await SalesManagementService.updateSalesReturn(
          salesReturn,
          userId: currentUser?.id,
        );

        // Calculate net refund amount (return amount - deduction)
        final netRefundAmount = saved.totalAmount - _deductionAmount;

        if (_deductionAmount > 0 && netRefundAmount > 0) {
          // Split credit side: Net refund to Receivables, Deduction to Profit
          // Transaction 1: Dr Cash (net refund), Cr Receivables (net refund)
          await AccountManagementService.upsertTransactionForReference(
            type: 'SalesReturn',
            referenceType: 'SalesReturn',
            referenceId: saved.id,
            referenceNo: saved.returnNumber,
            voucherDate: saved.createdAt,
            debitAccountId:
                _originalCreditAccountId!, // Debit Cash (net refund amount)
            creditAccountId:
                _originalDebitAccountId!, // Credit Receivables (net refund amount)
            amount: netRefundAmount, // Net refund after deduction
            narration:
                'Sales Return ${saved.returnNumber} - Net Refund Amount ${netRefundAmount.toStringAsFixed(2)}',
            approvalStatus: 'Pending',
            userId: currentUser?.id,
          );

          // Transaction 2: Payment Voucher - Dr Cash (deduction), Cr Profit (deduction)
          // Total Cash debit = net refund + deduction = full return amount
          await AccountManagementService.upsertTransactionForReference(
            type: 'Payment',
            referenceType: 'SalesReturn',
            referenceId: saved.id,
            referenceNo: '${saved.returnNumber}-DED',
            voucherDate: saved.createdAt,
            debitAccountId:
                _originalCreditAccountId!, // Debit Cash (deduction amount)
            creditAccountId:
                profitAccountId, // Credit Profit Account (deduction amount)
            amount: _deductionAmount,
            narration:
                'Sales Return ${saved.returnNumber} - Deduction Amount (${_deductionAmount.toStringAsFixed(2)}) credited to Profit Account',
            approvalStatus: 'Pending',
            userId: currentUser?.id,
          );
        } else if (_deductionAmount > 0 && netRefundAmount <= 0) {
          // If deduction equals or exceeds return amount, only credit profit account
          // Delete any existing main return transaction
          final existingReturn =
              AccountManagementService.getTransactionByReference(
            referenceType: 'SalesReturn',
            referenceId: saved.id,
            type: 'SalesReturn',
          );
          if (existingReturn != null) {
            await AccountManagementService.deleteTransaction(existingReturn.id,
                userId: currentUser?.id);
          }

          await AccountManagementService.upsertTransactionForReference(
            type: 'Payment',
            referenceType: 'SalesReturn',
            referenceId: saved.id,
            referenceNo: '${saved.returnNumber}-DED',
            voucherDate: saved.createdAt,
            debitAccountId:
                _originalCreditAccountId!, // Debit Cash (deduction amount)
            creditAccountId: profitAccountId, // Credit Profit Account
            amount: saved.totalAmount, // Use total return amount as deduction
            narration:
                'Sales Return ${saved.returnNumber} - Full Amount (${saved.totalAmount.toStringAsFixed(2)}) credited to Profit Account',
            approvalStatus: 'Pending',
            userId: currentUser?.id,
          );
        } else {
          // No deduction: Single entry - Debit Sales, Credit Receivables (full return amount)
          // Also delete any existing deduction transaction if deduction was removed
          final existingDeduction =
              AccountManagementService.getTransactionByReference(
            referenceType: 'SalesReturn',
            referenceId: saved.id,
            type: 'Payment',
          );
          if (existingDeduction != null) {
            await AccountManagementService.deleteTransaction(
                existingDeduction.id,
                userId: currentUser?.id);
          }

          await AccountManagementService.upsertTransactionForReference(
            type: 'SalesReturn',
            referenceType: 'SalesReturn',
            referenceId: saved.id,
            referenceNo: saved.returnNumber,
            voucherDate: saved.createdAt,
            debitAccountId:
                _originalCreditAccountId!, // Reverse: debit what was credited
            creditAccountId:
                _originalDebitAccountId!, // Reverse: credit what was debited
            amount: saved.totalAmount,
            narration: 'Sales Return ${saved.returnNumber}',
            approvalStatus: 'Pending',
            userId: currentUser?.id,
          );
        }
      }

      // Check if any related transaction is approved, then approve the sales return
      final relatedTransactions = AccountManagementService.getTransactions()
          .where((t) =>
              t.referenceType == 'SalesReturn' && t.referenceId == saved.id)
          .toList();

      if (relatedTransactions.isNotEmpty &&
          relatedTransactions.any((t) => t.approvalStatus == 'Approved')) {
        // If any transaction is approved, update sales return status to Approved
        if (saved.status != 'Approved') {
          await SalesManagementService.updateSalesReturn(
            saved.copyWith(status: 'Approved'),
            userId: currentUser?.id,
          );
        }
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
          message: 'Failed to save sales return: $e',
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
        width: 900,
        height: 700,
        padding: const EdgeInsets.all(12),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    widget.salesReturn == null
                        ? 'New Sales Return'
                        : 'Edit Sales Return',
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
                      // Original Sale and Reason in one row
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _selectedOriginalSaleId,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: 'Original Sale *',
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
                              selectedItemBuilder: (context) {
                                final theme = Theme.of(context);
                                final style = TextStyle(
                                  fontSize: 13,
                                  color: theme.textTheme.bodyMedium?.color,
                                );
                                final posItems = _posBillings.map((billing) {
                                  return Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      'POS: ${billing.saleNumber} - $_currencyCode ${billing.totalAmount.toStringAsFixed(2)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: style,
                                    ),
                                  );
                                });
                                final invItems = _salesInvoices.map((invoice) {
                                  return Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      'Invoice: ${invoice.invoiceNumber} - $_currencyCode ${invoice.totalAmount.toStringAsFixed(2)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: style,
                                    ),
                                  );
                                });
                                return [...posItems, ...invItems].toList();
                              },
                              items: [
                                ..._posBillings.map((billing) {
                                  return DropdownMenuItem<String>(
                                    value: billing.id,
                                    child: SizedBox(
                                      width: double.infinity,
                                      child: Text(
                                        'POS: ${billing.saleNumber} - $_currencyCode ${billing.totalAmount.toStringAsFixed(2)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          color:
                                              theme.textTheme.bodyMedium?.color,
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                                ..._salesInvoices.map((invoice) {
                                  return DropdownMenuItem<String>(
                                    value: invoice.id,
                                    child: SizedBox(
                                      width: double.infinity,
                                      child: Text(
                                        'Invoice: ${invoice.invoiceNumber} - $_currencyCode ${invoice.totalAmount.toStringAsFixed(2)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          color:
                                              theme.textTheme.bodyMedium?.color,
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                              ],
                              onChanged: (value) {
                                setState(() {
                                  _selectedOriginalSaleId = value;
                                  _items = []; // Clear items when sale changes
                                });
                                if (value != null) {
                                  _loadOriginalSaleItems();
                                }
                              },
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please select original sale';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              controller: _reasonController,
                              decoration: InputDecoration(
                                labelText: 'Reason *',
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
                                  return 'Reason is required';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // Items Section
                      Text(
                        'Select Items to Return',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: theme.textTheme.titleLarge?.color,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_availableItems.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            border: Border.all(color: theme.dividerColor),
                            borderRadius: BorderRadius.circular(2),
                          ),
                          child: Center(
                            child: Text(
                              _selectedOriginalSaleId == null
                                  ? 'Please select an original sale to load items.'
                                  : 'No items found in the selected sale.',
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
                          child: Column(
                            children:
                                _availableItems.asMap().entries.map((entry) {
                              final index = entry.key;
                              final availableItem = entry.value;
                              final saleItem = availableItem.saleItem;
                              return CheckboxListTile(
                                title: Text(
                                  saleItem.productName,
                                  style: const TextStyle(fontSize: 13),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'SKU: ${saleItem.productSku} | Original Qty: ${saleItem.quantity}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: theme.textTheme.bodyMedium?.color
                                            ?.withValues(alpha: 0.7),
                                      ),
                                    ),
                                    if (availableItem.isSelected) ...[
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          Text(
                                            'Return Qty: ',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: theme
                                                  .textTheme.bodyMedium?.color,
                                            ),
                                          ),
                                          SizedBox(
                                            width: 80,
                                            child: TextFormField(
                                              initialValue: availableItem
                                                  .returnQuantity
                                                  .toString(),
                                              keyboardType:
                                                  TextInputType.number,
                                              style:
                                                  const TextStyle(fontSize: 11),
                                              decoration: InputDecoration(
                                                isDense: true,
                                                contentPadding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 4,
                                                ),
                                                border: OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                  borderSide: BorderSide(
                                                    color: theme.dividerColor,
                                                    width: 1,
                                                  ),
                                                ),
                                                constraints:
                                                    const BoxConstraints(
                                                  maxHeight: 28,
                                                ),
                                              ),
                                              onChanged: (value) {
                                                final qty =
                                                    int.tryParse(value) ?? 0;
                                                final maxQty =
                                                    saleItem.quantity;
                                                final finalQty =
                                                    qty.clamp(0, maxQty);
                                                _updateReturnQuantity(
                                                    index, finalQty);
                                              },
                                            ),
                                          ),
                                          Text(
                                            ' (Max: ${saleItem.quantity})',
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: theme
                                                  .textTheme.bodyMedium?.color
                                                  ?.withValues(alpha: 0.6),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                                secondary: Text(
                                  '$_currencyCode ${saleItem.total.toStringAsFixed(2)}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: theme.textTheme.bodyMedium?.color,
                                  ),
                                ),
                                value: availableItem.isSelected,
                                onChanged: (_) => _toggleItemSelection(index),
                              );
                            }).toList(),
                          ),
                        ),
                      const SizedBox(height: 10),
                      if (_items.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: theme.cardColor,
                            border: Border.all(color: theme.dividerColor),
                            borderRadius: BorderRadius.circular(2),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Selected Items Summary:',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: theme.textTheme.titleLarge?.color,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ..._items.map((item) => Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          '${item.productName} (x${item.quantity})',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: theme
                                                .textTheme.bodyMedium?.color,
                                          ),
                                        ),
                                        Text(
                                          '$_currencyCode ${item.total.toStringAsFixed(2)}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: theme
                                                .textTheme.bodyMedium?.color,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )),
                            ],
                          ),
                        ),
                      const SizedBox(height: 12),
                      // Deduction Amount
                      TextFormField(
                        controller: _deductionAmountController,
                        decoration: InputDecoration(
                          labelText: 'Deduction Amount',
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
                          prefixText: '$_currencyCode ',
                        ),
                        keyboardType: TextInputType.number,
                        style: TextStyle(
                          fontSize: 14,
                          color: theme.textTheme.bodyMedium?.color,
                        ),
                        onChanged: (value) {
                          setState(() {
                            _deductionAmount = double.tryParse(value) ?? 0.0;
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      // Final Summary in bullets (one row)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: theme.cardColor,
                          border: Border.all(color: theme.dividerColor),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: Wrap(
                          spacing: 24,
                          runSpacing: 8,
                          children: [
                            if (_customerName != null &&
                                _customerName!.isNotEmpty)
                              Text(
                                '• Customer: $_customerName',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: theme.textTheme.bodyMedium?.color,
                                ),
                              ),
                            if (_discountAmount > 0) ...[
                              Text(
                                '• Subtotal: $_currencyCode ${_subtotalBeforeDiscount.toStringAsFixed(2)}',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: theme.textTheme.bodyMedium?.color,
                                ),
                              ),
                              Text(
                                '• Discount: -$_currencyCode ${_discountAmount.toStringAsFixed(2)}',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.green.shade700,
                                ),
                              ),
                              Text(
                                '• Subtotal (after discount): $_currencyCode ${_subtotal.toStringAsFixed(2)}',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: theme.textTheme.bodyMedium?.color,
                                ),
                              ),
                            ] else
                              Text(
                                '• Subtotal: $_currencyCode ${_subtotal.toStringAsFixed(2)}',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: theme.textTheme.bodyMedium?.color,
                                ),
                              ),
                            Text(
                              '• Tax (${_taxRate.toStringAsFixed(1)}%): $_currencyCode ${_taxAmount.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontSize: 13,
                                color: theme.textTheme.bodyMedium?.color,
                              ),
                            ),
                            Text(
                              '• Return Amount: $_currencyCode ${_totalAmount.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontSize: 13,
                                color: theme.textTheme.bodyMedium?.color,
                              ),
                            ),
                            if (_deductionAmount > 0)
                              Text(
                                '• Deduction: $_currencyCode ${_deductionAmount.toStringAsFixed(2)}',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.orange.shade700,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            Text(
                              '• Net Refund: $_currencyCode ${_netRefund.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: theme.primaryColor,
                              ),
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

// Dialog for adding return items
class _AddReturnItemDialog extends StatefulWidget {
  final Function(ReturnItem) onItemAdded;

  const _AddReturnItemDialog({
    required this.onItemAdded,
  });

  @override
  State<_AddReturnItemDialog> createState() => _AddReturnItemDialogState();
}

class _AddReturnItemDialogState extends State<_AddReturnItemDialog> {
  Product? _selectedProduct;
  final _quantityController = TextEditingController(text: '1');
  List<Product> _products = [];
  bool _isLoading = true;
  String _currencyCode = 'USD';

  @override
  void initState() {
    super.initState();
    _loadCurrencyCode();
    _loadProducts();
  }

  Future<void> _loadCurrencyCode() async {
    try {
      await SettingsService.initializeSystemConfiguration();
      if (!mounted) return;
      setState(() {
        _currencyCode =
            SettingsService.getDefaultCurrency()?.currencyCode ?? 'USD';
      });
    } catch (_) {
      _currencyCode = 'USD';
    }
  }

  Future<void> _loadProducts() async {
    setState(() {
      _isLoading = true;
    });
    try {
      await InventoryManagementService.initialize();
      if (mounted) {
        setState(() {
          _products = InventoryManagementService.getProducts();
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

  @override
  void dispose() {
    _quantityController.dispose();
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

    final unitPrice = _selectedProduct!.price;
    final itemTotal = unitPrice * quantity;

    final item = ReturnItem(
      productId: _selectedProduct!.id,
      productName: _selectedProduct!.name,
      productSku: _selectedProduct!.sku,
      unitPrice: unitPrice,
      quantity: quantity,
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
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Add Return Item',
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
                    items: _products.map((product) {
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
                  TextFormField(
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
                              '$_currencyCode ${_selectedProduct!.price.toStringAsFixed(2)}',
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
                            style: TextStyle(
                                color: theme.textTheme.bodyMedium?.color)),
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
