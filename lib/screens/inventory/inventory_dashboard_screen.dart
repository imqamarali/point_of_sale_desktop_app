import 'dart:async';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../services/inventory_management_service.dart';
import '../../services/settings_service.dart';
import '../../services/account_management_service.dart';
import '../../models/product.dart';
import '../../models/account.dart';
import '../../widgets/shimmer_loading.dart';
import 'package:point_of_sale/widgets/ace_widgets.dart';
import 'package:point_of_sale/theme/ace.dart';

class InventoryDashboardScreen extends StatefulWidget {
  const InventoryDashboardScreen({super.key});

  @override
  State<InventoryDashboardScreen> createState() =>
      _InventoryDashboardScreenState();
}

class _InventoryDashboardScreenState extends State<InventoryDashboardScreen> {
  Timer? _updateTimer;
  String _currencySymbol = '\$';
  bool _isLoading = true;
  bool _isFirstLoad = true;

  // Metrics
  double _todayAdjustments = 0.0;
  double _weekAdjustments = 0.0;
  double _monthAdjustments = 0.0;
  int _todayAdjustmentCount = 0;
  int _weekAdjustmentCount = 0;
  double _totalInventoryValue = 0.0;
  double _lowStockValue = 0.0;
  double _growthRate = 0.0;

  // Chart data
  List<FlSpot> _dailyAdjustmentSpots = [];
  List<FlSpot> _hourlyAdjustmentSpots = [];
  Map<String, double> _categoryData = {}; // Category name -> inventory value
  List<Map<String, dynamic>> _topProducts = [];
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
      await InventoryManagementService.refreshFromFiles();
      await AccountManagementService.refreshFromFiles();

      if (!mounted) return;

      // Get currency from system configuration
      final currencySym = SettingsService.getCurrencySymbol();

      final products = InventoryManagementService.getProducts();
      final adjustments = InventoryManagementService.getStockAdjustments();
      final transfers = InventoryManagementService.getStockTransfers();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final weekStart = today.subtract(Duration(days: now.weekday - 1));
      final monthStart = DateTime(now.year, now.month, 1);

      // Calculate metrics
      double todayAdjustments = 0.0;
      double weekAdjustments = 0.0;
      double monthAdjustments = 0.0;
      int todayCnt = 0;
      int weekCnt = 0;
      double totalValue = 0.0;
      double lowStockVal = 0.0;
      Map<String, double> adjustmentByType = {};
      Map<int, double> hourlyAdjustments = {};
      Map<DateTime, double> dailyAdjustments = {};
      Map<String, Map<String, dynamic>> productStats = {};

      // Helper function to check if date is same or after (normalized to day level)
      bool isSameOrAfter(DateTime date1, DateTime date2) {
        final d1 = DateTime(date1.year, date1.month, date1.day);
        final d2 = DateTime(date2.year, date2.month, date2.day);
        return d1.isAfter(d2) ||
            (d1.year == d2.year && d1.month == d2.month && d1.day == d2.day);
      }

