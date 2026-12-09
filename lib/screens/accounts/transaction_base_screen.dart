import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:printing/printing.dart';

import '../../models/account.dart';
import '../../models/accounting_transaction.dart';
import '../../providers/session_provider.dart';
import '../../services/account_management_service.dart';
import '../../services/settings_service.dart';
import '../../services/transaction_voucher_pdf_service.dart';
import '../../services/user_management_service.dart';
import '../../widgets/custom_dialog.dart';
import '../../widgets/pdf_loading_dialog.dart';
import '../../widgets/pdf_style_modal_helper.dart';
import 'package:point_of_sale/theme/ace.dart';

class TransactionBaseScreen extends StatefulWidget {
  final String route;
  final String title;
  final String transactionType; // Receiving, Payment, Journal, Adjustment

  const TransactionBaseScreen({
    super.key,
    required this.route,
    required this.title,
    required this.transactionType,
  });

  @override
  State<TransactionBaseScreen> createState() => _TransactionBaseScreenState();
}

class _TransactionBaseScreenState extends State<TransactionBaseScreen> {
  bool _isLoading = true;
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  DateTime _startDate = DateTime.now().subtract(const Duration(days: 30));
  DateTime _endDate = DateTime.now();
  List<AccountingTransaction> _txns = [];
  List<Account> _accounts = [];
  String _currencyCode = 'USD';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      _searchQuery = _searchController.text;
    });
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _performSearch() async {
    setState(() {
      _isSearching = true;
    });
    await Future.delayed(const Duration(milliseconds: 300));
    if (mounted) {
      setState(() {
        _isSearching = false;
      });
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

  List<String> get _includedTypes {
    switch (widget.transactionType) {
      case 'Receiving':
        // Show auto-created Sales receipts as well (POS + Receipt module).
        return const ['Receiving', 'SalesPOS', 'SalesReceipt'];
      case 'Journal':
        // Show auto-created Sales invoices as well.
        return const ['Journal', 'SalesInvoice'];
      case 'Adjustment':
        // Show auto-created Sales returns as well.
        return const ['Adjustment', 'SalesReturn'];
      case 'Payment':
      default:
        return [widget.transactionType];
    }
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    await AccountManagementService.initialize();
    await SettingsService.initializeSystemConfiguration();
    if (!mounted) return;
    setState(() {
      _accounts = AccountManagementService.getAccounts();
      // Load all transactions and filter locally so Sales & Billing vouchers
      // can appear in the relevant voucher screens.
      _txns = AccountManagementService.getTransactions();
      _currencyCode =
          SettingsService.getDefaultCurrency()?.currencyCode ?? 'USD';
      _isLoading = false;
    });
  }

  List<AccountingTransaction> get _filtered {
    var filtered = _txns.where((t) => _includedTypes.contains(t.type)).toList();

    // Date filtering
    filtered = filtered.where((t) {
      final txnDate =
          DateTime(t.voucherDate.year, t.voucherDate.month, t.voucherDate.day);
      final start = DateTime(_startDate.year, _startDate.month, _startDate.day);
      final end = DateTime(_endDate.year, _endDate.month, _endDate.day);
      return (txnDate.isAfter(start) || txnDate.isAtSameMomentAs(start)) &&
          (txnDate.isBefore(end) || txnDate.isAtSameMomentAs(end));
    }).toList();

    // Search filtering
    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      filtered = filtered.where((t) {
        return t.voucherNo.toLowerCase().contains(q) ||
            (t.referenceNo ?? '').toLowerCase().contains(q) ||
            (t.narration ?? '').toLowerCase().contains(q) ||
            t.approvalStatus.toLowerCase().contains(q);
      }).toList();
    }

    return filtered;
  }

  Color _statusFg(String s) {
    switch (s) {
      case 'Approved':
        return Colors.blue.shade700;
      case 'Rejected':
        return Colors.red.shade700;
      case 'Completed':
        return Colors.green.shade700;
      case 'Pending':
      default:
        return Colors.orange.shade700;
    }
  }

  Color _statusBg(String s) {
    switch (s) {
      case 'Approved':
        return Colors.blue.shade50;
      case 'Rejected':
        return Colors.red.shade50;
      case 'Completed':
        return Colors.green.shade50;
      case 'Pending':
      default:
        return Colors.orange.shade50;
    }
  }

  Future<void> _showForm({AccountingTransaction? txn}) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => _TransactionFormDialog(
        route: widget.route,
        title: widget.title,
        type: widget.transactionType,
        txn: txn,
        accounts: _accounts,
        onSaved: () async {
          Navigator.of(context).pop();
          await _load();
        },
      ),
    );
  }

  Future<void> _delete(AccountingTransaction txn) async {
    // Prevent deletion if transaction is from POS Billing
    if (AccountManagementService.isTransactionFromPosBilling(txn)) {
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Cannot Delete',
          message:
              'This transaction voucher was auto-created from a POS Billing entry and cannot be deleted. Please delete the POS Billing entry instead.',
        );
      }
      return;
    }

    final ok = await ConfirmationDialog.show(
      context: context,
      title: 'Delete Voucher',
      message: 'Delete voucher "${txn.voucherNo}"?',
      confirmText: 'Delete',
      cancelText: 'Cancel',
      isDanger: true,
      icon: Icons.delete_outline,
    );
    if (ok != true || !mounted) return;
    try {
      final sessionProvider =
          Provider.of<SessionProvider>(context, listen: false);
      await AccountManagementService.deleteTransaction(
        txn.id,
        userId: sessionProvider.currentUser?.id,
      );
      await _load();
      if (mounted) {
        SuccessDialog.show(
          context: context,
          title: 'Success',
          message: 'Deleted.',
        );
      }
    } catch (e) {
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Error',
          message: e.toString(),
        );
      }
    }
  }

  Future<void> _confirmAndUpdateStatus(
    AccountingTransaction txn,
    String newStatus,
  ) async {
    if (newStatus == txn.approvalStatus) return;

    final ok = await ConfirmationDialog.show(
      context: context,
      title: 'Change Status',
      message: 'Change voucher "${txn.voucherNo}" status from '
          '"${txn.approvalStatus}" to "$newStatus"?',
      confirmText: 'Change',
      cancelText: 'Cancel',
      icon: Icons.swap_horiz,
    );
    if (ok != true) return;
    if (!mounted) return;

    try {
      final sessionProvider =
          Provider.of<SessionProvider>(context, listen: false);
      final updated = txn.copyWith(approvalStatus: newStatus);
      await AccountManagementService.updateTransactionWithEntries(
        updated,
        userId: sessionProvider.currentUser?.id,
      );
      await _load();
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

  Future<void> _printVoucher(AccountingTransaction txn) async {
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

  Future<void> _downloadVoucher(AccountingTransaction txn) async {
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

  Future<void> _showVoucherDetailsDialog(AccountingTransaction txn) async {
    final debitAccount =
        AccountManagementService.getAccountById(txn.debitAccountId);
    final creditAccount =
        AccountManagementService.getAccountById(txn.creditAccountId);
    final entries = AccountManagementService.getPaymentsByTransactionId(txn.id);

    if (debitAccount == null || creditAccount == null) {
      ErrorDialog.show(
        context: context,
        title: 'Error',
        message: 'Account information not found.',
      );
      return;
    }

    // Get currency code
    await SettingsService.initializeSystemConfiguration();
    final currencyCode =
        SettingsService.getDefaultCurrency()?.currencyCode ?? 'USD';

    // Build PDF-style header
    final header = await PdfStyleModalHelper.buildPdfHeader(
      documentTitle: 'VOUCHER',
      documentDate: 'Date: ${PdfStyleModalHelper.fmtDate(txn.voucherDate)}',
    );

    // Build PDF-style footer
    final footer = await PdfStyleModalHelper.buildPdfFooter();

    // Helper to format money
    String fmtMoney(num v) => PdfStyleModalHelper.fmtMoney(v, currencyCode);

    final referenceText =
        '${txn.referenceType ?? ''} ${txn.referenceNo ?? ''}'.trim();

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
            // First row: Type, Status, Reference
            Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                PdfStyleModalHelper.buildInfoItemInline('Type', txn.type),
                const SizedBox(width: 16),
                PdfStyleModalHelper.buildInfoItemInline(
                    'Status', txn.approvalStatus),
                if (referenceText.isNotEmpty) ...[
                  const SizedBox(width: 16),
                  PdfStyleModalHelper.buildInfoItemInline(
                      'Reference', referenceText),
                ],
              ],
            ),
            const SizedBox(height: 8),
            // Second row: Debit Account, Credit Account
            Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                PdfStyleModalHelper.buildInfoItemInline(
                  'Debit Account',
                  '${debitAccount.accountNumber} - ${debitAccount.name}',
                ),
                const SizedBox(width: 16),
                PdfStyleModalHelper.buildInfoItemInline(
                  'Credit Account',
                  '${creditAccount.accountNumber} - ${creditAccount.name}',
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Third row: Voucher number (bold, primary color) on left, Date on right
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Voucher #: ${txn.voucherNo}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: PdfStyleModalHelper.primaryColor,
                  ),
                ),
                Text(
                  'Date: ${PdfStyleModalHelper.fmtDate(txn.voucherDate)}',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.normal,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Entries table
            Table(
              border: TableBorder.all(
                color: Colors.grey.shade300,
                width: 0.5,
              ),
              columnWidths: const {
                0: FlexColumnWidth(0.6), // S#
                1: FlexColumnWidth(3.5), // Account
                2: FlexColumnWidth(1.5), // Debit
                3: FlexColumnWidth(1.5), // Credit
              },
              children: [
                // Header row with dark gray background and white text
                TableRow(
                  decoration: const BoxDecoration(
                    color: PdfStyleModalHelper.tableHeaderColor,
                  ),
                  children: [
                    PdfStyleModalHelper.buildTableCell('S#', isHeader: true),
                    PdfStyleModalHelper.buildTableCell('Account',
                        isHeader: true),
                    PdfStyleModalHelper.buildTableCell('Debit', isHeader: true),
                    PdfStyleModalHelper.buildTableCell('Credit',
                        isHeader: true),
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
                  return TableRow(
                    children: [
                      PdfStyleModalHelper.buildTableCell('${index + 1}'),
                      PdfStyleModalHelper.buildTableCell(
                          '$accName (${e.accountNumber})'),
                      PdfStyleModalHelper.buildTableCell(
                        e.debitAmount > 0 ? fmtMoney(e.debitAmount) : '-',
                      ),
                      PdfStyleModalHelper.buildTableCell(
                        e.creditAmount > 0 ? fmtMoney(e.creditAmount) : '-',
                      ),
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
                      'Amount : ${fmtMoney(txn.amount)}',
                      style: const TextStyle(fontSize: 9),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Amount in dark gray box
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
                        'Amount',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        fmtMoney(txn.amount),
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
            if ((txn.narration ?? '').trim().isNotEmpty) ...[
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
                txn.narration!.trim(),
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

  Widget _buildTransactionList(
    BuildContext context,
    ThemeData theme,
    bool canEdit,
    bool canDelete,
    bool canPdf,
    bool canDownload,
  ) {
    const statuses = ['Pending', 'Approved', 'Rejected', 'Completed'];

    return LayoutBuilder(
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
                headingRowHeight: 40,
                dataRowMinHeight: 40,
                columns: const [
                  DataColumn(
                    label: Text(
                      'Voucher No',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'Invoice',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'Date',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'Amount',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'Status',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'Narration',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'Actions',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
                rows: _filtered.map((t) {
                  Future<void> showDetails() => _showVoucherDetailsDialog(t);
                  return DataRow(
                    cells: [
                      DataCell(
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 120),
                          child: Text(
                            t.voucherNo,
                            style: const TextStyle(fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                        onTap: showDetails,
                      ),
                      DataCell(
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 150),
                          child: Text(
                            t.referenceNo ?? '-',
                            style: const TextStyle(fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                        onTap: showDetails,
                      ),
                      DataCell(
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 100),
                          child: Text(
                            '${t.voucherDate.day}/${t.voucherDate.month}/${t.voucherDate.year}',
                            style: const TextStyle(fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                        onTap: showDetails,
                      ),
                      DataCell(
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 100),
                          child: Text(
                            '$_currencyCode ${t.amount.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: theme.primaryColor,
                            ),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                        onTap: showDetails,
                      ),
                      DataCell(
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 0,
                          ),
                          decoration: BoxDecoration(
                            color: _statusBg(t.approvalStatus),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: t.approvalStatus,
                              isDense: true,
                              icon: Icon(
                                Icons.arrow_drop_down,
                                size: 18,
                                color: _statusFg(t.approvalStatus),
                              ),
                              items: statuses.map((status) {
                                return DropdownMenuItem(
                                  value: status,
                                  child: Text(
                                    status,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: _statusFg(status),
                                    ),
                                  ),
                                );
                              }).toList(),
                              selectedItemBuilder: (ctx) {
                                return statuses.map((status) {
                                  return Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      status,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: _statusFg(status),
                                      ),
                                    ),
                                  );
                                }).toList();
                              },
                              onChanged: canEdit
                                  ? (v) {
                                      if (v == null) return;
                                      _confirmAndUpdateStatus(t, v);
                                    }
                                  : null,
                            ),
                          ),
                        ),
                      ),
                      DataCell(
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 200),
                          child: Text(
                            t.narration ?? '-',
                            style: const TextStyle(fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                        onTap: showDetails,
                      ),
                      DataCell(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (canPdf)
                              IconButton(
                                icon: Icon(
                                  Icons.receipt_long_outlined,
                                  size: 18,
                                  color: theme.colorScheme.secondary,
                                ),
                                onPressed: () => _printVoucher(t),
                                tooltip: 'Voucher PDF',
                              ),
                            if (canDownload)
                              IconButton(
                                icon: Icon(
                                  Icons.download_for_offline_outlined,
                                  size: 18,
                                  color: theme.colorScheme.secondary,
                                ),
                                onPressed: () => _downloadVoucher(t),
                                tooltip: 'Voucher Download',
                              ),
                            IconButton(
                              tooltip: 'View Details',
                              icon: Icon(
                                Icons.receipt_long,
                                size: 18,
                                color: theme.primaryColor,
                              ),
                              onPressed: showDetails,
                            ),
                            if (canEdit)
                              IconButton(
                                tooltip: 'Edit',
                                icon: Icon(
                                  Icons.edit,
                                  size: 18,
                                  color: theme.primaryColor,
                                ),
                                onPressed: () => _showForm(txn: t),
                              ),
                            if (canDelete &&
                                !AccountManagementService
                                    .isTransactionFromPosBilling(t))
                              IconButton(
                                tooltip: 'Delete',
                                icon: const Icon(
                                  Icons.delete,
                                  size: 18,
                                  color: Colors.red,
                                ),
                                onPressed: () => _delete(t),
                              ),
                          ],
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentUser = Provider.of<SessionProvider>(context).currentUser;
    final canAdd = UserManagementService.hasRoutePermissionType(
        currentUser, widget.route, 'add');
    final canEdit = UserManagementService.hasRoutePermissionType(
        currentUser, widget.route, 'edit');
    final canDelete = UserManagementService.hasRoutePermissionType(
        currentUser, widget.route, 'delete');
    final canPdf = UserManagementService.hasRoutePermissionType(
        currentUser, widget.route, 'pdf');
    final canDownload = UserManagementService.hasRoutePermissionType(
        currentUser, widget.route, 'download');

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
                    Text(
                      widget.title,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w400,
                        color: Ace.title,
                      ),
                    ),
                    const Spacer(),
                    if (canAdd)
                      ElevatedButton.icon(
                        onPressed: () => _showForm(),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Add New'),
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
                                'Search by voucher no, narration, or status...',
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
                        onPressed: () {
                          _performSearch();
                          _load();
                        },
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
          Expanded(
            child: _isLoading || _isSearching
                ? const Center(child: CircularProgressIndicator())
                : _filtered.isEmpty
                    ? Center(
                        child: Text(
                          'No vouchers found',
                          style: TextStyle(
                              color: theme.textTheme.bodyMedium?.color),
                        ),
                      )
                    : _buildTransactionList(context, theme, canEdit, canDelete,
                        canPdf, canDownload),
          ),
        ],
      ),
    );
  }
}

class _TransactionFormDialog extends StatefulWidget {
  final String route;
  final String title;
  final String type;
  final AccountingTransaction? txn;
  final List<Account> accounts;
  final VoidCallback onSaved;

  const _TransactionFormDialog({
    required this.route,
    required this.title,
    required this.type,
    required this.txn,
    required this.accounts,
    required this.onSaved,
  });

  @override
  State<_TransactionFormDialog> createState() => _TransactionFormDialogState();
}

class _TransactionFormDialogState extends State<_TransactionFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _invoiceNoController;
  late TextEditingController _amountController;
  late TextEditingController _narrationController;
  DateTime _voucherDate = DateTime.now();
  String? _debitAccountId;
  String? _creditAccountId;
  String _status = 'Pending';
  bool _isFetchingInvoice = false;
  String? _invoiceHint;

  @override
  void initState() {
    super.initState();
    _invoiceNoController =
        TextEditingController(text: widget.txn?.referenceNo ?? '');
    _amountController = TextEditingController(
        text: widget.txn?.amount.toStringAsFixed(2) ?? '');
    _narrationController =
        TextEditingController(text: widget.txn?.narration ?? '');
    _voucherDate = widget.txn?.voucherDate ?? DateTime.now();
    _debitAccountId = widget.txn?.debitAccountId;
    _creditAccountId = widget.txn?.creditAccountId;
    _status = widget.txn?.approvalStatus ?? 'Pending';
  }

  @override
  void dispose() {
    _invoiceNoController.dispose();
    _amountController.dispose();
    _narrationController.dispose();
    super.dispose();
  }

  Future<void> _fetchInvoiceAmount({bool setVoucherDate = false}) async {
    final ref = _invoiceNoController.text.trim();
    if (ref.isEmpty) {
      setState(() => _invoiceHint = null);
      return;
    }

    setState(() {
      _isFetchingInvoice = true;
      _invoiceHint = null;
    });
    try {
      final res = await AccountManagementService.lookupReferenceByNumber(ref);
      if (!mounted) return;
      if (res == null) {
        setState(() {
          _invoiceHint = 'Not found';
          _isFetchingInvoice = false;
        });
        return;
      }

      final amt = (res['amount'] as num).toDouble();
      final type = res['referenceType'] as String?;
      final no = res['referenceNo'] as String?;
      final dt = res['voucherDate'] as DateTime?;

      setState(() {
        _amountController.text = amt.toStringAsFixed(2);
        if (setVoucherDate && dt != null) _voucherDate = dt;
        _invoiceHint = '${type ?? 'Reference'}: ${no ?? ref}';
        _isFetchingInvoice = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _invoiceHint = 'Error: $e';
        _isFetchingInvoice = false;
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _voucherDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() => _voucherDate = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_debitAccountId == null || _creditAccountId == null) {
      ErrorDialog.show(
        context: context,
        title: 'Error',
        message: 'Please select both debit and credit accounts.',
      );
      return;
    }
    if (_debitAccountId == _creditAccountId) {
      ErrorDialog.show(
        context: context,
        title: 'Error',
        message: 'Debit and credit accounts must be different.',
      );
      return;
    }

    final amount = double.tryParse(_amountController.text) ?? 0;
    final sessionProvider =
        Provider.of<SessionProvider>(context, listen: false);
    final userId = sessionProvider.currentUser?.id;

    try {
      final refNo = _invoiceNoController.text.trim().isEmpty
          ? null
          : _invoiceNoController.text.trim();
      String? refType;
      String? refId;
      if (refNo != null) {
        final res =
            await AccountManagementService.lookupReferenceByNumber(refNo);
        refType = res?['referenceType'] as String?;
        refId = res?['referenceId'] as String?;
      }

      if (widget.txn == null) {
        await AccountManagementService.createTransactionWithEntries(
          type: widget.type,
          voucherDate: _voucherDate,
          debitAccountId: _debitAccountId!,
          creditAccountId: _creditAccountId!,
          amount: amount,
          referenceNo: refNo,
          referenceType: refType,
          referenceId: refId,
          narration: _narrationController.text.trim().isEmpty
              ? null
              : _narrationController.text.trim(),
          approvalStatus: _status,
          userId: userId,
        );
      } else {
        final isFromPosBilling =
            AccountManagementService.isTransactionFromPosBilling(widget.txn!);
        final updated = widget.txn!.copyWith(
          // For POS Billing transactions, only update allowed fields
          amount: isFromPosBilling ? widget.txn!.amount : amount,
          voucherDate:
              isFromPosBilling ? widget.txn!.voucherDate : _voucherDate,
          debitAccountId: _debitAccountId,
          creditAccountId: _creditAccountId,
          referenceNo: isFromPosBilling ? widget.txn!.referenceNo : refNo,
          referenceType: isFromPosBilling ? widget.txn!.referenceType : refType,
          referenceId: isFromPosBilling ? widget.txn!.referenceId : refId,
          narration: _narrationController.text.trim().isEmpty
              ? null
              : _narrationController.text.trim(),
          approvalStatus: _status,
        );
        await AccountManagementService.updateTransactionWithEntries(
          updated,
          userId: userId,
        );
      }
      if (!mounted) return;
      widget.onSaved();
      SuccessDialog.show(
        context: context,
        title: 'Success',
        message: widget.txn == null ? 'Saved.' : 'Updated.',
      );
    } catch (e) {
      if (!mounted) return;
      ErrorDialog.show(
        context: context,
        title: 'Error',
        message: e.toString(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = Provider.of<SessionProvider>(context).currentUser;
    final canAdd = UserManagementService.hasRoutePermissionType(
        currentUser, widget.route, 'add');
    final canEdit = UserManagementService.hasRoutePermissionType(
        currentUser, widget.route, 'edit');
    final allowed = widget.txn == null ? canAdd : canEdit;
    final isFromPosBilling = widget.txn != null &&
        AccountManagementService.isTransactionFromPosBilling(widget.txn!);
    // For POS Billing transactions, only allow editing approval status, accounts, and narration
    final allowEditFields = !isFromPosBilling;

    return CustomDialog(
      title: widget.txn == null ? 'Add Voucher' : 'Edit Voucher',
      width: 760,
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _invoiceNoController,
              decoration: InputDecoration(
                labelText: 'Invoice / Reference No (Optional)',
                hintText: 'Sales Invoice number or POS sale number',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(2),
                ),
                suffixIcon: IconButton(
                  tooltip: 'Fetch amount',
                  onPressed: allowed && allowEditFields && !_isFetchingInvoice
                      ? () => _fetchInvoiceAmount(setVoucherDate: false)
                      : null,
                  icon: _isFetchingInvoice
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.search),
                ),
              ),
              enabled: allowed && allowEditFields,
              onFieldSubmitted: (_) {
                if (!allowed || !allowEditFields) return;
                _fetchInvoiceAmount(setVoucherDate: false);
              },
            ),
            if (_invoiceHint != null) ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _invoiceHint!,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).textTheme.bodyMedium?.color,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    readOnly: true,
                    decoration: InputDecoration(
                      labelText: 'Voucher Date',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(2),
                      ),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.calendar_month),
                        onPressed:
                            allowed && allowEditFields ? _pickDate : null,
                      ),
                    ),
                    controller: TextEditingController(
                      text:
                          '${_voucherDate.day}/${_voucherDate.month}/${_voucherDate.year}',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _status,
                    decoration: InputDecoration(
                      labelText: 'Approval Status',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    items: const [
                      DropdownMenuItem(
                          value: 'Pending', child: Text('Pending')),
                      DropdownMenuItem(
                          value: 'Approved', child: Text('Approved')),
                      DropdownMenuItem(
                          value: 'Rejected', child: Text('Rejected')),
                      DropdownMenuItem(
                          value: 'Completed', child: Text('Completed')),
                    ],
                    onChanged:
                        allowed ? (v) => setState(() => _status = v!) : null,
                    // Always allow editing approval status, even for POS Billing transactions
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _debitAccountId,
                    decoration: InputDecoration(
                      labelText: 'Debit Account *',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    items: widget.accounts
                        .map((a) => DropdownMenuItem(
                              value: a.id,
                              child: Text('${a.accountNumber} - ${a.name}'),
                            ))
                        .toList(),
                    onChanged: allowed
                        ? (v) => setState(() => _debitAccountId = v)
                        : null,
                    // Always allow editing debit account, even for POS Billing transactions
                    validator: (v) => v == null ? 'Required' : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _creditAccountId,
                    decoration: InputDecoration(
                      labelText: 'Credit Account *',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    items: widget.accounts
                        .map((a) => DropdownMenuItem(
                              value: a.id,
                              child: Text('${a.accountNumber} - ${a.name}'),
                            ))
                        .toList(),
                    onChanged: allowed
                        ? (v) => setState(() => _creditAccountId = v)
                        : null,
                    // Always allow editing credit account, even for POS Billing transactions
                    validator: (v) => v == null ? 'Required' : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _amountController,
              decoration: InputDecoration(
                labelText: 'Amount *',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              validator: (v) {
                final n = double.tryParse(v ?? '');
                if (n == null || n <= 0) return 'Enter a valid amount';
                return null;
              },
              enabled: allowed && allowEditFields,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _narrationController,
              decoration: InputDecoration(
                labelText: 'Narration',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              maxLines: 3,
              enabled: allowed,
              // Always allow editing narration, even for POS Billing transactions
            ),
            if (isFromPosBilling) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .errorContainer
                      .withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(2),
                  border: Border.all(
                    color: Theme.of(context)
                        .colorScheme
                        .primary
                        .withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: Theme.of(context).colorScheme.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'This voucher was auto-created from a POS Billing entry. You can only edit Approval Status, Debit/Credit Accounts, and Narration.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).textTheme.bodyMedium?.color,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        const CustomDialogAction(label: 'Cancel', dismissOnPressed: true),
        CustomDialogAction(
          label: widget.txn == null ? 'Save' : 'Update',
          isPrimary: true,
          dismissOnPressed: false,
          onPressed: allowed ? _save : null,
        ),
      ],
    );
  }
}
