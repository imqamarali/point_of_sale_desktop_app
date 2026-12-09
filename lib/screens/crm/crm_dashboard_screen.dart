import 'dart:async';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../services/crm_management_service.dart';
import '../../services/sales_management_service.dart';
import '../../services/settings_service.dart';
import '../../services/account_management_service.dart';
import '../../models/account.dart';
import '../../widgets/shimmer_loading.dart';
import 'package:point_of_sale/widgets/ace_widgets.dart';
import 'package:point_of_sale/theme/ace.dart';

class CrmDashboardScreen extends StatefulWidget {
  const CrmDashboardScreen({super.key});

  @override
  State<CrmDashboardScreen> createState() => _CrmDashboardScreenState();
}

class _CrmDashboardScreenState extends State<CrmDashboardScreen> {
  Timer? _updateTimer;
  String _currencySymbol = '\$';
  bool _isLoading = true;
  bool _isFirstLoad = true;

  // Metrics
  double _todayPurchases = 0.0;
  double _weekPurchases = 0.0;
  int _todayCount = 0;
  int _weekCount = 0;
  double _totalCustomers = 0.0;
  double _totalLoyaltyPoints = 0.0;
  double _growthRate = 0.0;

  // Chart data
  List<FlSpot> _dailyPurchaseSpots = [];
  List<FlSpot> _hourlyPurchaseSpots = [];
  Map<String, double> _groupData = {}; // Customer group -> customer count
  List<Map<String, dynamic>> _topCustomers = [];
  List<Map<String, dynamic>> _recentActivities = [];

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
      await CrmManagementService.refreshFromFiles();
      await SalesManagementService.refreshFromFiles();
      await AccountManagementService.refreshFromFiles();

      if (!mounted) return;

      // Get currency from system configuration
      final currencySym = SettingsService.getCurrencySymbol();

      final customers = CrmManagementService.getCustomers();
      final billings = SalesManagementService.getPosBillings();
      final invoices = SalesManagementService.getSalesInvoices();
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
      int totalLoyaltyPoints = 0;
      Map<String, double> groupTotals = {};
      Map<int, double> hourlyPurchases = {};
      Map<DateTime, double> dailyPurchases = {};
      Map<String, Map<String, dynamic>> customerStats = {};

      // Helper function to check if date is same or after (normalized to day level)
      bool isSameOrAfter(DateTime date1, DateTime date2) {
        final d1 = DateTime(date1.year, date1.month, date1.day);
        final d2 = DateTime(date2.year, date2.month, date2.day);
        return d1.isAfter(d2) ||
            (d1.year == d2.year && d1.month == d2.month && d1.day == d2.day);
      }

      // Process billings for customer purchases
      for (var billing in billings) {
        if (billing.status.toLowerCase() == 'cancelled') continue;
        if (billing.customerId == null) continue;

        final billingDateTime = billing.createdAt;
        final billingDate = DateTime(
          billingDateTime.year,
          billingDateTime.month,
          billingDateTime.day,
        );

        // Today
        if (billingDate.year == today.year &&
            billingDate.month == today.month &&
            billingDate.day == today.day) {
          todayTotal += billing.totalAmount;
          todayCnt++;
        }

        // Week
        if (isSameOrAfter(billingDate, weekStart)) {
          weekTotal += billing.totalAmount;
          weekCnt++;
        }

        // Month
        if (isSameOrAfter(billingDate, monthStart)) {
          monthTotal += billing.totalAmount;
        }

        // Hourly purchases (last 24 hours)
        if (billingDateTime.isAfter(now.subtract(const Duration(hours: 24)))) {
          final hour = billingDateTime.hour;
          hourlyPurchases[hour] =
              (hourlyPurchases[hour] ?? 0.0) + billing.totalAmount;
        }

        // Daily purchases (last 7 days)
        final sevenDaysAgo = today.subtract(const Duration(days: 7));
        if (isSameOrAfter(billingDate, sevenDaysAgo)) {
          dailyPurchases[billingDate] =
              (dailyPurchases[billingDate] ?? 0.0) + billing.totalAmount;
        }

        // Customer stats
        final customerId = billing.customerId!;
        if (customerStats.containsKey(customerId)) {
          customerStats[customerId]!['purchases'] += billing.totalAmount;
          customerStats[customerId]!['count']++;
        } else {
          final customer = CrmManagementService.getCustomerById(customerId);
          customerStats[customerId] = {
            'name': customer?.name ?? 'Unknown',
            'purchases': billing.totalAmount,
            'count': 1,
          };
        }
      }