      // Process adjustments
      for (var adjustment in adjustments) {
        final adjustmentDateTime = adjustment.date;
        final adjustmentDate = DateTime(
          adjustmentDateTime.year,
          adjustmentDateTime.month,
          adjustmentDateTime.day,
        );

        final product = products.firstWhere(
          (p) => p.id == adjustment.productId,
          orElse: () => Product(
            id: '',
            name: 'Unknown',
            sku: '',
            price: 0.0,
            costPrice: 0.0,
            createdAt: DateTime.now(),
          ),
        );
        final adjustmentValue = product.costPrice * adjustment.quantity;

        // Today
        if (adjustmentDate.year == today.year &&
            adjustmentDate.month == today.month &&
            adjustmentDate.day == today.day) {
          todayAdjustments += adjustmentValue;
          todayCnt++;
        }

        // Week
        if (isSameOrAfter(adjustmentDate, weekStart)) {
          weekAdjustments += adjustmentValue;
          weekCnt++;
        }

        // Month
        if (isSameOrAfter(adjustmentDate, monthStart)) {
          monthAdjustments += adjustmentValue;
        }

        // Adjustment type tracking
        final typeKey = adjustment.type.toString().split('.').last;
        adjustmentByType[typeKey] =
            (adjustmentByType[typeKey] ?? 0.0) + adjustmentValue;

        // Hourly adjustments (last 24 hours)
        if (adjustmentDateTime
            .isAfter(now.subtract(const Duration(hours: 24)))) {
          final hour = adjustmentDateTime.hour;
          hourlyAdjustments[hour] =
              (hourlyAdjustments[hour] ?? 0.0) + adjustmentValue;
        }

        // Daily adjustments (last 7 days)
        final sevenDaysAgo = today.subtract(const Duration(days: 7));
        if (isSameOrAfter(adjustmentDate, sevenDaysAgo)) {
          dailyAdjustments[adjustmentDate] =
              (dailyAdjustments[adjustmentDate] ?? 0.0) + adjustmentValue;
        }
      }

      // Calculate inventory metrics
      for (var product in products) {
        if (!product.isActive) continue;

        final value = product.price * product.stock;
        totalValue += value;

        if (product.stock <= product.minStock && product.stock > 0) {
          lowStockVal += value;
        }

        productStats[product.id] = {
          'name': product.name,
          'sku': product.sku,
          'stock': product.stock,
          'value': value,
          'price': product.price,
        };
      }

      // Top products by value
      final topProducts = productStats.values.toList()
        ..sort(
            (a, b) => (b['value'] as double).compareTo(a['value'] as double));
      final top5 = topProducts.take(5).toList();

      // Recent activities (adjustments and transfers)
      final recentActivities = <Map<String, dynamic>>[];
      for (var adj in adjustments.take(10)) {
        final prod = products.firstWhere(
          (p) => p.id == adj.productId,
          orElse: () => Product(
            id: '',
            name: 'Unknown',
            sku: '',
            price: 0.0,
            costPrice: 0.0,
            createdAt: DateTime.now(),
          ),
        );
        recentActivities.add({
          'type': 'Adjustment',
          'reference': adj.reference,
          'product': prod.name,
          'quantity': adj.quantity,
          'date': adj.date,
        });
      }
      for (var transfer in transfers.take(5)) {
        final prod = products.firstWhere(
          (p) => p.id == transfer.productId,
          orElse: () => Product(
            id: '',
            name: 'Unknown',
            sku: '',
            price: 0.0,
            costPrice: 0.0,
            createdAt: DateTime.now(),
          ),
        );
        recentActivities.add({
          'type': 'Transfer',
          'reference': transfer.reference,
          'product': prod.name,
          'quantity': transfer.quantity,
          'date': transfer.date,
        });
      }
      recentActivities.sort((a, b) => b['date'].compareTo(a['date']));
      final recent5 = recentActivities.take(5).toList();

      // Build chart data
      final dailySpots = <FlSpot>[];
      for (int i = 6; i >= 0; i--) {
        final date = today.subtract(Duration(days: i));
        final adjustments = dailyAdjustments[date] ?? 0.0;
        dailySpots.add(FlSpot((6 - i).toDouble(), adjustments));
      }

      final hourlySpots = <FlSpot>[];
      for (int i = 0; i < 24; i++) {
        final adjustments = hourlyAdjustments[i] ?? 0.0;
        hourlySpots.add(FlSpot(i.toDouble(), adjustments));
      }

