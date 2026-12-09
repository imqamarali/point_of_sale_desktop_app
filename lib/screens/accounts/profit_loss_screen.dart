import 'package:flutter/material.dart';
import '../../services/account_management_service.dart';
import '../../services/settings_service.dart';
import '../../models/account.dart';
import 'package:point_of_sale/theme/ace.dart';

class ProfitLossScreen extends StatefulWidget {
  const ProfitLossScreen({super.key});

  @override
  State<ProfitLossScreen> createState() => _ProfitLossScreenState();
}

class _ProfitLossScreenState extends State<ProfitLossScreen> {
  List<Account> _accounts = [];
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
      lastDate: DateTime(2100),
    );
    if (picked != null && picked != _endDate) {
      setState(() {
        _endDate = picked;
      });
    }
  }

  double _calculateAccountBalanceInRange(Account account) {
    // Get opening balance (before start date) - only Approved entries
    final openingPayments =
        AccountManagementService.getPaymentsByAccountIdAndDateRange(
      account.id,
      endDate: _startDate.subtract(const Duration(days: 1)),
    ).where((p) => p.approvalStatus == 'Approved').toList();

    // Get payments within date range - only Approved entries
    final payments =
        AccountManagementService.getPaymentsByAccountIdAndDateRange(
      account.id,
      startDate: _startDate,
      endDate: _endDate,
    ).where((p) => p.approvalStatus == 'Approved').toList();

    double balance = 0.0;

    // For income accounts: Credit increases (positive), Debit decreases (negative)
    // For expense accounts: Debit increases (positive), Credit decreases (negative)
    if (account.type == AccountType.income) {
      // Income: credit - debit
      for (final payment in openingPayments) {
        balance += payment.creditAmount - payment.debitAmount;
      }
      for (final payment in payments) {
        balance += payment.creditAmount - payment.debitAmount;
      }
    } else if (account.type == AccountType.expense) {
      // Expense: debit - credit
      for (final payment in openingPayments) {
        balance += payment.debitAmount - payment.creditAmount;
      }
      for (final payment in payments) {
        balance += payment.debitAmount - payment.creditAmount;
      }
    }

    return balance;
  }

  double get _totalRevenue {
    return _accounts.where((a) => a.type == AccountType.income).fold<double>(
          0.0,
          (sum, account) => sum + _calculateAccountBalanceInRange(account),
        );
  }

  double get _totalExpenses {
    return _accounts.where((a) => a.type == AccountType.expense).fold<double>(
          0.0,
          (sum, account) => sum + _calculateAccountBalanceInRange(account),
        );
  }

  double get _netProfit => _totalRevenue - _totalExpenses;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Column(
        children: [
          // Header with Date Filters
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
                      'Profit & Loss Statement',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w400,
                        color: Ace.title,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Date Filters Row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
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
                    const Spacer(),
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
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final revenueAccounts = _accounts
                          .where((a) => a.type == AccountType.income)
                          .toList();
                      final expenseAccounts = _accounts
                          .where((a) => a.type == AccountType.expense)
                          .toList();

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
                                    'Account',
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
                                  numeric: true,
                                ),
                              ],
                              rows: [
                                // Revenue Header
                                DataRow(
                                  color: WidgetStateProperty.all(
                                      Colors.green.withValues(alpha: 0.1)),
                                  cells: [
                                    DataCell(Text(
                                      'REVENUE',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                        color: Colors.green.shade700,
                                      ),
                                    )),
                                    const DataCell(Text(
                                      '',
                                      style: TextStyle(fontSize: 12),
                                    )),
                                  ],
                                ),
                                // Revenue Accounts
                                ...revenueAccounts.where((account) {
                                  final balance =
                                      _calculateAccountBalanceInRange(account);
                                  return balance != 0.0;
                                }).map((account) {
                                  final balance =
                                      _calculateAccountBalanceInRange(account);
                                  return DataRow(
                                    cells: [
                                      DataCell(Text(
                                        '${account.accountNumber} - ${account.name}',
                                        style: const TextStyle(fontSize: 12),
                                      )),
                                      DataCell(Text(
                                        '$_currencyCode ${balance.toStringAsFixed(2)}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: Colors.green.shade700,
                                        ),
                                      )),
                                    ],
                                  );
                                }),
                                // Revenue Total
                                DataRow(
                                  color: WidgetStateProperty.all(
                                      Colors.green.withValues(alpha: 0.1)),
                                  cells: [
                                    const DataCell(Text(
                                      'Total Revenue',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    )),
                                    DataCell(Text(
                                      '$_currencyCode ${_totalRevenue.toStringAsFixed(2)}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.green.shade700,
                                      ),
                                    )),
                                  ],
                                ),
                                // Expenses Header
                                DataRow(
                                  color: WidgetStateProperty.all(
                                      Colors.red.withValues(alpha: 0.1)),
                                  cells: [
                                    DataCell(Text(
                                      'EXPENSES',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                        color: Colors.red.shade700,
                                      ),
                                    )),
                                    const DataCell(Text(
                                      '',
                                      style: TextStyle(fontSize: 12),
                                    )),
                                  ],
                                ),
                                // Expense Accounts
                                ...expenseAccounts.where((account) {
                                  final balance =
                                      _calculateAccountBalanceInRange(account);
                                  return balance != 0.0;
                                }).map((account) {
                                  final balance =
                                      _calculateAccountBalanceInRange(account);
                                  return DataRow(
                                    cells: [
                                      DataCell(Text(
                                        '${account.accountNumber} - ${account.name}',
                                        style: const TextStyle(fontSize: 12),
                                      )),
                                      DataCell(Text(
                                        '$_currencyCode ${balance.toStringAsFixed(2)}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: Colors.red.shade700,
                                        ),
                                      )),
                                    ],
                                  );
                                }),
                                // Expenses Total
                                DataRow(
                                  color: WidgetStateProperty.all(
                                      Colors.red.withValues(alpha: 0.1)),
                                  cells: [
                                    const DataCell(Text(
                                      'Total Expenses',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    )),
                                    DataCell(Text(
                                      '$_currencyCode ${_totalExpenses.toStringAsFixed(2)}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.red.shade700,
                                      ),
                                    )),
                                  ],
                                ),
                                // Net Profit/Loss
                                DataRow(
                                  color: WidgetStateProperty.all(
                                      (_netProfit >= 0
                                              ? Colors.green
                                              : Colors.red)
                                          .withValues(alpha: 0.2)),
                                  cells: [
                                    const DataCell(Text(
                                      'Net Profit / Loss',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    )),
                                    DataCell(Text(
                                      '$_currencyCode ${_netProfit.abs().toStringAsFixed(2)}',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: _netProfit >= 0
                                            ? Colors.green.shade700
                                            : Colors.red.shade700,
                                      ),
                                    )),
                                  ],
                                ),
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