      // Process invoices for customer purchases
      for (var invoice in invoices) {
        if (invoice.status.toLowerCase() == 'cancelled') continue;
        if (invoice.customerId == null) continue;

        final invoiceDateTime = invoice.createdAt;
        final invoiceDate = DateTime(
          invoiceDateTime.year,
          invoiceDateTime.month,
          invoiceDateTime.day,
        );

        // Today
        if (invoiceDate.year == today.year &&
            invoiceDate.month == today.month &&
            invoiceDate.day == today.day) {
          todayTotal += invoice.totalAmount;
          todayCnt++;
        }

        // Week
        if (isSameOrAfter(invoiceDate, weekStart)) {
          weekTotal += invoice.totalAmount;
          weekCnt++;
        }

        // Month
        if (isSameOrAfter(invoiceDate, monthStart)) {
          monthTotal += invoice.totalAmount;
        }

        // Hourly purchases (last 24 hours)
        if (invoiceDateTime.isAfter(now.subtract(const Duration(hours: 24)))) {
          final hour = invoiceDateTime.hour;
          hourlyPurchases[hour] =
              (hourlyPurchases[hour] ?? 0.0) + invoice.totalAmount;
        }

        // Daily purchases (last 7 days)
        final sevenDaysAgo = today.subtract(const Duration(days: 7));
        if (isSameOrAfter(invoiceDate, sevenDaysAgo)) {
          dailyPurchases[invoiceDate] =
              (dailyPurchases[invoiceDate] ?? 0.0) + invoice.totalAmount;
        }

        // Customer stats
        final customerId = invoice.customerId!;
        if (customerStats.containsKey(customerId)) {
          customerStats[customerId]!['purchases'] += invoice.totalAmount;
          customerStats[customerId]!['count']++;
        } else {
          final customer = CrmManagementService.getCustomerById(customerId);
          customerStats[customerId] = {
            'name': customer?.name ?? 'Unknown',
            'purchases': invoice.totalAmount,
            'count': 1,
          };
        }
      }

      // Calculate customer statistics and loyalty points
      for (var customer in customers) {
        try {
          final stats = await CrmManagementService.calculateCustomerStatistics(
              customer.name);
          totalLoyaltyPoints += stats['loyaltyPoints'] as int;
          if (customerStats.containsKey(customer.id)) {
            customerStats[customer.id]!['points'] = stats['loyaltyPoints'];
          }
        } catch (e) {
          // Continue if stats calculation fails
        }

        // Group distribution
        if (customer.customerGroupId != null) {
          try {
            final group = CrmManagementService.getCustomerGroups().firstWhere(
              (g) => g.id == customer.customerGroupId,
            );
            groupTotals[group.name] = (groupTotals[group.name] ?? 0) + 1;
          } catch (e) {
            // Group not found, skip
          }
        }
      }

      // Top customers by purchases
      final topCustomers = customerStats.values.toList()
        ..sort((a, b) =>
            (b['purchases'] as double).compareTo(a['purchases'] as double));
      final top5 = topCustomers.take(5).toList();

      // Recent activities (billings and invoices)
      final recentActivities = <Map<String, dynamic>>[];
      for (var billing in billings.take(5)) {
        if (billing.status.toLowerCase() == 'cancelled') continue;
        final customer = billing.customerId != null
            ? CrmManagementService.getCustomerById(billing.customerId!)
            : null;
        recentActivities.add({
          'type': 'POS Billing',
          'reference': billing.saleNumber,
          'customer': customer?.name ?? 'Walk-in',
          'amount': billing.totalAmount,
          'date': billing.createdAt,
        });
      }
      for (var invoice in invoices.take(5)) {
        if (invoice.status.toLowerCase() == 'cancelled') continue;
        final customer = invoice.customerId != null
            ? CrmManagementService.getCustomerById(invoice.customerId!)
            : null;
        recentActivities.add({
          'type': 'Invoice',
          'reference': invoice.invoiceNumber,
          'customer': customer?.name ?? 'Unknown',
          'amount': invoice.totalAmount,
          'date': invoice.createdAt,
        });
      }
      recentActivities.sort((a, b) => b['date'].compareTo(a['date']));
      final recent5 = recentActivities.take(5).toList();

      // Build chart data
      final dailySpots = <FlSpot>[];
      for (int i = 6; i >= 0; i--) {
        final date = today.subtract(Duration(days: i));
        final purchases = dailyPurchases[date] ?? 0.0;
        dailySpots.add(FlSpot((6 - i).toDouble(), purchases));
      }

