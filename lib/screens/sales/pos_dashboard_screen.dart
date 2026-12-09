import 'dart:async';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../services/sales_management_service.dart';
import '../../services/settings_service.dart';
import '../../services/account_management_service.dart';
import '../../models/pos_billing.dart';
import '../../models/account.dart';
import '../../widgets/shimmer_loading.dart';
import 'package:point_of_sale/widgets/ace_widgets.dart';
import 'package:point_of_sale/theme/ace.dart';

class PosDashboardScreen extends StatefulWidget {
  const PosDashboardScreen({super.key});

  @override
  State<PosDashboardScreen> createState() => _PosDashboardScreenState();
}

class _PosDashboardScreenState extends State<PosDashboardScreen> {
  Timer? _updateTimer;
  String _currencySymbol = '\$';
  bool _isLoading = true;
  bool _isFirstLoad = true;

  // Metrics
  double _todaySales = 0.0;
  double _weekSales = 0.0;
  double _monthSales = 0.0;
  int _todayCount = 0;
  int _weekCount = 0;
  double _avgOrderValue = 0.0;
  double _growthRate = 0.0;

  // Chart data
  List<FlSpot> _dailySalesSpots = [];
  List<FlSpot> _hourlySalesSpots = [];
  Map<String, double> _accountData =
      {}; // Account name -> total (debit + credit)
  List<Map<String, dynamic>> _topProducts = [];
  List<PosBilling> _recentSales = [];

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
      await SalesManagementService.refreshFromFiles();
      await AccountManagementService.refreshFromFiles();

      if (!mounted) return;

      // Get currency from system configuration
      final currencySym = SettingsService.getCurrencySymbol();

      final billings = await SalesManagementService.getPosBillingsRefreshed();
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
      Map<String, double> paymentMethods = {};
      Map<String, Map<String, dynamic>> productStats = {};
      Map<int, double> hourlySales = {};
      Map<DateTime, double> dailySales = {};

      // Helper function to check if date is same or after (normalized to day level)
      bool isSameOrAfter(DateTime date1, DateTime date2) {
        final d1 = DateTime(date1.year, date1.month, date1.day);
        final d2 = DateTime(date2.year, date2.month, date2.day);
        return d1.isAfter(d2) ||
            (d1.year == d2.year && d1.month == d2.month && d1.day == d2.day);
      }

      // Include all non-cancelled billings for dashboard
      for (var billing in billings) {
        // Skip cancelled billings only
        if (billing.status.toLowerCase() == 'cancelled') {
          continue;
        }

        final billingDateTime = billing.createdAt;
        final billingDate = DateTime(
          billingDateTime.year,
          billingDateTime.month,
          billingDateTime.day,
        );

        // Today - include today's records
        if (billingDate.year == today.year &&
            billingDate.month == today.month &&
            billingDate.day == today.day) {
          todayTotal += billing.totalAmount;
          todayCnt++;
        }

        // Week - from week start (including today)
        if (isSameOrAfter(billingDate, weekStart)) {
          weekTotal += billing.totalAmount;
          weekCnt++;
        }

        // Month - from month start (including today)
        if (isSameOrAfter(billingDate, monthStart)) {
          monthTotal += billing.totalAmount;
        }

        // Payment methods
        paymentMethods[billing.paymentMethod] =
            (paymentMethods[billing.paymentMethod] ?? 0.0) +
                billing.totalAmount;

        // Hourly sales (last 24 hours)
        if (billingDateTime.isAfter(now.subtract(const Duration(hours: 24)))) {
          final hour = billingDateTime.hour;
          hourlySales[hour] = (hourlySales[hour] ?? 0.0) + billing.totalAmount;
        }

        // Daily sales (last 7 days)
        final sevenDaysAgo = today.subtract(const Duration(days: 7));
        if (isSameOrAfter(billingDate, sevenDaysAgo)) {
          dailySales[billingDate] =
              (dailySales[billingDate] ?? 0.0) + billing.totalAmount;
        }

        // Product stats
        for (var item in billing.items) {
          if (productStats.containsKey(item.productId)) {
            productStats[item.productId]!['quantity'] += item.quantity;
            productStats[item.productId]!['revenue'] += item.total;
          } else {
            productStats[item.productId] = {
              'name': item.productName,
              'sku': item.productSku,
              'quantity': item.quantity,
              'revenue': item.total,
            };
          }
        }
      }

