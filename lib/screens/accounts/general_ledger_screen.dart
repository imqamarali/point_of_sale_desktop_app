import 'package:flutter/material.dart';
import '../../services/account_management_service.dart';
import '../../services/settings_service.dart';
import '../../models/account.dart';
import '../../models/payment_entry.dart';
import 'package:point_of_sale/theme/ace.dart';

class GeneralLedgerScreen extends StatefulWidget {
  const GeneralLedgerScreen({super.key});

  @override
  State<GeneralLedgerScreen> createState() => _GeneralLedgerScreenState();
}

class _GeneralLedgerScreenState extends State<GeneralLedgerScreen> {
  List<Account> _accounts = [];
  Account? _selectedAccount;
  List<PaymentEntry> _entries = [];
  bool _isLoading = true;
  bool _isSearching = false;
  String _currencyCode = 'USD';
  DateTime _startDate = DateTime.now().subtract(const Duration(days: 30));
  DateTime _endDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _performSearch() async {
    if (_selectedAccount == null) return;
    setState(() {
      _isSearching = true;
    });
    await Future.delayed(const Duration(milliseconds: 300));
    _loadLedgerEntries();
    if (mounted) {
      setState(() {
        _isSearching = false;
      });
    }
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      await AccountManagementService.initialize();
      await SettingsService.initializeSystemConfiguration();
      if (!mounted) return;
      setState(() {
        _accounts = AccountManagementService.getAccounts()
            .where((a) => a.isActive)
            .toList();
        _currencyCode =
            SettingsService.getDefaultCurrency()?.currencyCode ?? 'USD';
        if (_selectedAccount != null) {
          _loadLedgerEntries();
        }
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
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
    if (picked != null) {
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
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        _endDate = picked;
      });
    }
  }

  void _loadLedgerEntries() {
    if (_selectedAccount == null) {
      _entries = [];
      return;
    }

    final payments =
        AccountManagementService.getPaymentsByAccountIdAndDateRange(
      _selectedAccount!.id,
      startDate: _startDate,
      endDate: _endDate,
    ).where((p) => p.approvalStatus == 'Approved').toList();
    // Create mutable copy and sort
    _entries = List<PaymentEntry>.from(payments);
    _entries.sort((a, b) => a.voucherDate.compareTo(b.voucherDate));
    setState(() {});
  }

