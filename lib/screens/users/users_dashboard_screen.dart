import 'dart:async';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../services/user_management_service.dart';
import '../../services/activity_log_service.dart';
import '../../services/settings_service.dart';
import '../../services/account_management_service.dart';
import '../../models/account.dart';
import '../../widgets/shimmer_loading.dart';
import 'package:point_of_sale/widgets/ace_widgets.dart';
import 'package:point_of_sale/theme/ace.dart';

class UsersDashboardScreen extends StatefulWidget {
  const UsersDashboardScreen({super.key});

  @override
  State<UsersDashboardScreen> createState() => _UsersDashboardScreenState();
}

class _UsersDashboardScreenState extends State<UsersDashboardScreen> {
  Timer? _updateTimer;
  bool _isLoading = true;
  bool _isFirstLoad = true;

  // Metrics
  int _totalUsers = 0;
  int _totalRoles = 0;
  int _totalActivityLogs = 0;
  int _activeUsers = 0;
  double _growthRate = 0.0;

  // Chart data
  List<FlSpot> _dailyActivitySpots = [];
  List<FlSpot> _hourlyActivitySpots = [];
  Map<String, double> _roleDistribution = {}; // Role name -> user count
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
      await UserManagementService.refreshFromFiles();
      await ActivityLogService
          .initialize(); // ActivityLogService already reloads from file on each getAllLogs call
      await AccountManagementService.refreshFromFiles();

      if (!mounted) return;

      final users = UserManagementService.getUsers();
      final roles = UserManagementService.getRoles();
      final activityLogs = await ActivityLogService.getAllLogs();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final weekStart = today.subtract(Duration(days: now.weekday - 1));

      // Calculate metrics
      int activeUsers = 0;
      Map<String, int> roleDist = {};
      Map<int, int> hourlyActivities = {};
      Map<DateTime, int> dailyActivities = {};

      // Helper function to check if date is same or after (normalized to day level)
      bool isSameOrAfter(DateTime date1, DateTime date2) {
        final d1 = DateTime(date1.year, date1.month, date1.day);
        final d2 = DateTime(date2.year, date2.month, date2.day);
        return d1.isAfter(d2) ||
            (d1.year == d2.year && d1.month == d2.month && d1.day == d2.day);
      }

      // Process users
      for (var user in users) {
        if (user.isActive == true) {
          activeUsers++;
        }

        // Role distribution
        if (user.roleId != null) {
          final role = UserManagementService.getRoleById(user.roleId!);
          if (role != null) {
            roleDist[role.name] = (roleDist[role.name] ?? 0) + 1;
          }
        }
      }

      // Process activity logs
      int currentWeekCount = 0;
      int lastWeekCount = 0;
      final lastWeekStart = weekStart.subtract(const Duration(days: 7));

      for (var log in activityLogs) {
        final logDateTime = log.timestamp;
        final logDate = DateTime(
          logDateTime.year,
          logDateTime.month,
          logDateTime.day,
        );

        // Hourly activities (last 24 hours)
        if (logDateTime.isAfter(now.subtract(const Duration(hours: 24)))) {
          final hour = logDateTime.hour;
          hourlyActivities[hour] = (hourlyActivities[hour] ?? 0) + 1;
        }

        // Daily activities (last 7 days)
        final sevenDaysAgo = today.subtract(const Duration(days: 7));
        if (isSameOrAfter(logDate, sevenDaysAgo)) {
          dailyActivities[logDate] = (dailyActivities[logDate] ?? 0) + 1;
        }

        // Week counts for growth calculation
        if (isSameOrAfter(logDate, weekStart)) {
          currentWeekCount++;
        } else if (isSameOrAfter(logDate, lastWeekStart) &&
            logDate.isBefore(weekStart)) {
          lastWeekCount++;
        }
      }

      // Calculate growth rate
      final growth = lastWeekCount > 0
          ? ((currentWeekCount - lastWeekCount) / lastWeekCount * 100)
          : 0.0;

