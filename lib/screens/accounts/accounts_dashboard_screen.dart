import 'dart:async';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../services/account_management_service.dart';
import '../../services/settings_service.dart';
import '../../models/account.dart';
import '../../models/accounting_transaction.dart';
import '../../widgets/shimmer_loading.dart';
import 'package:point_of_sale/widgets/ace_widgets.dart';
import 'package:point_of_sale/theme/ace.dart';

class AccountsDashboardScreen extends StatefulWidget {
  const AccountsDashboardScreen({super.key});

  @override
  State<AccountsDashboardScreen> createState() =>
      _AccountsDashboardScreenState();
}

class _AccountsDashboardScreenState extends State<AccountsDashboardScreen> {
  Timer? _updateTimer;
  String _currencySymbol = '\$';
  bool _isLoading = true;
  bool _isFirstLoad = true;

  // Metrics
  double _todayTransactions = 0.0;
  double _weekTransactions = 0.0;
  int _todayCount = 0;
  int _weekCount = 0;
  double _totalDebits = 0.0;
  double _totalCredits = 0.0;
  double _growthRate = 0.0;

  // Chart data
  List<FlSpot> _dailyTransactionSpots = [];
  List<FlSpot> _hourlyTransactionSpots = [];
  Map<String, double> _accountTypeData = {}; // Account type -> total
  List<Map<String, dynamic>> _topAccounts = [];
  List<AccountingTransaction> _recentTransactions = [];

