import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/account_management_service.dart';
import '../../services/sales_management_service.dart';
import '../../services/settings_service.dart';
import '../../models/accounting_transaction.dart';
import '../../providers/session_provider.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/custom_dialog.dart';

class _InfoItem extends StatelessWidget {
  final String label;
  final String value;
  final ThemeData theme;
  final TextStyle? valueStyle;

  const _InfoItem({
    required this.label,
    required this.value,
    required this.theme,
    this.valueStyle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.6),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: valueStyle ??
              TextStyle(
                fontSize: 12,
                color: theme.textTheme.bodyMedium?.color,
              ),
        ),
      ],
    );
  }
}

class PendingApprovalsScreen extends StatefulWidget {
  const PendingApprovalsScreen({super.key});

  @override
  State<PendingApprovalsScreen> createState() => _PendingApprovalsScreenState();
}

class _PendingApprovalsScreenState extends State<PendingApprovalsScreen> {
  List<AccountingTransaction> _unapprovedTransactions = [];
  Set<String> _selectedTransactionIds = {};
  bool _isLoading = true;
  String _currencySymbol = '\$';
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });
    try {
      await AccountManagementService.initialize();
      await SalesManagementService.initialize();
      await SettingsService.initializeSystemConfiguration();

      if (!mounted) return;

      final transactions = AccountManagementService.getTransactions();
      final unapproved =
          transactions.where((t) => t.approvalStatus == 'Pending').toList();

      // Sort by date (newest first)
      unapproved.sort((a, b) => b.voucherDate.compareTo(a.voucherDate));

      setState(() {
        _unapprovedTransactions = unapproved;
        _currencySymbol = SettingsService.getCurrencySymbol();
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  List<AccountingTransaction> get _filteredTransactions {
    if (_searchQuery.isEmpty) return _unapprovedTransactions;
    final query = _searchQuery.toLowerCase();
    return _unapprovedTransactions.where((txn) {
      return txn.voucherNo.toLowerCase().contains(query) ||
          (txn.referenceNo?.toLowerCase().contains(query) ?? false) ||
          (txn.narration?.toLowerCase().contains(query) ?? false) ||
          (txn.referenceType?.toLowerCase().contains(query) ?? false);
    }).toList();
  }

  void _toggleSelection(String transactionId) {
    setState(() {
      if (_selectedTransactionIds.contains(transactionId)) {
        _selectedTransactionIds.remove(transactionId);
      } else {
        _selectedTransactionIds.add(transactionId);
      }
    });
  }

  void _selectAll() {
    setState(() {
      if (_selectedTransactionIds.length == _filteredTransactions.length) {
        _selectedTransactionIds.clear();
      } else {
        _selectedTransactionIds =
            _filteredTransactions.map((t) => t.id).toSet();
      }
    });
  }

  Future<void> _approveSelected() async {
    if (_selectedTransactionIds.isEmpty) {
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'No Selection',
          message: 'Please select at least one transaction to approve.',
        );
      }
      return;
    }

    final confirm = await ConfirmationDialog.show(
      context: context,
      title: 'Approve Transactions',
      message:
          'Are you sure you want to approve ${_selectedTransactionIds.length} transaction(s)?',
      confirmText: 'Approve',
      cancelText: 'Cancel',
      icon: Icons.check_circle,
    );

    if (confirm != true) return;

    try {
      final sessionProvider =
          Provider.of<SessionProvider>(context, listen: false);
      final currentUser = sessionProvider.currentUser;

      for (final transactionId in _selectedTransactionIds) {
        final transaction = _unapprovedTransactions.firstWhere(
          (t) => t.id == transactionId,
        );

        final updatedTransaction = transaction.copyWith(
          approvalStatus: 'Approved',
        );

        await AccountManagementService.updateTransactionWithEntries(
          updatedTransaction,
          userId: currentUser?.id,
        );
      }

      if (mounted) {
        SuccessDialog.show(
          context: context,
          title: 'Success',
          message:
              '${_selectedTransactionIds.length} transaction(s) approved successfully.',
        );
      }

      setState(() {
        _selectedTransactionIds.clear();
      });

      await _loadData();

      // Refresh notification count after approval
      if (mounted) {
        final notificationProvider =
            Provider.of<NotificationProvider>(context, listen: false);
        await notificationProvider.refreshCount();
      }
    } catch (e) {
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Error',
          message: 'Failed to approve transactions: $e',
        );
      }
    }
  }

  Future<void> _rejectSelected() async {
    if (_selectedTransactionIds.isEmpty) {
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'No Selection',
          message: 'Please select at least one transaction to reject.',
        );
      }
      return;
    }

    final confirm = await ConfirmationDialog.show(
      context: context,
      title: 'Reject Transactions',
      message:
          'Are you sure you want to reject ${_selectedTransactionIds.length} transaction(s)?',
      confirmText: 'Reject',
      cancelText: 'Cancel',
      icon: Icons.cancel,
    );

    if (confirm != true) return;

    try {
      final sessionProvider =
          Provider.of<SessionProvider>(context, listen: false);
      final currentUser = sessionProvider.currentUser;

      for (final transactionId in _selectedTransactionIds) {
        final transaction = _unapprovedTransactions.firstWhere(
          (t) => t.id == transactionId,
        );

        final updatedTransaction = transaction.copyWith(
          approvalStatus: 'Rejected',
        );

        await AccountManagementService.updateTransactionWithEntries(
          updatedTransaction,
          userId: currentUser?.id,
        );
      }

      if (mounted) {
        SuccessDialog.show(
          context: context,
          title: 'Success',
          message:
              '${_selectedTransactionIds.length} transaction(s) rejected successfully.',
        );
      }

      setState(() {
        _selectedTransactionIds.clear();
      });

      await _loadData();

      // Refresh notification count after rejection
      if (mounted) {
        final notificationProvider =
            Provider.of<NotificationProvider>(context, listen: false);
        await notificationProvider.refreshCount();
      }
    } catch (e) {
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Error',
          message: 'Failed to reject transactions: $e',
        );
      }
    }
  }

  String _getReferenceTypeLabel(String? refType) {
    switch (refType) {
      case 'SalesInvoice':
        return 'Sales Invoice';
      case 'PosBilling':
        return 'POS Sale';
      case 'Receipt':
        return 'Receipt';
      default:
        return refType ?? 'Other';
    }
  }

  String _getCustomerName(AccountingTransaction txn) {
    if (txn.referenceType == 'SalesInvoice' && txn.referenceId != null) {
      final invoice =
          SalesManagementService.getSalesInvoiceById(txn.referenceId!);
      return invoice?.customerName ?? '-';
    } else if (txn.referenceType == 'PosBilling' && txn.referenceId != null) {
      final billing =
          SalesManagementService.getPosBillingById(txn.referenceId!);
      return billing?.customerName ?? '-';
    } else if (txn.referenceType == 'Receipt' && txn.referenceId != null) {
      final receipt = SalesManagementService.getReceiptById(txn.referenceId!);
      return receipt?.customerName ?? '-';
    }
    return '-';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final allSelected = _filteredTransactions.isNotEmpty &&
        _selectedTransactionIds.length == _filteredTransactions.length;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.cardColor,
              border: Border(
                bottom: BorderSide(color: theme.dividerColor, width: 1),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.pending_actions,
                  color: theme.primaryColor,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pending Approvals',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: theme.textTheme.titleLarge?.color,
                        ),
                      ),
                      Text(
                        '${_unapprovedTransactions.length} transaction(s) pending approval',
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.textTheme.bodyMedium?.color
                              ?.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_filteredTransactions.isNotEmpty)
                  Checkbox(
                    value: allSelected,
                    onChanged: (_) => _selectAll(),
                  ),
                if (_selectedTransactionIds.isNotEmpty) ...[
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: _approveSelected,
                    icon: const Icon(Icons.check_circle, size: 18),
                    label: Text(
                        'Approve Selected (${_selectedTransactionIds.length})'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: _rejectSelected,
                    icon: const Icon(Icons.cancel, size: 18),
                    label: Text(
                        'Reject Selected (${_selectedTransactionIds.length})'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Search Bar
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.cardColor,
              border: Border(
                bottom: BorderSide(color: theme.dividerColor, width: 1),
              ),
            ),
            child: TextField(
              decoration: InputDecoration(
                hintText:
                    'Search by voucher number, reference, or narration...',
                hintStyle: TextStyle(
                  fontSize: 12,
                  color:
                      theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.6),
                ),
                prefixIcon: Icon(
                  Icons.search,
                  size: 20,
                  color:
                      theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.6),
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
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
              style: TextStyle(
                fontSize: 14,
                color: theme.textTheme.bodyMedium?.color,
              ),
              onChanged: (value) {
                setState(() {
                  _searchQuery = value;
                  _selectedTransactionIds.clear();
                });
              },
            ),
          ),

          // Data Table
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredTransactions.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.check_circle_outline,
                              size: 64,
                              color: theme.textTheme.bodyMedium?.color
                                  ?.withValues(alpha: 0.3),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'No pending approvals',
                              style: TextStyle(
                                fontSize: 16,
                                color: theme.textTheme.bodyMedium?.color
                                    ?.withValues(alpha: 0.7),
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: _filteredTransactions.length,
                        itemBuilder: (context, index) {
                          final txn = _filteredTransactions[index];
                          final isSelected =
                              _selectedTransactionIds.contains(txn.id);
                          final customerName = _getCustomerName(txn);
                          final refTypeLabel =
                              _getReferenceTypeLabel(txn.referenceType);

                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: theme.cardColor,
                              border: Border.all(
                                color: isSelected
                                    ? theme.primaryColor
                                    : theme.dividerColor,
                                width: isSelected ? 2 : 1,
                              ),
                              borderRadius: BorderRadius.circular(2),
                            ),
                            child: CheckboxListTile(
                              value: isSelected,
                              onChanged: (selected) {
                                if (selected != null) {
                                  _toggleSelection(txn.id);
                                }
                              },
                              title: Row(
                                children: [
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: theme.primaryColor
                                                    .withValues(alpha: 0.1),
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                txn.voucherNo,
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                  color: theme.primaryColor,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Row(
                                                children: [
                                                  Expanded(
                                                    child: _InfoItem(
                                                      label: 'Customer',
                                                      value: customerName,
                                                      theme: theme,
                                                    ),
                                                  ),
                                                  if ((txn.narration ?? '')
                                                      .trim()
                                                      .isNotEmpty)
                                                    Expanded(
                                                      child: _InfoItem(
                                                        label: 'Narration',
                                                        value: txn.narration!,
                                                        theme: theme,
                                                      ),
                                                    ),
                                                  Expanded(
                                                    child: _InfoItem(
                                                      label: 'Date',
                                                      value:
                                                          '${txn.voucherDate.day}/${txn.voucherDate.month}/${txn.voucherDate.year}',
                                                      theme: theme,
                                                    ),
                                                  ),
                                                  Expanded(
                                                    child: _InfoItem(
                                                      label: 'Amount',
                                                      value:
                                                          '$_currencySymbol${txn.amount.toStringAsFixed(2)}',
                                                      theme: theme,
                                                      valueStyle: TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color:
                                                            theme.primaryColor,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: theme.primaryColor
                                                    .withValues(alpha: 0.1),
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                refTypeLabel,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: theme.primaryColor,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              subtitle: const Padding(
                                padding: EdgeInsets.only(
                                  left: 44,
                                  top: 8,
                                  bottom: 8,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [],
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