      // Calculate growth rate (compare this week to last week)
      final lastWeekStart = weekStart.subtract(const Duration(days: 7));
      double lastWeekTotal = 0.0;
      for (var billing in billings) {
        // Skip cancelled billings
        if (billing.status.toLowerCase() == 'cancelled') {
          continue;
        }
        final billingDate = DateTime(
          billing.createdAt.year,
          billing.createdAt.month,
          billing.createdAt.day,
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
        // Check if billing is in last week (after lastWeekStart but before this week)
        if ((billingDate.isAfter(lastWeekStartDate) ||
                (billingDate.year == lastWeekStartDate.year &&
                    billingDate.month == lastWeekStartDate.month &&
                    billingDate.day == lastWeekStartDate.day)) &&
            billingDate.isBefore(weekStartDate)) {
          lastWeekTotal += billing.totalAmount;
        }
      }
      final growth = lastWeekTotal > 0
          ? ((weekTotal - lastWeekTotal) / lastWeekTotal * 100)
          : 0.0;

      // Top products
      final topProducts = productStats.values.toList()
        ..sort((a, b) =>
            (b['revenue'] as double).compareTo(a['revenue'] as double));
      final top5 = topProducts.take(5).toList();

      // Recent sales - include all non-cancelled
      final recent = billings
          .where((b) => b.status.toLowerCase() != 'cancelled')
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final recent5 = recent.take(5).toList();

      // Build chart data
      final dailySpots = <FlSpot>[];
      for (int i = 6; i >= 0; i--) {
        final date = today.subtract(Duration(days: i));
        final sales = dailySales[date] ?? 0.0;
        dailySpots.add(FlSpot((6 - i).toDouble(), sales));
      }

      final hourlySpots = <FlSpot>[];
      for (int i = 0; i < 24; i++) {
        final sales = hourlySales[i] ?? 0.0;
        hourlySpots.add(FlSpot(i.toDouble(), sales));
      }

      // AI Insights
      final avgOrder = todayCnt > 0 ? todayTotal / todayCnt : 0.0;
      String insight = '';
      String prediction = '';
      String recommendation = '';

      if (growth > 10) {
        insight =
            '📈 Strong growth detected! Sales up ${growth.toStringAsFixed(1)}% this week.';
        prediction =
            'Expected monthly revenue: ${(monthTotal * 1.1).toStringAsFixed(0)}';
        recommendation = 'Consider increasing inventory for top products';
      } else if (growth > 0) {
        insight =
            '📊 Steady growth: ${growth.toStringAsFixed(1)}% increase this week.';
        prediction = 'On track for monthly target';
        recommendation = 'Maintain current sales strategy';
      } else if (growth < -10) {
        insight =
            '⚠️ Sales decline: ${growth.toStringAsFixed(1)}% decrease this week.';
        prediction = 'May need promotional campaigns';
        recommendation = 'Review pricing and marketing strategies';
      } else {
        insight = '📉 Sales stable with slight variation.';
        prediction = 'Monitor trends closely';
        recommendation = 'Focus on customer retention';
      }

      // Analyze Accounts and Transactions
      final accounts = AccountManagementService.getAccounts();
      final payments = AccountManagementService.getPaymentEntries();

      // Calculate account balances with debit/credit amounts (non-zero only)
      Map<String, double> accountTotals = {};
      double totalIncome = 0.0;
      double totalExpenses = 0.0;

      for (var account in accounts) {
        if (!account.isActive) continue;

        // Get all payments for this account
        final accountPayments =
            payments.where((p) => p.accountId == account.id).toList();

        // Calculate total debit and credit amounts
        double totalDebit = 0.0;
        double totalCredit = 0.0;

        for (var payment in accountPayments) {
          totalDebit += payment.debitAmount;
          totalCredit += payment.creditAmount;
        }

        // Only include accounts with non-zero debit or credit
        final total = totalDebit + totalCredit;
        if (total > 0) {
          accountTotals[account.name] = total;
        }

        // Calculate profit/loss from income and expense accounts
        if (account.type == AccountType.income) {
          // Income: credits increase, debits decrease
          totalIncome += totalCredit - totalDebit;
        } else if (account.type == AccountType.expense) {
          // Expenses: debits increase, credits decrease
          totalExpenses += totalDebit - totalCredit;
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

      // Sort accounts by total (highest first) and take top 10
      final sortedAccounts = accountTotals.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final topAccounts = Map.fromEntries(sortedAccounts.take(10));

      if (mounted) {
        setState(() {
          _currencySymbol = currencySym;
          _todaySales = todayTotal;
          _weekSales = weekTotal;
          _monthSales = monthTotal;
          _todayCount = todayCnt;
          _weekCount = weekCnt;
          _avgOrderValue = avgOrder;
          _growthRate = growth;
          _dailySalesSpots = dailySpots;
          _hourlySalesSpots = hourlySpots;
          _accountData = topAccounts;
          _topProducts = top5;
          _recentSales = recent5;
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
                        text: 'Sales Dashboard',
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w400,
                            color: Ace.dark(context)
                                ? const Color(0xFF8FB8D8)
                                : Ace.title)),
                    TextSpan(
                        text: '  »  POS billing, invoices & returns',
                        style:
                            TextStyle(fontSize: 13, color: Ace.muted(context))),
                  ]),
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      _companyStatusTagline.isEmpty
                          ? 'Analyzing company performance...'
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
                // Today Sales Card
                _buildMetricCard(
                  theme,
                  'Today Sales',
                  '$_currencySymbol${_todaySales.toStringAsFixed(2)}',
                  '$_todayCount orders',
                  Icons.today,
                  Colors.green,
                  width: 180,
                  height: 115,
                ),

                // Week Sales Card
                _buildMetricCard(
                  theme,
                  'Week Sales',
                  '$_currencySymbol${_weekSales.toStringAsFixed(2)}',
                  '$_weekCount orders',
                  Icons.calendar_view_week,
                  Colors.blue,
                  width: 180,
                  height: 115,
                ),

                // Month Sales Card
                _buildMetricCard(
                  theme,
                  'Month Sales',
                  '$_currencySymbol${_monthSales.toStringAsFixed(2)}',
                  '${_growthRate >= 0 ? '+' : ''}${_growthRate.toStringAsFixed(1)}%',
                  Icons.calendar_month,
                  Colors.purple,
                  width: 180,
                  height: 115,
                ),

                // Avg Order Value
                _buildMetricCard(
                  theme,
                  'Avg Order',
                  '$_currencySymbol${_avgOrderValue.toStringAsFixed(2)}',
                  'Per transaction',
                  Icons.shopping_bag,
                  Colors.orange,
                  width: 180,
                  height: 115,
                ),

                // Daily Sales Trend Chart
                _buildChartCard(
                  theme,
                  '7-Day Sales Trend',
                  _buildLineChart(_dailySalesSpots, Colors.blue),
                  width: 380,
                  height: 200,
                ),

                // Hourly Sales Chart
                _buildChartCard(
                  theme,
                  '24-Hour Sales',
                  _buildBarChart(_hourlySalesSpots),
                  width: 380,
                  height: 200,
                ),

                // Accounts Distribution Pie Chart
                _buildChartCard(
                  theme,
                  'Top Accounts (Debit/Credit)',
                  _buildAccountsPieChart(),
                  width: 280,
                  height: 200,
                ),

                // AI Insights Card
                _buildAICard(
                  theme,
                  width: 300,
                  height: 200,
                ),

                // Top Products Card
                _buildTopProductsCard(
                  theme,
                  width: 360,
                  height: 240,
                ),

                // Recent Sales Card
                _buildRecentSalesCard(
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

  Widget _buildAccountsPieChart() {
    if (_accountData.isEmpty) {
      return const Center(
        child: Text(
          'No account data available',
          style: TextStyle(fontSize: 11, color: Colors.grey),
        ),
      );
    }

    final total = _accountData.values.reduce((a, b) => a + b);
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
        sections:
            _accountData.entries.take(8).toList().asMap().entries.map((entry) {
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

  Widget _buildTopProductsCard(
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
          Row(
            children: [
              const Icon(Icons.trending_up, size: 16, color: Colors.orange),
              const SizedBox(width: 6),
              Text(
                'Top Products',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: theme.textTheme.titleLarge?.color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _topProducts.isEmpty
                ? const Center(
                    child: Text(
                      'No products data',
                      style: TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  )
                : ListView.separated(
                    itemCount: _topProducts.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final product = _topProducts[index];
                      return Row(
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: Colors.orange.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(2),
                            ),
                            child: Center(
                              child: Text(
                                '${index + 1}',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.orange,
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
                                  product['name'] ?? 'Unknown',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: theme.textTheme.bodyLarge?.color,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  'Qty: ${product['quantity']}',
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: theme.textTheme.bodyMedium?.color
                                        ?.withValues(alpha: 0.6),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '$_currencySymbol${(product['revenue'] as double).toStringAsFixed(2)}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: theme.textTheme.titleLarge?.color,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentSalesCard(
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
          Row(
            children: [
              const Icon(Icons.receipt, size: 16, color: Colors.green),
              const SizedBox(width: 6),
              Text(
                'Recent Sales',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: theme.textTheme.titleLarge?.color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _recentSales.isEmpty
                ? const Center(
                    child: Text(
                      'No recent sales',
                      style: TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  )
                : ListView.separated(
                    itemCount: _recentSales.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final sale = _recentSales[index];
                      final timeAgo = _getTimeAgo(sale.createdAt);
                      return Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: Colors.green.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(2),
                            ),
                            child: const Icon(
                              Icons.point_of_sale,
                              size: 16,
                              color: Colors.green,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  sale.saleNumber,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: theme.textTheme.bodyLarge?.color,
                                  ),
                                ),
                                Text(
                                  '${sale.customerName ?? 'Walk-in'} • $timeAgo',
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: theme.textTheme.bodyMedium?.color
                                        ?.withValues(alpha: 0.6),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '$_currencySymbol${sale.totalAmount.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: theme.textTheme.titleLarge?.color,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  String _getTimeAgo(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else {
      return '${difference.inDays}d ago';
    }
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