      // Calculate growth rate
      final lastWeekStart = weekStart.subtract(const Duration(days: 7));
      double lastWeekTotal = 0.0;
      for (var adjustment in adjustments) {
        final adjustmentDate = DateTime(
          adjustment.date.year,
          adjustment.date.month,
          adjustment.date.day,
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
        if ((adjustmentDate.isAfter(lastWeekStartDate) ||
                (adjustmentDate.year == lastWeekStartDate.year &&
                    adjustmentDate.month == lastWeekStartDate.month &&
                    adjustmentDate.day == lastWeekStartDate.day)) &&
            adjustmentDate.isBefore(weekStartDate)) {
          final product = products.firstWhere(
            (p) => p.id == adjustment.productId,
            orElse: () => Product(
              id: '',
              name: 'Unknown',
              sku: '',
              price: 0.0,
              costPrice: 0.0,
              createdAt: DateTime.now(),
            ),
          );
          lastWeekTotal += product.costPrice * adjustment.quantity;
        }
      }
      final growth = lastWeekTotal > 0
          ? ((weekAdjustments - lastWeekTotal) / lastWeekTotal * 100)
          : 0.0;

      // AI Insights
      String insight = '';
      String prediction = '';
      String recommendation = '';

      if (lowStockVal > totalValue * 0.2) {
        insight = '⚠️ High value items running low on stock.';
        prediction = 'May need urgent restocking';
        recommendation = 'Review low stock items and place orders';
      } else if (lowStockVal > totalValue * 0.1) {
        insight = '📊 Some items need attention for restocking.';
        prediction = 'Monitor stock levels closely';
        recommendation = 'Plan restocking for low stock items';
      } else {
        insight = '✅ Inventory levels are healthy.';
        prediction = 'Stock levels well maintained';
        recommendation = 'Continue monitoring inventory';
      }

      if (growth > 10) {
        insight += ' Strong activity: ${growth.toStringAsFixed(1)}% increase.';
      } else if (growth < -10) {
        insight += ' Reduced activity: ${growth.toStringAsFixed(1)}% decrease.';
      }

      // Analyze Categories - Calculate inventory value by category
      final categories = InventoryManagementService.getCategories();
      Map<String, double> categoryTotals = {};

      for (var category in categories) {
        // Get all products in this category
        final categoryProducts = products
            .where((p) => p.categoryId == category.id && p.isActive)
            .toList();

        // Calculate total inventory value for this category
        double categoryValue = 0.0;
        for (var product in categoryProducts) {
          categoryValue += product.price * product.stock;
        }

        // Only include categories with non-zero inventory value
        if (categoryValue > 0) {
          categoryTotals[category.name] = categoryValue;
        }
      }

      // Analyze Accounts and Transactions for profit/loss
      final accounts = AccountManagementService.getAccounts();
      final payments = AccountManagementService.getPaymentEntries();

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

        // Calculate profit/loss from income and expense accounts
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
        if (profitLoss > totalValue * 0.3) {
          companyStatus = '🎉 Excellent Performance - Strong Profitability';
        } else if (profitLoss > totalValue * 0.15) {
          companyStatus = '📈 Good Financial Health - Profitable Operations';
        } else {
          companyStatus = '✅ Profitable - Growing Steadily';
        }
      } else if (profitLoss < 0) {
        if (profitLoss.abs() > totalValue * 0.3) {
          companyStatus = '⚠️ Critical - Operating at Loss';
        } else if (profitLoss.abs() > totalValue * 0.15) {
          companyStatus = '🔻 Concerning - Negative Profit Margin';
        } else {
          companyStatus = '📉 Loss Period - Needs Attention';
        }
      } else {
        companyStatus = '➖ Break Even - Monitor Closely';
      }

      // Sort categories by total (highest first) and take top 10
      final sortedCategories = categoryTotals.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final topCategories = Map.fromEntries(sortedCategories.take(10));