      // Build chart data
      final dailySpots = <FlSpot>[];
      for (int i = 6; i >= 0; i--) {
        final date = today.subtract(Duration(days: i));
        final activities = dailyActivities[date] ?? 0;
        dailySpots.add(FlSpot((6 - i).toDouble(), activities.toDouble()));
      }

      final hourlySpots = <FlSpot>[];
      for (int i = 0; i < 24; i++) {
        final activities = hourlyActivities[i] ?? 0;
        hourlySpots.add(FlSpot(i.toDouble(), activities.toDouble()));
      }

      // Recent activities (last 5)
      final recentLogs = activityLogs
          .map((log) => {
                'action': log.action,
                'module': log.module,
                'entityName': log.entityName ?? 'N/A',
                'userName': log.userName ?? 'Unknown',
                'timestamp': log.timestamp,
              })
          .toList()
        ..sort((a, b) {
          final aTimestamp = a['timestamp'] as DateTime?;
          final bTimestamp = b['timestamp'] as DateTime?;
          if (aTimestamp == null || bTimestamp == null) return 0;
          return bTimestamp.compareTo(aTimestamp);
        });
      final recent5 = recentLogs.take(5).toList();

      // Convert role distribution to double for chart
      final roleDistDouble = <String, double>{};
      roleDist.forEach((key, value) {
        roleDistDouble[key] = value.toDouble();
      });

      // AI Insights
      String insight = '';
      String prediction = '';
      String recommendation = '';

      if (activeUsers < users.length * 0.5) {
        insight = '⚠️ Low active user ratio.';
        prediction = 'May indicate engagement issues';
        recommendation = 'Review user activity and access patterns';
      } else if (activeUsers >= users.length * 0.8) {
        insight = '✅ High user engagement and activity.';
        prediction = 'System usage is optimal';
        recommendation = 'Continue monitoring user access and security';
      } else {
        insight = '📊 Moderate user activity levels.';
        prediction = 'System usage is normal';
        recommendation = 'Monitor user engagement trends';
      }

      if (growth > 10) {
        insight += ' Activity surge: ${growth.toStringAsFixed(1)}% increase.';
      } else if (growth < -10) {
        insight += ' Activity decline: ${growth.toStringAsFixed(1)}% decrease.';
      }

      if (activityLogs.length > 10000) {
        insight += ' Large log volume - consider archival.';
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
        if (profitLoss > 10000) {
          companyStatus = '🎉 Excellent Performance - Strong Profitability';
        } else if (profitLoss > 5000) {
          companyStatus = '📈 Good Financial Health - Profitable Operations';
        } else {
          companyStatus = '✅ Profitable - Growing Steadily';
        }
      } else if (profitLoss < 0) {
        if (profitLoss.abs() > 10000) {
          companyStatus = '⚠️ Critical - Operating at Loss';
        } else if (profitLoss.abs() > 5000) {
          companyStatus = '🔻 Concerning - Negative Profit Margin';
        } else {
          companyStatus = '📉 Loss Period - Needs Attention';
        }
      } else {
        companyStatus = '➖ Break Even - Monitor Closely';
      }