  double _calculateRunningBalance(int index) {
    if (_selectedAccount == null) return 0.0;
    final account = _selectedAccount!;

    // Calculate opening balance (balance before start date) - only Approved entries
    final openingPayments =
        AccountManagementService.getPaymentsByAccountIdAndDateRange(
      account.id,
      endDate: _startDate.subtract(const Duration(days: 1)),
    ).where((p) => p.approvalStatus == 'Approved').toList();
    double balance = account.openingBalance;
    for (final payment in openingPayments) {
      balance += payment.debitAmount - payment.creditAmount;
    }

    // Add entries up to current index
    for (int i = 0; i <= index && i < _entries.length; i++) {
      balance += _entries[i].debitAmount - _entries[i].creditAmount;
    }

    return balance;
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Column(
        children: [
          // Header with Account Selector and Date Filters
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
                // Title Row
                const Row(
                  children: [
                    Text(
                      'General Ledger',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w400,
                        color: Ace.title,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Account Selector, Date Filters, and Search Button Row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Account Dropdown
                    Expanded(
                      flex: 2,
                      child: SizedBox(
                        height: 40,
                        child: DropdownButtonFormField<Account>(
                          initialValue: _selectedAccount,
                          decoration: InputDecoration(
                            labelText: 'Select Account',
                            labelStyle: const TextStyle(fontSize: 11),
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
                          items: _accounts.map((account) {
                            return DropdownMenuItem<Account>(
                              value: account,
                              child: Text(
                                '${account.accountNumber} - ${account.name}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: (account) {
                            setState(() {
                              _selectedAccount = account;
                            });
                          },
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
                          _loadData();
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
          // Data Table
          Expanded(
            child: _isLoading || _isSearching
                ? const Center(child: CircularProgressIndicator())
                : _selectedAccount == null
                    ? Center(
                        child: Text(
                          'Please select an account',
                          style: TextStyle(
                              color: theme.textTheme.bodyMedium?.color),
                        ),
                      )
                    : _entries.isEmpty
                        ? Center(
                            child: Text(
                              'No transactions found for this account in the selected date range',
                              style: TextStyle(
                                  color: theme.textTheme.bodyMedium?.color),
                            ),
                          )
                        : LayoutBuilder(
                            builder: (context, constraints) {
                              // Calculate opening balance - only Approved entries
                              final openingPayments = AccountManagementService
                                      .getPaymentsByAccountIdAndDateRange(
                                _selectedAccount!.id,
                                endDate: _startDate
                                    .subtract(const Duration(days: 1)),
                              )
                                  .where((p) => p.approvalStatus == 'Approved')
                                  .toList();
                              double openingBalance =
                                  _selectedAccount!.openingBalance;
                              for (final payment in openingPayments) {
                                openingBalance +=
                                    payment.debitAmount - payment.creditAmount;
                              }

                              return Container(
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  border: Border.all(color: theme.dividerColor),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                                margin: const EdgeInsets.all(12),
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.vertical,
                                    child: DataTable(
                                      border: Ace.tableBorder(context),
                                      columnSpacing: 12,
                                      horizontalMargin: 16,
                                      headingRowHeight: 40,
                                      dataRowMinHeight: 40,
                                      columns: const [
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
                                            'Voucher',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                        DataColumn(
                                          label: Text(
                                            'Description',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                        DataColumn(
                                          label: Text(
                                            'Debit',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                            ),
                                          ),
                                          numeric: true,
                                        ),
                                        DataColumn(
                                          label: Text(
                                            'Credit',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                            ),
                                          ),
                                          numeric: true,
                                        ),
                                        DataColumn(
                                          label: Text(
                                            'Balance',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                            ),
                                          ),
                                          numeric: true,
                                        ),
                                      ],
                                      rows: [
                                        // Opening Balance Row
                                        DataRow(
                                          color: WidgetStateProperty.all(theme
                                              .primaryColor
                                              .withValues(alpha: 0.05)),
                                          cells: [
                                            DataCell(Text(
                                              _formatDate(_startDate),
                                              style:
                                                  const TextStyle(fontSize: 12),
                                            )),
                                            const DataCell(Text(
                                              'Opening',
                                              style: TextStyle(fontSize: 12),
                                            )),
                                            const DataCell(Text(
                                              'Opening Balance',
                                              style: TextStyle(fontSize: 12),
                                            )),
                                            const DataCell(Text(
                                              '-',
                                              style: TextStyle(fontSize: 12),
                                            )),
                                            const DataCell(Text(
                                              '-',
                                              style: TextStyle(fontSize: 12),
                                            )),
                                            DataCell(Text(
                                              '$_currencyCode ${openingBalance.toStringAsFixed(2)}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            )),
                                          ],
                                        ),
                                        // Transaction Rows
                                        ...List.generate(_entries.length,
                                            (index) {
                                          final entry = _entries[index];
                                          final balance =
                                              _calculateRunningBalance(index);
                                          final transactions =
                                              AccountManagementService
                                                  .getTransactions();
                                          final txn = transactions
                                                  .where((t) =>
                                                      t.id ==
                                                      entry.transactionId)
                                                  .isNotEmpty
                                              ? transactions
                                                  .where((t) =>
                                                      t.id ==
                                                      entry.transactionId)
                                                  .first
                                              : null;

                                          return DataRow(
                                            cells: [
                                              DataCell(Text(
                                                _formatDate(entry.voucherDate),
                                                style: const TextStyle(
                                                    fontSize: 12),
                                              )),
                                              DataCell(Text(
                                                txn?.voucherNo ??
                                                    entry.transactionId,
                                                style: const TextStyle(
                                                    fontSize: 12),
                                              )),
                                              DataCell(Text(
                                                entry.narration ??
                                                    entry.paymentFor,
                                                style: const TextStyle(
                                                    fontSize: 12),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              )),
                                              DataCell(Text(
                                                entry.debitAmount > 0
                                                    ? '$_currencyCode ${entry.debitAmount.toStringAsFixed(2)}'
                                                    : '-',
                                                style: const TextStyle(
                                                    fontSize: 12),
                                              )),
                                              DataCell(Text(
                                                entry.creditAmount > 0
                                                    ? '$_currencyCode ${entry.creditAmount.toStringAsFixed(2)}'
                                                    : '-',
                                                style: const TextStyle(
                                                    fontSize: 12),
                                              )),
                                              DataCell(Text(
                                                '$_currencyCode ${balance.toStringAsFixed(2)}',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: balance >= 0
                                                      ? Colors.green.shade700
                                                      : Colors.red.shade700,
                                                ),
                                              )),
                                            ],
                                          );
                                        }),
                                      ],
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