      if (mounted) {
        setState(() {
          _currencySymbol = currencySym;
          _todayAdjustments = todayAdjustments;
          _weekAdjustments = weekAdjustments;
          _monthAdjustments = monthAdjustments;
          _todayAdjustmentCount = todayCnt;
          _weekAdjustmentCount = weekCnt;
          _totalInventoryValue = totalValue;
          _lowStockValue = lowStockVal;
          _growthRate = growth;
          _dailyAdjustmentSpots = dailySpots;
          _hourlyAdjustmentSpots = hourlySpots;
          _categoryData = topCategories;
          _topProducts = top5;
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
                        text: 'Inventory Dashboard',
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w400,
                            color: Ace.dark(context)
                                ? const Color(0xFF8FB8D8)
                                : Ace.title)),
                    TextSpan(
                        text: '  »  stock, adjustments & valuation',
                        style:
                            TextStyle(fontSize: 13, color: Ace.muted(context))),
                  ]),
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      _companyStatusTagline.isEmpty
                          ? 'Analyzing inventory performance...'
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
                // Today Adjustments Card
                _buildMetricCard(
                  theme,
                  'Today Adjustments',
                  '$_currencySymbol${_todayAdjustments.toStringAsFixed(2)}',
                  '$_todayAdjustmentCount activities',
                  Icons.today,
                  Colors.green,
                  width: 180,
                  height: 115,
                ),

                // Week Adjustments Card
                _buildMetricCard(
                  theme,
                  'Week Adjustments',
                  '$_currencySymbol${_weekAdjustments.toStringAsFixed(2)}',
                  '$_weekAdjustmentCount activities',
                  Icons.calendar_view_week,
                  Colors.blue,
                  width: 180,
                  height: 115,
                ),

                // Inventory Value Card
                _buildMetricCard(
                  theme,
                  'Total Inventory',
                  '$_currencySymbol${_totalInventoryValue.toStringAsFixed(2)}',
                  '${_growthRate >= 0 ? '+' : ''}${_growthRate.toStringAsFixed(1)}%',
                  Icons.inventory_2,
                  Colors.purple,
                  width: 180,
                  height: 115,
                ),

                // Low Stock Value Card
                _buildMetricCard(
                  theme,
                  'Low Stock Value',
                  '$_currencySymbol${_lowStockValue.toStringAsFixed(2)}',
                  'Needs attention',
                  Icons.warning,
                  Colors.orange,
                  width: 180,
                  height: 115,
                ),

                // Daily Adjustment Trend Chart
                _buildChartCard(
                  theme,
                  '7-Day Adjustment Trend',
                  _buildLineChart(_dailyAdjustmentSpots, Colors.blue),
                  width: 380,
                  height: 200,
                ),

                // Hourly Adjustments Chart
                _buildChartCard(
                  theme,
                  '24-Hour Adjustments',
                  _buildBarChart(_hourlyAdjustmentSpots),
                  width: 380,
                  height: 200,
                ),

                // Categories Distribution Pie Chart
                _buildChartCard(
                  theme,
                  'Inventory by Category',
                  _buildCategoriesPieChart(),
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

  Widget _buildCategoriesPieChart() {
    if (_categoryData.isEmpty) {
      return const Center(
        child: Text(
          'No category data available',
          style: TextStyle(fontSize: 11, color: Colors.grey),
        ),
      );
    }

    final total = _categoryData.values.reduce((a, b) => a + b);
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
            _categoryData.entries.take(8).toList().asMap().entries.map((entry) {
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
          Text(
            'Top Products by Value',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: theme.textTheme.titleLarge?.color,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _topProducts.isEmpty
                ? const Center(
                    child: Text(
                      'No products available',
                      style: TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    itemCount: _topProducts.length,
                    itemBuilder: (context, index) {
                      final product = _topProducts[index];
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
                                    product['name'] ?? '',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w500,
                                      color: theme.textTheme.bodyLarge?.color,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    '$_currencySymbol${(product['value'] as double).toStringAsFixed(2)} • Stock: ${product['stock']}',
                                    style: TextStyle(
                                      fontSize: 9,
                                      color: theme.textTheme.bodyMedium?.color,
                                    ),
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
            'Recent Activities',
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
                              activity['type'] == 'Adjustment'
                                  ? Icons.tune
                                  : Icons.swap_horiz,
                              size: 16,
                              color: activity['type'] == 'Adjustment'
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
                                    '${activity['product']} • Qty: ${activity['quantity']} • ${date.day}/${date.month}/${date.year}',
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