  // AI Insights
  String _aiInsight = '';
  String _prediction = '';
  String _recommendation = '';
  String _companyStatusTagline = '';
  double _profitLoss = 0.0;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
    // Update every 5 seconds for real-time feel
    _updateTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _loadDashboardData();
    });
  }

  @override
  void dispose() {
    _updateTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadDashboardData() async {
    if (!mounted) return;
    // Only show loading/shimmer on first load (navigation), not on timer refreshes
    if (_isFirstLoad) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      await SettingsService.initializeSystemConfiguration();
      // Refresh data from files to get latest data
      await AccountManagementService.refreshFromFiles();

      if (!mounted) return;

      // Get currency from system configuration
      final currencySym = SettingsService.getCurrencySymbol();

      final accounts = AccountManagementService.getAccounts();
      final transactions = AccountManagementService.getTransactions();
      final payments = AccountManagementService.getPaymentEntries();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final weekStart = today.subtract(Duration(days: now.weekday - 1));
      final monthStart = DateTime(now.year, now.month, 1);

      // Calculate metrics
      double todayTotal = 0.0;
      double weekTotal = 0.0;
      double monthTotal = 0.0;
      int todayCnt = 0;
      int weekCnt = 0;
      double totalDebits = 0.0;
      double totalCredits = 0.0;
      Map<String, double> accountTypeTotals = {};
      Map<int, double> hourlyTransactions = {};
      Map<DateTime, double> dailyTransactions = {};

      // Helper function to check if date is same or after (normalized to day level)
      bool isSameOrAfter(DateTime date1, DateTime date2) {
        final d1 = DateTime(date1.year, date1.month, date1.day);
        final d2 = DateTime(date2.year, date2.month, date2.day);
        return d1.isAfter(d2) ||
            (d1.year == d2.year && d1.month == d2.month && d1.day == d2.day);
      }

      // Process transactions
      for (var transaction in transactions) {
        final transactionDateTime = transaction.voucherDate;
        final transactionDate = DateTime(
          transactionDateTime.year,
          transactionDateTime.month,
          transactionDateTime.day,
        );

        // Today
        if (transactionDate.year == today.year &&
            transactionDate.month == today.month &&
            transactionDate.day == today.day) {
          todayTotal += transaction.amount;
          todayCnt++;
        }

        // Week
        if (isSameOrAfter(transactionDate, weekStart)) {
          weekTotal += transaction.amount;
          weekCnt++;
        }

        // Month
        if (isSameOrAfter(transactionDate, monthStart)) {
          monthTotal += transaction.amount;
        }

        // Hourly transactions (last 24 hours)
        if (transactionDateTime
            .isAfter(now.subtract(const Duration(hours: 24)))) {
          final hour = transactionDateTime.hour;
          hourlyTransactions[hour] =
              (hourlyTransactions[hour] ?? 0.0) + transaction.amount;
        }

        // Daily transactions (last 7 days)
        final sevenDaysAgo = today.subtract(const Duration(days: 7));
        if (isSameOrAfter(transactionDate, sevenDaysAgo)) {
          dailyTransactions[transactionDate] =
              (dailyTransactions[transactionDate] ?? 0.0) + transaction.amount;
        }
      }

      // Process payments for debit/credit totals and account types
      for (var payment in payments) {
        totalDebits += payment.debitAmount;
        totalCredits += payment.creditAmount;
      }

      // Analyze accounts by type
      for (var account in accounts) {
        if (!account.isActive) continue;
        final payments =
            AccountManagementService.getPaymentsByAccountId(account.id);
        double accountTotal = 0.0;
        for (var payment in payments) {
          accountTotal += payment.debitAmount + payment.creditAmount;
        }
        if (accountTotal > 0) {
          final typeName = account.type.toString().split('.').last;
          accountTypeTotals[typeName] =
              (accountTypeTotals[typeName] ?? 0.0) + accountTotal;
        }
      }

      // Calculate account balances
      final accountBalances = <Map<String, dynamic>>[];
      double totalIncome = 0.0;
      double totalExpenses = 0.0;

      for (var account in accounts) {
        if (!account.isActive) continue;
        final balance =
            AccountManagementService.calculateAccountBalance(account.id);

        accountBalances.add({
          'name': account.name,
          'balance': balance,
          'type': account.type.toString().split('.').last,
        });

        // Calculate profit/loss from income and expense accounts
        if (account.type == AccountType.income) {
          final accountPayments =
              AccountManagementService.getPaymentsByAccountId(account.id);
          for (var payment in accountPayments) {
            totalIncome += payment.creditAmount - payment.debitAmount;
          }
        } else if (account.type == AccountType.expense) {
          final accountPayments =
              AccountManagementService.getPaymentsByAccountId(account.id);
          for (var payment in accountPayments) {
            totalExpenses += payment.debitAmount - payment.creditAmount;
          }
        }
      }

      // Calculate profit/loss
      final profitLoss = totalIncome - totalExpenses;

      // Generate company status tagline
      String companyStatus = '';
      if (profitLoss > 0) {
        if (profitLoss > monthTotal * 0.3) {
          companyStatus = '🎉 Excellent Performance - Strong Profitability';
        } else if (profitLoss > monthTotal * 0.15) {
          companyStatus = '📈 Good Financial Health - Profitable Operations';
        } else {
          companyStatus = '✅ Profitable - Growing Steadily';
        }
      } else if (profitLoss < 0) {
        if (profitLoss.abs() > monthTotal * 0.3) {
          companyStatus = '⚠️ Critical - Operating at Loss';
        } else if (profitLoss.abs() > monthTotal * 0.15) {
          companyStatus = '🔻 Concerning - Negative Profit Margin';
        } else {
          companyStatus = '📉 Loss Period - Needs Attention';
        }
      } else {
        companyStatus = '➖ Break Even - Monitor Closely';
      }

      // Top accounts by balance
      accountBalances.sort((a, b) => (b['balance'] as double)
          .abs()
          .compareTo((a['balance'] as double).abs()));
      final top5 = accountBalances.take(5).toList();

      // Recent transactions
      final recent = transactions.toList()
        ..sort((a, b) => b.voucherDate.compareTo(a.voucherDate));
      final recent5 = recent.take(5).toList();

      // Build chart data
      final dailySpots = <FlSpot>[];
      for (int i = 6; i >= 0; i--) {
        final date = today.subtract(Duration(days: i));
        final amount = dailyTransactions[date] ?? 0.0;
        dailySpots.add(FlSpot((6 - i).toDouble(), amount));
      }

      final hourlySpots = <FlSpot>[];
      for (int i = 0; i < 24; i++) {
        final amount = hourlyTransactions[i] ?? 0.0;
        hourlySpots.add(FlSpot(i.toDouble(), amount));
      }

      // Calculate growth rate
      final lastWeekStart = weekStart.subtract(const Duration(days: 7));
      double lastWeekTotal = 0.0;
      for (var transaction in transactions) {
        final transactionDate = DateTime(
          transaction.voucherDate.year,
          transaction.voucherDate.month,
          transaction.voucherDate.day,
        );
        final lastWeekStartDate = DateTime(
          lastWeekStart.year,
          lastWeekStart.month,
          lastWeekStart.day,
        );
        final weekStartDate = DateTime(
          weekStart.year,
          weekStart.month,
          weekStart.day,
        );
        if ((transactionDate.isAfter(lastWeekStartDate) ||
                (transactionDate.year == lastWeekStartDate.year &&
                    transactionDate.month == lastWeekStartDate.month &&
                    transactionDate.day == lastWeekStartDate.day)) &&
            transactionDate.isBefore(weekStartDate)) {
          lastWeekTotal += transaction.amount;
        }
      }
      final growth = lastWeekTotal > 0
          ? ((weekTotal - lastWeekTotal) / lastWeekTotal * 100)
          : 0.0;

      // AI Insights
      String insight = '';
      String prediction = '';
      String recommendation = '';

      if (profitLoss > 0) {
        insight = '✅ Healthy financial position with positive profit.';
        prediction = 'On track for strong financial performance';
        recommendation = 'Consider reinvesting profits for growth';
      } else if (profitLoss < 0) {
        insight = '⚠️ Operating at loss, expenses exceed income.';
        prediction = 'May need cost reduction strategies';
        recommendation = 'Review expenses and optimize operations';
      } else {
        insight = '➖ Break-even status, monitor closely.';
        prediction = 'Focus on revenue growth';
        recommendation = 'Explore opportunities to increase income';
      }

      if (growth > 10) {
        insight += ' Strong activity: ${growth.toStringAsFixed(1)}% increase.';
      } else if (growth < -10) {
        insight += ' Reduced activity: ${growth.toStringAsFixed(1)}% decrease.';
      }

      // Sort account types by total (highest first) and take top 10
      final sortedAccountTypes = accountTypeTotals.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final topAccountTypes = Map.fromEntries(sortedAccountTypes.take(10));

      if (mounted) {
        setState(() {
          _currencySymbol = currencySym;
          _todayTransactions = todayTotal;
          _weekTransactions = weekTotal;
          _todayCount = todayCnt;
          _weekCount = weekCnt;
          _totalDebits = totalDebits;
          _totalCredits = totalCredits;
          _growthRate = growth;
          _dailyTransactionSpots = dailySpots;
          _hourlyTransactionSpots = hourlySpots;
          _accountTypeData = topAccountTypes;
          _topAccounts = top5;
          _recentTransactions = recent5;
          _aiInsight = insight;
          _prediction = prediction;
          _recommendation = recommendation;
          _companyStatusTagline = companyStatus;
          _profitLoss = profitLoss;
          _isLoading = false;
          _isFirstLoad = false;
        });
      }
    } catch (e) {
      // Silent error handling for real-time updates
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isFirstLoad = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_isLoading) {
      return _buildShimmerSkeleton(theme);
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with AI badge
            Row(
              children: [
                Text.rich(
                  TextSpan(children: [
                    TextSpan(
                        text: 'Finance Dashboard',
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w400,
                            color: Ace.dark(context)
                                ? const Color(0xFF8FB8D8)
                                : Ace.title)),
                    TextSpan(
                        text: '  »  receipts, payments & balances',
                        style:
                            TextStyle(fontSize: 13, color: Ace.muted(context))),
                  ]),
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      _companyStatusTagline.isEmpty
                          ? 'Analyzing financial performance...'
                          : _companyStatusTagline,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _profitLoss >= 0
                            ? Colors.green.shade700
                            : Colors.red.shade700,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                // Real-time indicator
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Colors.green,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Live',
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.green.shade700,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Unstructured Grid Layout
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                // Today Transactions Card
                _buildMetricCard(
                  theme,
                  'Today Transactions',
                  '$_currencySymbol${_todayTransactions.toStringAsFixed(2)}',
                  '$_todayCount vouchers',
                  Icons.today,
                  Colors.green,
                  width: 180,
                  height: 115,
                ),

                // Week Transactions Card
                _buildMetricCard(
                  theme,
                  'Week Transactions',
                  '$_currencySymbol${_weekTransactions.toStringAsFixed(2)}',
                  '$_weekCount vouchers',
                  Icons.calendar_view_week,
                  Colors.blue,
                  width: 180,
                  height: 115,
                ),

                // Total Debits Card
                _buildMetricCard(
                  theme,
                  'Total Debits',
                  '$_currencySymbol${_totalDebits.toStringAsFixed(2)}',
                  '${_growthRate >= 0 ? '+' : ''}${_growthRate.toStringAsFixed(1)}%',
                  Icons.arrow_downward,
                  Colors.red,
                  width: 180,
                  height: 115,
                ),

                // Total Credits Card
                _buildMetricCard(
                  theme,
                  'Total Credits',
                  '$_currencySymbol${_totalCredits.toStringAsFixed(2)}',
                  'All transactions',
                  Icons.arrow_upward,
                  Colors.green,
                  width: 180,
                  height: 115,
                ),

                // Daily Transaction Trend Chart
                _buildChartCard(
                  theme,
                  '7-Day Transaction Trend',
                  _buildLineChart(_dailyTransactionSpots, Colors.blue),
                  width: 380,
                  height: 200,
                ),

                // Hourly Transactions Chart
                _buildChartCard(
                  theme,
                  '24-Hour Transactions',
                  _buildBarChart(_hourlyTransactionSpots),
                  width: 380,
                  height: 200,
                ),

                // Account Types Pie Chart
                _buildChartCard(
                  theme,
                  'Accounts by Type',
                  _buildAccountTypesPieChart(),
                  width: 280,
                  height: 200,
                ),

                // AI Insights Card
                _buildAICard(
                  theme,
                  width: 300,
                  height: 200,
                ),

                // Top Accounts Card
                _buildTopAccountsCard(
                  theme,
                  width: 360,
                  height: 240,
                ),

                // Recent Transactions Card
                _buildRecentTransactionsCard(
                  theme,
                  width: 400,
                  height: 240,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricCard(
    ThemeData theme,
    String title,
    String value,
    String subtitle,
    IconData icon,
    Color color, {
    required double width,
    required double height,
  }) {
    return SizedBox(
      width: width,
      height: height,
      child: AceInfoBox(
        title: title,
        value: value,
        subtitle: subtitle,
        icon: icon,
        color: color,
      ),
    );
  }

  Widget _buildChartCard(
    ThemeData theme,
    String title,
    Widget chart, {
    required double width,
    required double height,
  }) {
    return SizedBox(
      width: width,
      height: height,
      child: AceWidgetBox(
        title: title,
        icon: Icons.bar_chart,
        expand: true,
        child: chart,
      ),
    );
  }

  Widget _buildLineChart(List<FlSpot> spots, Color color) {
    if (spots.isEmpty) {
      return const Center(
        child: Text(
          'No data available',
          style: TextStyle(fontSize: 11, color: Colors.grey),
        ),
      );
    }

    return LineChart(
      LineChartData(
        gridData: const FlGridData(show: false),
        titlesData: const FlTitlesData(show: false),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: color,
            barWidth: 2,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: color.withValues(alpha: 0.1),
            ),
          ),
        ],
        minY: 0,
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => Colors.black87,
            tooltipRoundedRadius: 4,
          ),
        ),
      ),
    );
  }

  Widget _buildBarChart(List<FlSpot> spots) {
    if (spots.isEmpty) {
      return const Center(
        child: Text(
          'No data available',
          style: TextStyle(fontSize: 11, color: Colors.grey),
        ),
      );
    }

    return BarChart(
      BarChartData(
        gridData: const FlGridData(show: false),
        titlesData: const FlTitlesData(show: false),
        borderData: FlBorderData(show: false),
        barGroups: spots.map((spot) {
          return BarChartGroupData(
            x: spot.x.toInt(),
            barRods: [
              BarChartRodData(
                toY: spot.y,
                color: Colors.blue,
                width: 8,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(4),
                ),
              ),
            ],
          );
        }).toList(),
        minY: 0,
      ),
    );
  }

  Widget _buildAccountTypesPieChart() {
    if (_accountTypeData.isEmpty) {
      return const Center(
        child: Text(
          'No account type data available',
          style: TextStyle(fontSize: 11, color: Colors.grey),
        ),
      );
    }

    final total = _accountTypeData.values.reduce((a, b) => a + b);
    final colors = [
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.red,
      Colors.teal,
      Colors.pink,
      Colors.indigo,
      Colors.amber,
      Colors.cyan,
    ];

    return PieChart(
      PieChartData(
        sections: _accountTypeData.entries
            .take(8)
            .toList()
            .asMap()
            .entries
            .map((entry) {
          final index = entry.key;
          final dataEntry = entry.value;
          final percentage = (dataEntry.value / total * 100);
          return PieChartSectionData(
            value: dataEntry.value,
            title: '${percentage.toStringAsFixed(0)}%',
            color: colors[index % colors.length],
            radius: 40,
            titleStyle: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          );
        }).toList(),
        sectionsSpace: 2,
        centerSpaceRadius: 30,
      ),
    );
  }

  Widget _buildAICard(
    ThemeData theme, {
    required double width,
    required double height,
  }) {
    return SizedBox(
      width: width,
      height: height,
      child: AceWidgetBox(
        title: 'Insights',
        icon: Icons.lightbulb_outline,
        expand: true,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_aiInsight.isNotEmpty) ...[
                _buildInsightItem('💡', _aiInsight, theme),
                const SizedBox(height: 8),
              ],
              if (_prediction.isNotEmpty) ...[
                _buildInsightItem('🔮', _prediction, theme),
                const SizedBox(height: 8),
              ],
              if (_recommendation.isNotEmpty)
                _buildInsightItem('💼', _recommendation, theme),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInsightItem(String emoji, String text, ThemeData theme) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(emoji, style: const TextStyle(fontSize: 14)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 10,
              color: theme.textTheme.bodyMedium?.color,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTopAccountsCard(
    ThemeData theme, {
    required double width,
    required double height,
  }) {
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: Ace.panelBg(context),
          border: Border.all(color: Ace.border(context))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Top Accounts by Balance',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: theme.textTheme.titleLarge?.color,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _topAccounts.isEmpty
                ? const Center(
                    child: Text(
                      'No accounts available',
                      style: TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    itemCount: _topAccounts.length,
                    itemBuilder: (context, index) {
                      final account = _topAccounts[index];
                      final balance = account['balance'] as double;
                      final isPositive = balance >= 0;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: (isPositive ? Colors.green : Colors.red)
                                    .withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(2),
                              ),
                              child: Center(
                                child: Text(
                                  '${index + 1}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color:
                                        isPositive ? Colors.green : Colors.red,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    account['name'] ?? '',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w500,
                                      color: theme.textTheme.bodyLarge?.color,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    '$_currencySymbol${balance.abs().toStringAsFixed(2)} • ${account['type']}',
                                    style: TextStyle(
                                      fontSize: 9,
                                      color: isPositive
                                          ? Colors.green
                                          : Colors.red,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentTransactionsCard(
    ThemeData theme, {
    required double width,
    required double height,
  }) {
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: Ace.panelBg(context),
          border: Border.all(color: Ace.border(context))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Recent Transactions',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: theme.textTheme.titleLarge?.color,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _recentTransactions.isEmpty
                ? const Center(
                    child: Text(
                      'No transactions available',
                      style: TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    itemCount: _recentTransactions.length,
                    itemBuilder: (context, index) {
                      final transaction = _recentTransactions[index];
                      final date = transaction.voucherDate;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.receipt_long,
                              size: 16,
                              color: Colors.blue,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    transaction.voucherNo,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w500,
                                      color: theme.textTheme.bodyLarge?.color,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    '$_currencySymbol${transaction.amount.toStringAsFixed(2)} • ${transaction.type} • ${date.day}/${date.month}/${date.year}',
                                    style: TextStyle(
                                      fontSize: 9,
                                      color: theme.textTheme.bodyMedium?.color,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildShimmerSkeleton(ThemeData theme) {
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header shimmer
            Row(
              children: [
                Container(
                  width: 150,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: Container(
                      width: 200,
                      height: 16,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
                Container(
                  width: 60,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            // Shimmer grid
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                const ShimmerLoading(
                  isLoading: true,
                  child: ShimmerMetricCard(width: 180, height: 115),
                ),
                const ShimmerLoading(
                  isLoading: true,
                  child: ShimmerMetricCard(width: 180, height: 115),
                ),
                const ShimmerLoading(
                  isLoading: true,
                  child: ShimmerMetricCard(width: 180, height: 115),
                ),
                const ShimmerLoading(
                  isLoading: true,
                  child: ShimmerMetricCard(width: 180, height: 115),
                ),
                const ShimmerLoading(
                  isLoading: true,
                  child: ShimmerChartCard(width: 380, height: 200),
                ),
                const ShimmerLoading(
                  isLoading: true,
                  child: ShimmerChartCard(width: 380, height: 200),
                ),
                const ShimmerLoading(
                  isLoading: true,
                  child: ShimmerChartCard(width: 280, height: 200),
                ),
                const ShimmerLoading(
                  isLoading: true,
                  child: ShimmerAICard(width: 300, height: 200),
                ),
                ShimmerLoading(
                  isLoading: true,
                  child: Container(
                    width: 360,
                    height: 240,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(2),
                      border: Border.all(color: theme.dividerColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 120,
                          height: 16,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Expanded(
                          child: ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: 3,
                            itemBuilder: (context, index) =>
                                const ShimmerListItem(
                              height: 48,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                ShimmerLoading(
                  isLoading: true,
                  child: Container(
                    width: 400,
                    height: 240,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(2),
                      border: Border.all(color: theme.dividerColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 120,
                          height: 16,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Expanded(
                          child: ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: 3,
                            itemBuilder: (context, index) =>
                                const ShimmerListItem(
                              height: 48,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