      final hourlySpots = <FlSpot>[];
      for (int i = 0; i < 24; i++) {
        final purchases = hourlyPurchases[i] ?? 0.0;
        hourlySpots.add(FlSpot(i.toDouble(), purchases));
      }

      // Calculate growth rate
      final lastWeekStart = weekStart.subtract(const Duration(days: 7));
      double lastWeekTotal = 0.0;
      for (var billing in billings) {
        if (billing.status.toLowerCase() == 'cancelled') continue;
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
        if ((billingDate.isAfter(lastWeekStartDate) ||
                (billingDate.year == lastWeekStartDate.year &&
                    billingDate.month == lastWeekStartDate.month &&
                    billingDate.day == lastWeekStartDate.day)) &&
            billingDate.isBefore(weekStartDate)) {
          lastWeekTotal += billing.totalAmount;
        }
      }
      for (var invoice in invoices) {
        if (invoice.status.toLowerCase() == 'cancelled') continue;
        final invoiceDate = DateTime(
          invoice.createdAt.year,
          invoice.createdAt.month,
          invoice.createdAt.day,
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
        if ((invoiceDate.isAfter(lastWeekStartDate) ||
                (invoiceDate.year == lastWeekStartDate.year &&
                    invoiceDate.month == lastWeekStartDate.month &&
                    invoiceDate.day == lastWeekStartDate.day)) &&
            invoiceDate.isBefore(weekStartDate)) {
          lastWeekTotal += invoice.totalAmount;
        }
      }
      final growth = lastWeekTotal > 0
          ? ((weekTotal - lastWeekTotal) / lastWeekTotal * 100)
          : 0.0;

      // AI Insights
      String insight = '';
      String prediction = '';
      String recommendation = '';

      final activeCustomers = customers.where((c) => c.isActive).length;
      final avgPurchase =
          activeCustomers > 0 ? monthTotal / activeCustomers : 0.0;

      if (growth > 10) {
        insight = '📈 Strong customer engagement and growth detected.';
        prediction = 'Customer base expanding rapidly';
        recommendation = 'Maintain customer satisfaction and loyalty programs';
      } else if (growth > 0) {
        insight = '📊 Steady customer growth and engagement.';
        prediction = 'Stable customer relationships';
        recommendation = 'Focus on customer retention strategies';
      } else if (growth < -10) {
        insight = '⚠️ Decline in customer activity detected.';
        prediction = 'May need marketing campaigns';
        recommendation = 'Review customer outreach and engagement';
      } else {
        insight = '📉 Stable customer base with consistent activity.';
        prediction = 'Monitor customer trends closely';
        recommendation = 'Enhance customer experience';
      }

      if (avgPurchase > 0) {
        insight +=
            ' Avg purchase: $_currencySymbol${avgPurchase.toStringAsFixed(2)}.';
      }

      // Analyze Accounts for profit/loss
      final accounts = AccountManagementService.getAccounts();
      final payments = AccountManagementService.getPaymentEntries();

      double totalIncome = 0.0;
      double totalExpenses = 0.0;

      for (var account in accounts) {
        if (!account.isActive) continue;

        final accountPayments =
            payments.where((p) => p.accountId == account.id).toList();

        double totalDebit = 0.0;
        double totalCredit = 0.0;

        for (var payment in accountPayments) {
          totalDebit += payment.debitAmount;
          totalCredit += payment.creditAmount;
        }

        if (account.type == AccountType.income) {
          totalIncome += totalCredit - totalDebit;
        } else if (account.type == AccountType.expense) {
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

      // Sort groups by total (highest first) and take top 10
      final sortedGroups = groupTotals.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final topGroups = Map.fromEntries(sortedGroups.take(10));

      if (mounted) {
        setState(() {
          _currencySymbol = currencySym;
          _todayPurchases = todayTotal;
          _weekPurchases = weekTotal;
          _todayCount = todayCnt;
          _weekCount = weekCnt;
          _totalCustomers = customers.length.toDouble();
          _totalLoyaltyPoints = totalLoyaltyPoints.toDouble();
          _growthRate = growth;
          _dailyPurchaseSpots = dailySpots;
          _hourlyPurchaseSpots = hourlySpots;
          _groupData = topGroups;
          _topCustomers = top5;
          _recentActivities = recent5;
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
                        text: 'CRM Dashboard',
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w400,
                            color: Ace.dark(context)
                                ? const Color(0xFF8FB8D8)
                                : Ace.title)),
                    TextSpan(
                        text: '  »  customers, groups & loyalty',
                        style:
                            TextStyle(fontSize: 13, color: Ace.muted(context))),
                  ]),
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      _companyStatusTagline.isEmpty
                          ? 'Analyzing customer performance...'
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
                // Today Purchases Card
                _buildMetricCard(
                  theme,
                  'Today Purchases',
                  '$_currencySymbol${_todayPurchases.toStringAsFixed(2)}',
                  '$_todayCount transactions',
                  Icons.today,
                  Colors.green,
                  width: 180,
                  height: 115,
                ),

                // Week Purchases Card
                _buildMetricCard(
                  theme,
                  'Week Purchases',
                  '$_currencySymbol${_weekPurchases.toStringAsFixed(2)}',
                  '$_weekCount transactions',
                  Icons.calendar_view_week,
                  Colors.blue,
                  width: 180,
                  height: 115,
                ),

                // Total Customers Card
                _buildMetricCard(
                  theme,
                  'Total Customers',
                  '${_totalCustomers.toInt()}',
                  '${_growthRate >= 0 ? '+' : ''}${_growthRate.toStringAsFixed(1)}%',
                  Icons.people,
                  Colors.purple,
                  width: 180,
                  height: 115,
                ),

                // Loyalty Points Card
                _buildMetricCard(
                  theme,
                  'Loyalty Points',
                  '${_totalLoyaltyPoints.toInt()}',
                  'Total points',
                  Icons.stars,
                  Colors.orange,
                  width: 180,
                  height: 115,
                ),

                // Daily Purchase Trend Chart
                _buildChartCard(
                  theme,
                  '7-Day Purchase Trend',
                  _buildLineChart(_dailyPurchaseSpots, Colors.blue),
                  width: 380,
                  height: 200,
                ),

                // Hourly Purchases Chart
                _buildChartCard(
                  theme,
                  '24-Hour Purchases',
                  _buildBarChart(_hourlyPurchaseSpots),
                  width: 380,
                  height: 200,
                ),

                // Customer Groups Pie Chart
                _buildChartCard(
                  theme,
                  'Customers by Group',
                  _buildGroupsPieChart(),
                  width: 280,
                  height: 200,
                ),

                // AI Insights Card
                _buildAICard(
                  theme,
                  width: 300,
                  height: 200,
                ),

                // Top Customers Card
                _buildTopCustomersCard(
                  theme,
                  width: 360,
                  height: 240,
                ),

                // Recent Activities Card
                _buildRecentActivitiesCard(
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

  Widget _buildGroupsPieChart() {
    if (_groupData.isEmpty) {
      return const Center(
        child: Text(
          'No group data available',
          style: TextStyle(fontSize: 11, color: Colors.grey),
        ),
      );
    }

    final total = _groupData.values.reduce((a, b) => a + b);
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
            _groupData.entries.take(8).toList().asMap().entries.map((entry) {
          final index = entry.key;
          final dataEntry = entry.value.value;
          final percentage = (dataEntry / total * 100);
          return PieChartSectionData(
            value: dataEntry,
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

  Widget _buildTopCustomersCard(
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
            'Top Customers by Purchases',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: theme.textTheme.titleLarge?.color,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _topCustomers.isEmpty
                ? const Center(
                    child: Text(
                      'No customers available',
                      style: TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    itemCount: _topCustomers.length,
                    itemBuilder: (context, index) {
                      final customer = _topCustomers[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: Colors.blue.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(2),
                              ),
                              child: Center(
                                child: Text(
                                  '${index + 1}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.blue,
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
                                    customer['name'] ?? '',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w500,
                                      color: theme.textTheme.bodyLarge?.color,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    '$_currencySymbol${(customer['purchases'] as double).toStringAsFixed(2)} • ${customer['count']} orders${customer['points'] != null ? ' • ${customer['points']} pts' : ''}',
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

  Widget _buildRecentActivitiesCard(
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
            'Recent Customer Activities',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: theme.textTheme.titleLarge?.color,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _recentActivities.isEmpty
                ? const Center(
                    child: Text(
                      'No activities available',
                      style: TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    itemCount: _recentActivities.length,
                    itemBuilder: (context, index) {
                      final activity = _recentActivities[index];
                      final date = activity['date'] as DateTime;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Icon(
                              activity['type'] == 'POS Billing'
                                  ? Icons.point_of_sale
                                  : Icons.receipt,
                              size: 16,
                              color: activity['type'] == 'POS Billing'
                                  ? Colors.blue
                                  : Colors.green,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    activity['reference'] ?? '',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w500,
                                      color: theme.textTheme.bodyLarge?.color,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    '${activity['customer']} • $_currencySymbol${(activity['amount'] as double).toStringAsFixed(2)} • ${date.day}/${date.month}/${date.year}',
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
