import 'package:flutter/material.dart';
import '../../services/account_management_service.dart';
import '../../services/settings_service.dart';
import '../../models/account.dart';
import '../../models/account_group.dart';
import '../../models/account_category.dart';
import 'package:point_of_sale/theme/ace.dart';

class BalanceSheetScreen extends StatefulWidget {
  const BalanceSheetScreen({super.key});

  @override
  State<BalanceSheetScreen> createState() => _BalanceSheetScreenState();
}

class _BalanceSheetScreenState extends State<BalanceSheetScreen> {
  List<Account> _accounts = [];
  List<AccountGroup> _groups = [];
  List<AccountCategory> _categories = [];
  bool _isLoading = true;
  bool _isSearching = false;
  String _currencyCode = 'USD';
  DateTime _asOfDate = DateTime.now();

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
        _groups = AccountManagementService.getAccountGroups()
            .where((g) => g.isActive)
            .toList()
          ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
        _categories = AccountManagementService.getAccountCategories()
            .where((c) => c.isActive)
            .toList()
          ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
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

  Future<void> _pickAsOfDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _asOfDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && picked != _asOfDate) {
      setState(() {
        _asOfDate = picked;
      });
    }
  }

  double _calculateAccountBalanceAsOf(Account account) {
    // Calculate balance as of the selected date - only Approved entries
    final payments =
        AccountManagementService.getPaymentsByAccountIdAndDateRange(
      account.id,
      endDate: _asOfDate,
    ).where((p) => p.approvalStatus == 'Approved').toList();

    double balance = account.openingBalance;

    // For assets: Debit increases (positive), Credit decreases (negative)
    // For liabilities and equity: Credit increases (positive), Debit decreases (negative)
    if (account.type == AccountType.asset) {
      // Assets: debit - credit
      for (final payment in payments) {
        balance += payment.debitAmount - payment.creditAmount;
      }
    } else if (account.type == AccountType.liability ||
        account.type == AccountType.equity) {
      // Liabilities & Equity: credit - debit
      for (final payment in payments) {
        balance += payment.creditAmount - payment.debitAmount;
      }
    }

    return balance;
  }

  double get _totalAssets {
    return _accounts.where((a) => a.type == AccountType.asset).fold<double>(
          0.0,
          (sum, account) => sum + _calculateAccountBalanceAsOf(account),
        );
  }

  double get _totalLiabilities {
    return _accounts.where((a) => a.type == AccountType.liability).fold<double>(
          0.0,
          (sum, account) => sum + _calculateAccountBalanceAsOf(account),
        );
  }

  double get _totalEquity {
    return _accounts.where((a) => a.type == AccountType.equity).fold<double>(
          0.0,
          (sum, account) => sum + _calculateAccountBalanceAsOf(account),
        );
  }

  double get _totalLiabilitiesAndEquity => _totalLiabilities + _totalEquity;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Column(
        children: [
          // Header with Date Filter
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
                      'Balance Sheet',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w400,
                        color: Ace.title,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Date Filter and Search Button Row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // As Of Date
                    SizedBox(
                      height: 40,
                      width: 140,
                      child: OutlinedButton(
                        onPressed: () async {
                          await _pickAsOfDate();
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
                                _asOfDate.toString().split(' ')[0],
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
                : SingleChildScrollView(
                    child: Container(
                      margin: const EdgeInsets.all(12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Assets Column
                          Expanded(
                            child: _buildAssetsTable(theme),
                          ),
                          const SizedBox(width: 12),
                          // Liabilities & Equity Column
                          Expanded(
                            child: Column(
                              children: [
                                _buildLiabilitiesTable(theme),
                                const SizedBox(height: 12),
                                _buildEquityTable(theme),
                                const SizedBox(height: 12),
                                // Total Liabilities & Equity
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    border:
                                        Border.all(color: theme.dividerColor),
                                    borderRadius: BorderRadius.circular(2),
                                    color: theme.primaryColor
                                        .withValues(alpha: 0.1),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Total Liabilities & Equity',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          color:
                                              theme.textTheme.titleLarge?.color,
                                        ),
                                      ),
                                      Text(
                                        '$_currencyCode ${_totalLiabilitiesAndEquity.toStringAsFixed(2)}',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          color: theme.primaryColor,
                                        ),
                                      ),
                                    ],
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
        ],
      ),
    );
  }

  Widget _buildAssetsTable(ThemeData theme) {
    // Get asset accounts grouped by Group and Category
    final assetGroups = _groups.where((g) {
      // Filter groups that have asset accounts
      return _accounts.any((a) =>
          a.type == AccountType.asset &&
          a.groupId == g.id &&
          _calculateAccountBalanceAsOf(a) != 0.0);
    }).toList();

    List<DataRow> rows = [];

    for (final group in assetGroups) {
      // Group Header
      rows.add(DataRow(
        color:
            WidgetStateProperty.all(theme.primaryColor.withValues(alpha: 0.15)),
        cells: [
          DataCell(Text(
            group.name.toUpperCase(),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: theme.primaryColor,
            ),
          )),
          const DataCell(Text('', style: TextStyle(fontSize: 12))),
        ],
      ));

      // Get categories for this group that have asset accounts
      final groupCategories = _categories.where((c) {
        return c.groupId == group.id &&
            _accounts.any((a) =>
                a.type == AccountType.asset &&
                a.categoryId == c.id &&
                _calculateAccountBalanceAsOf(a) != 0.0);
      }).toList();

      double groupTotal = 0.0;

      for (final category in groupCategories) {
        // Category Header
        double categoryTotal = 0.0;
        final categoryAccounts = _accounts
            .where((a) =>
                a.type == AccountType.asset &&
                a.groupId == group.id &&
                a.categoryId == category.id &&
                _calculateAccountBalanceAsOf(a) != 0.0)
            .toList();

        if (categoryAccounts.isNotEmpty) {
          rows.add(DataRow(
            color: WidgetStateProperty.all(
                theme.primaryColor.withValues(alpha: 0.08)),
            cells: [
              DataCell(Padding(
                padding: const EdgeInsets.only(left: 16.0),
                child: Text(
                  category.name,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    color: theme.textTheme.bodyLarge?.color,
                  ),
                ),
              )),
              const DataCell(Text('', style: TextStyle(fontSize: 12))),
            ],
          ));

          // Accounts in this category
          for (final account in categoryAccounts) {
            final balance = _calculateAccountBalanceAsOf(account);
            categoryTotal += balance;
            groupTotal += balance;

            rows.add(DataRow(
              cells: [
                DataCell(Padding(
                  padding: const EdgeInsets.only(left: 32.0),
                  child: Text(
                    '${account.accountNumber} - ${account.name}',
                    style: const TextStyle(fontSize: 12),
                  ),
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
            ));
          }

          // Category Total
          rows.add(DataRow(
            color: WidgetStateProperty.all(
                theme.primaryColor.withValues(alpha: 0.05)),
            cells: [
              DataCell(Padding(
                padding: const EdgeInsets.only(left: 24.0),
                child: Text(
                  'Total ${category.name}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              )),
              DataCell(Text(
                '$_currencyCode ${categoryTotal.toStringAsFixed(2)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.green.shade700,
                ),
              )),
            ],
          ));
        }
      }

      // Group Total
      if (groupTotal > 0) {
        rows.add(DataRow(
          color: WidgetStateProperty.all(
              theme.primaryColor.withValues(alpha: 0.12)),
          cells: [
            DataCell(Padding(
              padding: const EdgeInsets.only(left: 8.0),
              child: Text(
                'Total ${group.name}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            )),
            DataCell(Text(
              '$_currencyCode ${groupTotal.toStringAsFixed(2)}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.green.shade700,
              ),
            )),
          ],
        ));
      }
    }

    // Grand Total
    rows.add(DataRow(
      color: WidgetStateProperty.all(Colors.green.withValues(alpha: 0.1)),
      cells: [
        const DataCell(Text(
          'TOTAL ASSETS',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        )),
        DataCell(Text(
          '$_currencyCode ${_totalAssets.toStringAsFixed(2)}',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Colors.green.shade700,
          ),
        )),
      ],
    ));

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(2),
      ),
      child: DataTable(
        border: Ace.tableBorder(context),
        columnSpacing: 12,
        horizontalMargin: 16,
        headingRowHeight: 40,
        dataRowMinHeight: 36,
        columns: const [
          DataColumn(
            label: Text(
              'Assets',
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
        rows: rows,
      ),
    );
  }

  Widget _buildLiabilitiesTable(ThemeData theme) {
    // Get liability accounts grouped by Group and Category
    final liabilityGroups = _groups.where((g) {
      return _accounts.any((a) =>
          a.type == AccountType.liability &&
          a.groupId == g.id &&
          _calculateAccountBalanceAsOf(a) != 0.0);
    }).toList();

    List<DataRow> rows = [];

    // If no groups, use simple flat structure
    if (liabilityGroups.isEmpty) {
      final accounts = _accounts
          .where((a) => a.type == AccountType.liability)
          .where((a) => _calculateAccountBalanceAsOf(a) != 0.0)
          .toList();

      for (final account in accounts) {
        final balance = _calculateAccountBalanceAsOf(account);
        rows.add(DataRow(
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
        ));
      }
    } else {
      // Use grouped structure
      for (final group in liabilityGroups) {
        rows.add(DataRow(
          color: WidgetStateProperty.all(
              theme.primaryColor.withValues(alpha: 0.15)),
          cells: [
            DataCell(Text(
              group.name.toUpperCase(),
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: theme.primaryColor,
              ),
            )),
            const DataCell(Text('', style: TextStyle(fontSize: 12))),
          ],
        ));

        final groupCategories = _categories.where((c) {
          return c.groupId == group.id &&
              _accounts.any((a) =>
                  a.type == AccountType.liability &&
                  a.categoryId == c.id &&
                  _calculateAccountBalanceAsOf(a) != 0.0);
        }).toList();

        double groupTotal = 0.0;

        for (final category in groupCategories) {
          double categoryTotal = 0.0;
          final categoryAccounts = _accounts
              .where((a) =>
                  a.type == AccountType.liability &&
                  a.groupId == group.id &&
                  a.categoryId == category.id &&
                  _calculateAccountBalanceAsOf(a) != 0.0)
              .toList();

          if (categoryAccounts.isNotEmpty) {
            rows.add(DataRow(
              color: WidgetStateProperty.all(
                  theme.primaryColor.withValues(alpha: 0.08)),
              cells: [
                DataCell(Padding(
                  padding: const EdgeInsets.only(left: 16.0),
                  child: Text(
                    category.name,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      color: theme.textTheme.bodyLarge?.color,
                    ),
                  ),
                )),
                const DataCell(Text('', style: TextStyle(fontSize: 12))),
              ],
            ));

            for (final account in categoryAccounts) {
              final balance = _calculateAccountBalanceAsOf(account);
              categoryTotal += balance;
              groupTotal += balance;

              rows.add(DataRow(
                cells: [
                  DataCell(Padding(
                    padding: const EdgeInsets.only(left: 32.0),
                    child: Text(
                      '${account.accountNumber} - ${account.name}',
                      style: const TextStyle(fontSize: 12),
                    ),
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
              ));
            }

            rows.add(DataRow(
              color: WidgetStateProperty.all(
                  theme.primaryColor.withValues(alpha: 0.05)),
              cells: [
                DataCell(Padding(
                  padding: const EdgeInsets.only(left: 24.0),
                  child: Text(
                    'Total ${category.name}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                )),
                DataCell(Text(
                  '$_currencyCode ${categoryTotal.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.red.shade700,
                  ),
                )),
              ],
            ));
          }
        }

        if (groupTotal > 0) {
          rows.add(DataRow(
            color: WidgetStateProperty.all(
                theme.primaryColor.withValues(alpha: 0.12)),
            cells: [
              DataCell(Padding(
                padding: const EdgeInsets.only(left: 8.0),
                child: Text(
                  'Total ${group.name}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              )),
              DataCell(Text(
                '$_currencyCode ${groupTotal.toStringAsFixed(2)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.red.shade700,
                ),
              )),
            ],
          ));
        }
      }
    }

    // Grand Total
    rows.add(DataRow(
      color: WidgetStateProperty.all(Colors.red.withValues(alpha: 0.1)),
      cells: [
        const DataCell(Text(
          'TOTAL LIABILITIES',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        )),
        DataCell(Text(
          '$_currencyCode ${_totalLiabilities.toStringAsFixed(2)}',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Colors.red.shade700,
          ),
        )),
      ],
    ));

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(2),
      ),
      child: DataTable(
        border: Ace.tableBorder(context),
        columnSpacing: 12,
        horizontalMargin: 16,
        headingRowHeight: 40,
        dataRowMinHeight: 36,
        columns: const [
          DataColumn(
            label: Text(
              'Liabilities',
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
        rows: rows,
      ),
    );
  }

  Widget _buildEquityTable(ThemeData theme) {
    // Get equity accounts grouped by Group and Category
    final equityGroups = _groups.where((g) {
      return _accounts.any((a) =>
          a.type == AccountType.equity &&
          a.groupId == g.id &&
          _calculateAccountBalanceAsOf(a) != 0.0);
    }).toList();

    List<DataRow> rows = [];

    // If no groups, use simple flat structure
    if (equityGroups.isEmpty) {
      final accounts = _accounts
          .where((a) => a.type == AccountType.equity)
          .where((a) => _calculateAccountBalanceAsOf(a) != 0.0)
          .toList();

      for (final account in accounts) {
        final balance = _calculateAccountBalanceAsOf(account);
        rows.add(DataRow(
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
                color: Colors.blue.shade700,
              ),
            )),
          ],
        ));
      }
    } else {
      // Use grouped structure
      for (final group in equityGroups) {
        rows.add(DataRow(
          color: WidgetStateProperty.all(
              theme.primaryColor.withValues(alpha: 0.15)),
          cells: [
            DataCell(Text(
              group.name.toUpperCase(),
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: theme.primaryColor,
              ),
            )),
            const DataCell(Text('', style: TextStyle(fontSize: 12))),
          ],
        ));

        final groupCategories = _categories.where((c) {
          return c.groupId == group.id &&
              _accounts.any((a) =>
                  a.type == AccountType.equity &&
                  a.categoryId == c.id &&
                  _calculateAccountBalanceAsOf(a) != 0.0);
        }).toList();

        double groupTotal = 0.0;

        for (final category in groupCategories) {
          double categoryTotal = 0.0;
          final categoryAccounts = _accounts
              .where((a) =>
                  a.type == AccountType.equity &&
                  a.groupId == group.id &&
                  a.categoryId == category.id &&
                  _calculateAccountBalanceAsOf(a) != 0.0)
              .toList();

          if (categoryAccounts.isNotEmpty) {
            rows.add(DataRow(
              color: WidgetStateProperty.all(
                  theme.primaryColor.withValues(alpha: 0.08)),
              cells: [
                DataCell(Padding(
                  padding: const EdgeInsets.only(left: 16.0),
                  child: Text(
                    category.name,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      color: theme.textTheme.bodyLarge?.color,
                    ),
                  ),
                )),
                const DataCell(Text('', style: TextStyle(fontSize: 12))),
              ],
            ));

            for (final account in categoryAccounts) {
              final balance = _calculateAccountBalanceAsOf(account);
              categoryTotal += balance;
              groupTotal += balance;

              rows.add(DataRow(
                cells: [
                  DataCell(Padding(
                    padding: const EdgeInsets.only(left: 32.0),
                    child: Text(
                      '${account.accountNumber} - ${account.name}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  )),
                  DataCell(Text(
                    '$_currencyCode ${balance.toStringAsFixed(2)}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Colors.blue.shade700,
                    ),
                  )),
                ],
              ));
            }

            rows.add(DataRow(
              color: WidgetStateProperty.all(
                  theme.primaryColor.withValues(alpha: 0.05)),
              cells: [
                DataCell(Padding(
                  padding: const EdgeInsets.only(left: 24.0),
                  child: Text(
                    'Total ${category.name}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                )),
                DataCell(Text(
                  '$_currencyCode ${categoryTotal.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.blue.shade700,
                  ),
                )),
              ],
            ));
          }
        }

        if (groupTotal > 0) {
          rows.add(DataRow(
            color: WidgetStateProperty.all(
                theme.primaryColor.withValues(alpha: 0.12)),
            cells: [
              DataCell(Padding(
                padding: const EdgeInsets.only(left: 8.0),
                child: Text(
                  'Total ${group.name}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              )),
              DataCell(Text(
                '$_currencyCode ${groupTotal.toStringAsFixed(2)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.blue.shade700,
                ),
              )),
            ],
          ));
        }
      }
    }

    // Grand Total
    rows.add(DataRow(
      color: WidgetStateProperty.all(Colors.blue.withValues(alpha: 0.1)),
      cells: [
        const DataCell(Text(
          'TOTAL EQUITY',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        )),
        DataCell(Text(
          '$_currencyCode ${_totalEquity.toStringAsFixed(2)}',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Colors.blue.shade700,
          ),
        )),
      ],
    ));

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(2),
      ),
      child: DataTable(
        border: Ace.tableBorder(context),
        columnSpacing: 12,
        horizontalMargin: 16,
        headingRowHeight: 40,
        dataRowMinHeight: 36,
        columns: const [
          DataColumn(
            label: Text(
              'Equity',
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
        rows: rows,
      ),
    );
  }
}