      if (mounted) {
        setState(() {
          _totalUsers = users.length;
          _totalRoles = roles.length;
          _totalActivityLogs = activityLogs.length;
          _activeUsers = activeUsers;
          _growthRate = growth;
          _dailyActivitySpots = dailySpots;
          _hourlyActivitySpots = hourlySpots;
          _roleDistribution = roleDistDouble;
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
                        text: 'Users Dashboard',
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w400,
                            color: Ace.dark(context)
                                ? const Color(0xFF8FB8D8)
                                : Ace.title)),
                    TextSpan(
                        text: '  »  users, roles & activity',
                        style:
                            TextStyle(fontSize: 13, color: Ace.muted(context))),
                  ]),
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      _companyStatusTagline.isEmpty
                          ? 'Analyzing user activity...'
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
                // Total Users Card
                _buildMetricCard(
                  theme,
                  'Total Users',
                  '$_totalUsers',
                  '$_activeUsers active',
                  Icons.people,
                  Colors.blue,
                  width: 180,
                  height: 115,
                ),

                // Active Users Card
                _buildMetricCard(
                  theme,
                  'Active Users',
                  '$_activeUsers',
                  '${((_totalUsers > 0) ? (_activeUsers / _totalUsers * 100) : 0).toStringAsFixed(0)}% of total',
                  Icons.check_circle,
                  Colors.green,
                  width: 180,
                  height: 115,
                ),

                // Total Roles Card
                _buildMetricCard(
                  theme,
                  'Total Roles',
                  '$_totalRoles',
                  'Access levels',
                  Icons.badge,
                  Colors.purple,
                  width: 180,
                  height: 115,
                ),

                // Activity Logs Card
                _buildMetricCard(
                  theme,
                  'Activity Logs',
                  '$_totalActivityLogs',
                  '${_growthRate >= 0 ? '+' : ''}${_growthRate.toStringAsFixed(1)}% growth',
                  Icons.history,
                  Colors.teal,
                  width: 180,
                  height: 115,
                ),

                // 7-Day Activity Trend Chart
                _buildChartCard(
                  theme,
                  '7-Day Activity Trend',
                  _buildLineChart(_dailyActivitySpots, Colors.blue),
                  width: 380,
                  height: 200,
                ),

                // 24-Hour Activity Chart
                _buildChartCard(
                  theme,
                  '24-Hour Activity',
                  _buildBarChart(_hourlyActivitySpots),
                  width: 380,
                  height: 200,
                ),

                // Role Distribution Pie Chart
                _buildChartCard(
                  theme,
                  'Role Distribution',
                  _buildRoleDistributionPieChart(),
                  width: 280,
                  height: 200,
                ),

                // AI Insights Card
                _buildAICard(
                  theme,
                  width: 300,
                  height: 200,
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

  Widget _buildRoleDistributionPieChart() {
    if (_roleDistribution.isEmpty) {
      return const Center(
        child: Text(
          'No role data available',
          style: TextStyle(fontSize: 11, color: Colors.grey),
        ),
      );
    }

    final total = _roleDistribution.values.reduce((a, b) => a + b);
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
        sections: _roleDistribution.entries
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
        Text(emoji, style: const TextStyle(fontSize: 13)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text,
              style: TextStyle(
                  fontSize: 12, color: Ace.text(context), height: 1.4)),
        ),
      ],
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
          Row(
            children: [
              const Icon(Icons.history, size: 16, color: Colors.teal),
              const SizedBox(width: 6),
              Text(
                'Recent Activities',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: theme.textTheme.titleLarge?.color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _recentActivities.isEmpty
                ? const Center(
                    child: Text(
                      'No recent activities',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey,
                      ),
                    ),
                  )
                : ListView.builder(
                    itemCount: _recentActivities.length,
                    itemBuilder: (context, index) {
                      final activity = _recentActivities[index];
                      final timestamp = activity['timestamp'] as DateTime;
                      final timeAgo = _getTimeAgo(timestamp);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              margin: const EdgeInsets.only(top: 4, right: 8),
                              decoration: const BoxDecoration(
                                color: Colors.teal,
                                shape: BoxShape.circle,
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${activity['action']} - ${activity['entityName']}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: theme.textTheme.bodyLarge?.color,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${activity['userName']} • ${activity['module']} • $timeAgo',
                                    style: TextStyle(
                                      fontSize: 9,
                                      color: theme.textTheme.bodyMedium?.color
                                          ?.withValues(alpha: 0.6),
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

  String _getTimeAgo(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else {
      return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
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
              ],
            ),
          ],
        ),
      ),
    );
  }
}
