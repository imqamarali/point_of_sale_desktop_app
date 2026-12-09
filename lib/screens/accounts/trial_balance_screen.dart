import 'package:flutter/material.dart';
import '../../services/account_management_service.dart';
import '../../services/settings_service.dart';
import '../../models/account.dart';
import 'package:point_of_sale/theme/ace.dart';

class TrialBalanceScreen extends StatefulWidget {
  const TrialBalanceScreen({super.key});

  @override
  State<TrialBalanceScreen> createState() => _TrialBalanceScreenState();
}

class _TrialBalanceScreenState extends State<TrialBalanceScreen> {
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

  List<Map<String, dynamic>> get _trialBalanceData {
    final data = <Map<String, dynamic>>[];
    double totalOpeningDebit = 0.0;
    double totalOpeningCredit = 0.0;
    double totalCurrentDebit = 0.0;
    double totalCurrentCredit = 0.0;
    double totalClosingDebit = 0.0;
    double totalClosingCredit = 0.0;

    for (final account in _accounts) {
      // Calculate opening balance (before start date) - only Approved entries
      final openingPayments =
          AccountManagementService.getPaymentsByAccountIdAndDateRange(
        account.id,
        endDate: _startDate.subtract(const Duration(days: 1)),
      ).where((p) => p.approvalStatus == 'Approved').toList();
      double openingBalance = account.openingBalance;
      for (final payment in openingPayments) {
        // For asset and expense accounts: debits increase, credits decrease
        // For liability, equity, and income accounts: credits increase, debits decrease
        if (account.type == AccountType.asset ||
            account.type == AccountType.expense) {
          openingBalance += payment.debitAmount - payment.creditAmount;
        } else {
          // Reverse for liability/equity/income accounts
          openingBalance += payment.creditAmount - payment.debitAmount;
        }
      }

      // Calculate current period transactions (within date range) - only Approved entries
      final currentPayments =
          AccountManagementService.getPaymentsByAccountIdAndDateRange(
        account.id,
        startDate: _startDate,
        endDate: _endDate,
      ).where((p) => p.approvalStatus == 'Approved').toList();
      double currentBalance = 0.0;
      for (final payment in currentPayments) {
        // For asset and expense accounts: debits increase, credits decrease
        // For liability, equity, and income accounts: credits increase, debits decrease
        if (account.type == AccountType.asset ||
            account.type == AccountType.expense) {
          currentBalance += payment.debitAmount - payment.creditAmount;
        } else {
          // Reverse for liability/equity/income accounts
          currentBalance += payment.creditAmount - payment.debitAmount;
        }
      }

      // Calculate closing balance (opening + current)
      double closingBalance = openingBalance + currentBalance;

      // Convert balances to debit/credit based on account type
      double openingDebit = 0.0;
      double openingCredit = 0.0;
      double currentDebit = 0.0;
      double currentCredit = 0.0;
      double closingDebit = 0.0;
      double closingCredit = 0.0;

      // For asset and expense accounts: positive balance = debit, negative = credit
      // For liability, equity, and income accounts: positive balance = credit, negative = debit
      if (account.type == AccountType.asset ||
          account.type == AccountType.expense) {
        if (openingBalance >= 0) {
          openingDebit = openingBalance;
        } else {
          openingCredit = openingBalance.abs();
        }
        if (currentBalance >= 0) {
          currentDebit = currentBalance;
        } else {
          currentCredit = currentBalance.abs();
        }
        if (closingBalance >= 0) {
          closingDebit = closingBalance;
        } else {
          closingCredit = closingBalance.abs();
        }
      } else {
        if (openingBalance >= 0) {
          openingCredit = openingBalance;
        } else {
          openingDebit = openingBalance.abs();
        }
        if (currentBalance >= 0) {
          currentCredit = currentBalance;
        } else {
          currentDebit = currentBalance.abs();
        }
        if (closingBalance >= 0) {
          closingCredit = closingBalance;
        } else {
          closingDebit = closingBalance.abs();
        }
      }

      // Display all accounts (including zero balance accounts)

      // Calculate net balance (closing debit - closing credit, or credit - debit for liability/equity/income)
      double balance = closingDebit - closingCredit;
      if (account.type == AccountType.liability ||
          account.type == AccountType.equity ||
          account.type == AccountType.income) {
        balance = closingCredit - closingDebit;
      }

      totalOpeningDebit += openingDebit;
      totalOpeningCredit += openingCredit;
      totalCurrentDebit += currentDebit;
      totalCurrentCredit += currentCredit;
      totalClosingDebit += closingDebit;
      totalClosingCredit += closingCredit;

      data.add({
        'account': '${account.accountNumber} - ${account.name}',
        'openingDebit': openingDebit,
        'openingCredit': openingCredit,
        'currentDebit': currentDebit,
        'currentCredit': currentCredit,
        'closingDebit': closingDebit,
        'closingCredit': closingCredit,
        'balance': balance,
      });
    }

    // Calculate total balance
    final totalBalanceCalc = totalClosingDebit - totalClosingCredit;

    // Always add totals row, even if no accounts
    data.add({
      'account': 'TOTAL',
      'openingDebit': totalOpeningDebit,
      'openingCredit': totalOpeningCredit,
      'currentDebit': totalCurrentDebit,
      'currentCredit': totalCurrentCredit,
      'closingDebit': totalClosingDebit,
      'closingCredit': totalClosingCredit,
      'balance': totalBalanceCalc,
      'isTotal': true,
    });

    return data;
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = _trialBalanceData;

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
                      'Trial Balance',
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
                            child: Semantics(
                              label: 'Trial Balance Table',
                              excludeSemantics: false,
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minWidth: constraints.maxWidth > 0
                                      ? constraints.maxWidth - 48
                                      : 800,
                                ),
                                child: Table(
                                  border: TableBorder.all(
                                    color: theme.dividerColor,
                                    width: 1,
                                  ),
                                  columnWidths: const {
                                    0: FlexColumnWidth(2.5),
                                    1: FlexColumnWidth(1.1),
                                    2: FlexColumnWidth(1.1),
                                    3: FlexColumnWidth(1.1),
                                    4: FlexColumnWidth(1.1),
                                    5: FlexColumnWidth(1.1),
                                    6: FlexColumnWidth(1.1),
                                    7: FlexColumnWidth(1.2),
                                  },
                                  children: [
                                    // Header Row 1: Main headers with visual column grouping
                                    TableRow(
                                      decoration: BoxDecoration(
                                        color: theme.primaryColor
                                            .withValues(alpha: 0.1),
                                      ),
                                      children: [
                                        TableCell(
                                          verticalAlignment:
                                              TableCellVerticalAlignment.middle,
                                          child: Padding(
                                            padding: const EdgeInsets.all(12),
                                            child: Text(
                                              'Account',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 14,
                                                color: theme.textTheme
                                                    .titleLarge?.color,
                                              ),
                                              textAlign: TextAlign.left,
                                            ),
                                          ),
                                        ),
                                        TableCell(
                                          verticalAlignment:
                                              TableCellVerticalAlignment.middle,
                                          child: Container(
                                            decoration: BoxDecoration(
                                              border: Border(
                                                right: BorderSide(
                                                  color: theme.dividerColor,
                                                  width: 1,
                                                ),
                                              ),
                                            ),
                                            child: Padding(
                                              padding: const EdgeInsets.all(12),
                                              child: Text(
                                                'Opening',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 13,
                                                  color: theme.textTheme
                                                      .titleLarge?.color,
                                                ),
                                                textAlign: TextAlign.center,
                                              ),
                                            ),
                                          ),
                                        ),
                                        TableCell(
                                          verticalAlignment:
                                              TableCellVerticalAlignment.middle,
                                          child: ExcludeSemantics(
                                            child: Container(
                                              decoration: BoxDecoration(
                                                border: Border(
                                                  right: BorderSide(
                                                    color: theme.dividerColor,
                                                    width: 2,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        TableCell(
                                          verticalAlignment:
                                              TableCellVerticalAlignment.middle,
                                          child: Container(
                                            decoration: BoxDecoration(
                                              border: Border(
                                                right: BorderSide(
                                                  color: theme.dividerColor,
                                                  width: 1,
                                                ),
                                              ),
                                            ),
                                            child: Padding(
                                              padding: const EdgeInsets.all(12),
                                              child: Text(
                                                'Current',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 13,
                                                  color: theme.textTheme
                                                      .titleLarge?.color,
                                                ),
                                                textAlign: TextAlign.center,
                                              ),
                                            ),
                                          ),
                                        ),
                                        TableCell(
                                          verticalAlignment:
                                              TableCellVerticalAlignment.middle,
                                          child: Container(
                                            decoration: BoxDecoration(
                                              border: Border(
                                                right: BorderSide(
                                                  color: theme.dividerColor,
                                                  width: 2,
                                                ),
                                              ),
                                            ),
                                            child: ExcludeSemantics(
                                              child: Container(),
                                            ),
                                          ),
                                        ),
                                        TableCell(
                                          verticalAlignment:
                                              TableCellVerticalAlignment.middle,
                                          child: Container(
                                            decoration: BoxDecoration(
                                              border: Border(
                                                right: BorderSide(
                                                  color: theme.dividerColor,
                                                  width: 1,
                                                ),
                                              ),
                                            ),
                                            child: Padding(
                                              padding: const EdgeInsets.all(12),
                                              child: Text(
                                                'Closing',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 13,
                                                  color: theme.textTheme
                                                      .titleLarge?.color,
                                                ),
                                                textAlign: TextAlign.center,
                                              ),
                                            ),
                                          ),
                                        ),
                                        TableCell(
                                          verticalAlignment:
                                              TableCellVerticalAlignment.middle,
                                          child: Container(
                                            decoration: BoxDecoration(
                                              border: Border(
                                                right: BorderSide(
                                                  color: theme.dividerColor,
                                                  width: 2,
                                                ),
                                              ),
                                            ),
                                            child: ExcludeSemantics(
                                              child: Container(),
                                            ),
                                          ),
                                        ),
                                        TableCell(
                                          verticalAlignment:
                                              TableCellVerticalAlignment.middle,
                                          child: Padding(
                                            padding: const EdgeInsets.all(12),
                                            child: Text(
                                              'Balance',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 13,
                                                color: theme.textTheme
                                                    .titleLarge?.color,
                                              ),
                                              textAlign: TextAlign.center,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    // Header Row 2: Debit/Credit sub-headers
                                    TableRow(
                                      decoration: BoxDecoration(
                                        color: theme.primaryColor
                                            .withValues(alpha: 0.05),
                                      ),
                                      children: [
                                        TableCell(
                                          child: ExcludeSemantics(
                                            child: Container(),
                                          ),
                                        ),
                                        TableCell(
                                          child: Container(
                                            decoration: BoxDecoration(
                                              border: Border(
                                                right: BorderSide(
                                                  color: theme.dividerColor,
                                                  width: 1,
                                                ),
                                              ),
                                            ),
                                            child: Padding(
                                              padding: const EdgeInsets.all(10),
                                              child: Text(
                                                'Debit',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 12,
                                                  color: theme.textTheme
                                                      .bodyLarge?.color,
                                                ),
                                                textAlign: TextAlign.right,
                                              ),
                                            ),
                                          ),
                                        ),
                                        TableCell(
                                          child: Container(
                                            decoration: BoxDecoration(
                                              border: Border(
                                                right: BorderSide(
                                                  color: theme.dividerColor,
                                                  width: 2,
                                                ),
                                              ),
                                            ),
                                            child: Padding(
                                              padding: const EdgeInsets.all(10),
                                              child: Text(
                                                'Credit',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 12,
                                                  color: theme.textTheme
                                                      .bodyLarge?.color,
                                                ),
                                                textAlign: TextAlign.right,
                                              ),
                                            ),
                                          ),
                                        ),
                                        TableCell(
                                          child: Container(
                                            decoration: BoxDecoration(
                                              border: Border(
                                                right: BorderSide(
                                                  color: theme.dividerColor,
                                                  width: 1,
                                                ),
                                              ),
                                            ),
                                            child: Padding(
                                              padding: const EdgeInsets.all(10),
                                              child: Text(
                                                'Debit',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 12,
                                                  color: theme.textTheme
                                                      .bodyLarge?.color,
                                                ),
                                                textAlign: TextAlign.right,
                                              ),
                                            ),
                                          ),
                                        ),
                                        TableCell(
                                          child: Container(
                                            decoration: BoxDecoration(
                                              border: Border(
                                                right: BorderSide(
                                                  color: theme.dividerColor,
                                                  width: 2,
                                                ),
                                              ),
                                            ),
                                            child: Padding(
                                              padding: const EdgeInsets.all(10),
                                              child: Text(
                                                'Credit',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 12,
                                                  color: theme.textTheme
                                                      .bodyLarge?.color,
                                                ),
                                                textAlign: TextAlign.right,
                                              ),
                                            ),
                                          ),
                                        ),
                                        TableCell(
                                          child: Container(
                                            decoration: BoxDecoration(
                                              border: Border(
                                                right: BorderSide(
                                                  color: theme.dividerColor,
                                                  width: 1,
                                                ),
                                              ),
                                            ),
                                            child: Padding(
                                              padding: const EdgeInsets.all(10),
                                              child: Text(
                                                'Debit',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 12,
                                                  color: theme.textTheme
                                                      .bodyLarge?.color,
                                                ),
                                                textAlign: TextAlign.right,
                                              ),
                                            ),
                                          ),
                                        ),
                                        TableCell(
                                          child: Container(
                                            decoration: BoxDecoration(
                                              border: Border(
                                                right: BorderSide(
                                                  color: theme.dividerColor,
                                                  width: 2,
                                                ),
                                              ),
                                            ),
                                            child: Padding(
                                              padding: const EdgeInsets.all(10),
                                              child: Text(
                                                'Credit',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 12,
                                                  color: theme.textTheme
                                                      .bodyLarge?.color,
                                                ),
                                                textAlign: TextAlign.right,
                                              ),
                                            ),
                                          ),
                                        ),
                                        TableCell(
                                          child: Padding(
                                            padding: const EdgeInsets.all(10),
                                            child: Text(
                                              'Net Balance',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 12,
                                                color: theme
                                                    .textTheme.bodyLarge?.color,
                                              ),
                                              textAlign: TextAlign.right,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    // Data Rows
                                    ...data.map((row) {
                                      final isTotal = row['isTotal'] == true;
                                      return TableRow(
                                        decoration: isTotal
                                            ? BoxDecoration(
                                                color: theme.primaryColor
                                                    .withValues(alpha: 0.1),
                                              )
                                            : null,
                                        children: [
                                          TableCell(
                                            verticalAlignment:
                                                TableCellVerticalAlignment
                                                    .middle,
                                            child: Padding(
                                              padding: const EdgeInsets.all(12),
                                              child: Text(
                                                row['account'] as String,
                                                style: TextStyle(
                                                  fontWeight: isTotal
                                                      ? FontWeight.w700
                                                      : FontWeight.normal,
                                                  fontSize: 12,
                                                  color: theme.textTheme
                                                      .bodyLarge?.color,
                                                ),
                                              ),
                                            ),
                                          ),
                                          TableCell(
                                            verticalAlignment:
                                                TableCellVerticalAlignment
                                                    .middle,
                                            child: Container(
                                              decoration: BoxDecoration(
                                                border: Border(
                                                  right: BorderSide(
                                                    color: theme.dividerColor,
                                                    width: 1,
                                                  ),
                                                ),
                                              ),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.all(10),
                                                child: Text(
                                                  '$_currencyCode ${(row['openingDebit'] as double).toStringAsFixed(2)}',
                                                  style: TextStyle(
                                                    fontWeight: isTotal
                                                        ? FontWeight.w700
                                                        : FontWeight.normal,
                                                    fontSize: 12,
                                                    color: theme.textTheme
                                                        .bodyLarge?.color,
                                                  ),
                                                  textAlign: TextAlign.right,
                                                ),
                                              ),
                                            ),
                                          ),
                                          TableCell(
                                            verticalAlignment:
                                                TableCellVerticalAlignment
                                                    .middle,
                                            child: Container(
                                              decoration: BoxDecoration(
                                                border: Border(
                                                  right: BorderSide(
                                                    color: theme.dividerColor,
                                                    width: 2,
                                                  ),
                                                ),
                                              ),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.all(10),
                                                child: Text(
                                                  '$_currencyCode ${(row['openingCredit'] as double).toStringAsFixed(2)}',
                                                  style: TextStyle(
                                                    fontWeight: isTotal
                                                        ? FontWeight.w700
                                                        : FontWeight.normal,
                                                    fontSize: 12,
                                                    color: theme.textTheme
                                                        .bodyLarge?.color,
                                                  ),
                                                  textAlign: TextAlign.right,
                                                ),
                                              ),
                                            ),
                                          ),
                                          TableCell(
                                            verticalAlignment:
                                                TableCellVerticalAlignment
                                                    .middle,
                                            child: Container(
                                              decoration: BoxDecoration(
                                                border: Border(
                                                  right: BorderSide(
                                                    color: theme.dividerColor,
                                                    width: 1,
                                                  ),
                                                ),
                                              ),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.all(10),
                                                child: Text(
                                                  '$_currencyCode ${(row['currentDebit'] as double).toStringAsFixed(2)}',
                                                  style: TextStyle(
                                                    fontWeight: isTotal
                                                        ? FontWeight.w700
                                                        : FontWeight.normal,
                                                    fontSize: 12,
                                                    color: theme.textTheme
                                                        .bodyLarge?.color,
                                                  ),
                                                  textAlign: TextAlign.right,
                                                ),
                                              ),
                                            ),
                                          ),
                                          TableCell(
                                            verticalAlignment:
                                                TableCellVerticalAlignment
                                                    .middle,
                                            child: Container(
                                              decoration: BoxDecoration(
                                                border: Border(
                                                  right: BorderSide(
                                                    color: theme.dividerColor,
                                                    width: 2,
                                                  ),
                                                ),
                                              ),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.all(10),
                                                child: Text(
                                                  '$_currencyCode ${(row['currentCredit'] as double).toStringAsFixed(2)}',
                                                  style: TextStyle(
                                                    fontWeight: isTotal
                                                        ? FontWeight.w700
                                                        : FontWeight.normal,
                                                    fontSize: 12,
                                                    color: theme.textTheme
                                                        .bodyLarge?.color,
                                                  ),
                                                  textAlign: TextAlign.right,
                                                ),
                                              ),
                                            ),
                                          ),
                                          TableCell(
                                            verticalAlignment:
                                                TableCellVerticalAlignment
                                                    .middle,
                                            child: Container(
                                              decoration: BoxDecoration(
                                                border: Border(
                                                  right: BorderSide(
                                                    color: theme.dividerColor,
                                                    width: 1,
                                                  ),
                                                ),
                                              ),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.all(10),
                                                child: Text(
                                                  '$_currencyCode ${(row['closingDebit'] as double).toStringAsFixed(2)}',
                                                  style: TextStyle(
                                                    fontWeight: isTotal
                                                        ? FontWeight.w700
                                                        : FontWeight.normal,
                                                    fontSize: 12,
                                                    color: theme.textTheme
                                                        .bodyLarge?.color,
                                                  ),
                                                  textAlign: TextAlign.right,
                                                ),
                                              ),
                                            ),
                                          ),
                                          TableCell(
                                            verticalAlignment:
                                                TableCellVerticalAlignment
                                                    .middle,
                                            child: Container(
                                              decoration: BoxDecoration(
                                                border: Border(
                                                  right: BorderSide(
                                                    color: theme.dividerColor,
                                                    width: 2,
                                                  ),
                                                ),
                                              ),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.all(10),
                                                child: Text(
                                                  '$_currencyCode ${(row['closingCredit'] as double).toStringAsFixed(2)}',
                                                  style: TextStyle(
                                                    fontWeight: isTotal
                                                        ? FontWeight.w700
                                                        : FontWeight.normal,
                                                    fontSize: 12,
                                                    color: theme.textTheme
                                                        .bodyLarge?.color,
                                                  ),
                                                  textAlign: TextAlign.right,
                                                ),
                                              ),
                                            ),
                                          ),
                                          TableCell(
                                            verticalAlignment:
                                                TableCellVerticalAlignment
                                                    .middle,
                                            child: Padding(
                                              padding: const EdgeInsets.all(10),
                                              child: Text(
                                                '$_currencyCode ${((row['balance'] as double?) ?? 0.0).toStringAsFixed(2)}',
                                                style: TextStyle(
                                                  fontWeight: isTotal
                                                      ? FontWeight.w700
                                                      : FontWeight.w500,
                                                  fontSize: 12,
                                                  color: ((row['balance']
                                                                  as double?) ??
                                                              0.0) >=
                                                          0
                                                      ? Colors.green.shade700
                                                      : Colors.red.shade700,
                                                ),
                                                textAlign: TextAlign.right,
                                              ),
                                            ),
                                          ),
                                        ],
                                      );
                                    }),
                                  ],
                                ),
                              ),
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
