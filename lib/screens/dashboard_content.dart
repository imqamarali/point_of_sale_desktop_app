import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/activity_log.dart';
import '../models/user.dart';
import '../providers/navigation_provider.dart';
import '../providers/session_provider.dart';
import '../services/activity_log_service.dart';
import '../services/crm_management_service.dart';
import '../services/dashboard_metrics.dart';
import '../services/inventory_management_service.dart';
import '../services/sales_management_service.dart';
import '../services/settings_service.dart';
import '../services/user_management_service.dart';
import '../theme/ace.dart';

// Palette (matches the admin-panel reference style).
const _green = Color(0xFF28A745);
const _red = Color(0xFFE74C3C);
const _blue = Color(0xFF2E7BCF);
const _orange = Color(0xFFF39C12);
const _purple = Color(0xFF8E44AD);
const _teal = Color(0xFF17A2B8);
const _pink = Color(0xFFD63384);
const _grey = Color(0xFF8A94A6);

/// Home dashboard: live business overview built from the local database.
class DashboardContent extends StatefulWidget {
  const DashboardContent({super.key});

  @override
  State<DashboardContent> createState() => _DashboardContentState();
}

class _DashboardContentState extends State<DashboardContent> {
  DashboardPeriod _period = DashboardPeriod.month;
  DashboardMetrics? _metrics;
  String _currency = 'Rs';
  bool _loading = true;
  String? _error;

  // Raw data, so switching period does not re-read files.
  Map<String, List<dynamic>>? _raw;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await SettingsService.initializeSystemConfiguration();
      _currency = SettingsService.getDefaultCurrency()?.currencySymbol ?? 'Rs';

      // Read-only refresh: never seeds demo data into empty files.
      await Future.wait([
        SalesManagementService.refreshFromFiles(),
        InventoryManagementService.refreshFromFiles(),
        CrmManagementService.refreshFromFiles(),
      ]);

      List<ActivityLog> activity = const [];
      try {
        activity = await ActivityLogService.getAllLogs();
      } catch (_) {}

      _raw = {
        'pos': SalesManagementService.getPosBillings(),
        'inv': SalesManagementService.getSalesInvoices(),
        'ret': SalesManagementService.getSalesReturns(),
        'prod': InventoryManagementService.getProducts(),
        'cust': CrmManagementService.getCustomers(),
        'act': activity,
      };
      if (!mounted) return;
      setState(() {
        _metrics = _compute();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  DashboardMetrics _compute() => DashboardMetrics.compute(
        posBillings: _raw!['pos']!.cast(),
        invoices: _raw!['inv']!.cast(),
        returns: _raw!['ret']!.cast(),
        products: _raw!['prod']!.cast(),
        customers: _raw!['cust']!.cast(),
        activity: _raw!['act']!.cast(),
        period: _period,
      );

  void _setPeriod(DashboardPeriod p) {
    if (_raw == null) return;
    setState(() {
      _period = p;
      _metrics = _compute();
    });
  }

  void _go(String route) =>
      Provider.of<NavigationProvider>(context, listen: false)
          .setCurrentRoute(route);

  bool _canView(User? user, String route) =>
      UserManagementService.hasRoutePermissionType(user, route, 'view');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = Provider.of<SessionProvider>(context).currentUser;

    if (_loading && _metrics == null) {
      return Container(
        color: theme.scaffoldBackgroundColor,
        alignment: Alignment.center,
        child: const CircularProgressIndicator(),
      );
    }
    if (_error != null && _metrics == null) {
      return _ErrorState(message: _error!, onRetry: _load);
    }

    final m = _metrics!;
    final f = _Fmt(_currency);

    return Container(
      color: _pageBg(theme),
      child: RefreshIndicator(
        onRefresh: _load,
        child: LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          final pad = w < 600 ? 10.0 : 16.0;
          final kpiCols = w >= 960 ? 6 : (w >= 700 ? 3 : (w >= 420 ? 2 : 1));
          final tileCols = w >= 1150 ? 8 : (w >= 600 ? 4 : 2);
          final wide = w >= 960;
          final mid = w >= 760;
          // Approximate inner width of a chart panel in the 5/4/3 row.
          double chartW(int flex) =>
              (wide ? (w - 2 * pad - 20) * flex / 12 : w - 2 * pad) - 24;

          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(pad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(
                  metrics: m,
                  period: _period,
                  onPeriod: _setPeriod,
                  loading: _loading,
                  onRefresh: _load,
                  onNewSale: _canView(user, '/sales/pos')
                      ? () => _go('/sales/pos')
                      : null,
                  compact: w < 900,
                ),
                const SizedBox(height: 12),
                _Grid(columns: kpiCols, gap: 10, children: [
                  _KpiCard(
                    label: 'Sales',
                    value: f.money(m.sales),
                    icon: Icons.arrow_circle_down,
                    color: _green,
                    change: m.salesChange,
                    tail: '${m.orders} orders',
                    onTap: () => _go('/sales/pos'),
                  ),
                  _KpiCard(
                    label: 'Returns',
                    value: f.money(m.returns),
                    icon: Icons.arrow_circle_up,
                    color: _red,
                    change: m.returnsChange,
                    invertChange: true,
                    tail: '${m.returnCount} returns',
                    onTap: () => _go('/sales/return'),
                  ),
                  _KpiCard(
                    label: 'Net Sales',
                    value: f.money(m.netSales),
                    icon: Icons.swap_horiz,
                    color: _blue,
                    change: m.netChange,
                    tail: 'prev ${f.compact(m.previousNetSales)}',
                  ),
                  _KpiCard(
                    label: 'Avg. Order',
                    value: f.money(m.averageOrder),
                    icon: Icons.receipt_long,
                    color: _purple,
                    change: m.averageChange,
                    tail: '${m.posCount} POS · ${m.invoiceCount} inv.',
                  ),
                  _KpiCard(
                    label: 'Receivables',
                    value: f.money(m.outstandingInvoices),
                    icon: Icons.hourglass_bottom,
                    color: _orange,
                    sub: [
                      _Span('${m.outstandingInvoiceCount} unpaid'),
                      const _Span(' · '),
                      _Span('${m.overdueInvoiceCount} overdue',
                          color: m.overdueInvoiceCount > 0 ? _red : null),
                    ],
                    onTap: () => _go('/sales/invoice'),
                  ),
                  _KpiCard(
                    label: 'Stock Value',
                    value: f.money(m.inventoryRetailValue),
                    icon: Icons.inventory_2,
                    color: _teal,
                    sub: [
                      _Span('cost ${f.compact(m.inventoryCostValue)}'),
                      const _Span(' · '),
                      _Span('${m.activeProducts} items'),
                    ],
                    onTap: () => _go('/inventory/reports/valuation'),
                  ),
                ]),
                const SizedBox(height: 10),
                _Grid(columns: tileCols, gap: 10, children: [
                  _StatTile('POS Bills', m.posCount, m.orders, _red,
                      onTap: () => _go('/sales/pos')),
                  _StatTile('Sales Invoices', m.invoiceCount, m.orders, _orange,
                      onTap: () => _go('/sales/invoice')),
                  _StatTile(
                      'Products', m.activeProducts, m.totalProducts, _blue,
                      onTap: () => _go('/inventory/products')),
                  _StatTile(
                      'Low Stock', m.lowStockCount, m.activeProducts, _orange,
                      onTap: () => _go('/inventory/reports/low-stock')),
                  _StatTile(
                      'Out of Stock', m.outOfStockCount, m.activeProducts, _red,
                      onTap: () => _go('/inventory/reports/low-stock')),
                  _StatTile(
                      'Customers', m.activeCustomers, m.totalCustomers, _green,
                      onTap: () => _go('/crm/customers')),
                  _InOutTile(
                      icon: Icons.today,
                      label: 'Today',
                      count: m.todayOrders,
                      amount: f.compact(m.todaySales)),
                  _InOutTile(
                      icon: Icons.date_range,
                      label: '7 days',
                      count: m.weekOrders,
                      amount: f.compact(m.weekSales)),
                ]),
                const SizedBox(height: 10),
                _Row(
                  wide: wide,
                  flex: const [5, 4, 3],
                  children: [
                    _Panel(
                      icon: Icons.bar_chart,
                      title: 'Sales vs Returns',
                      caption:
                          '12 months to ${_monthsShort[m.monthlySeries.last.start.month - 1]} ${m.monthlySeries.last.start.year}',
                      child: _MonthlyChart(
                          data: m.monthlySeries, f: f, width: chartW(5)),
                    ),
                    _Panel(
                      icon: Icons.show_chart,
                      title: 'This period',
                      caption: switch (m.period) {
                        DashboardPeriod.today => 'hour by hour',
                        DashboardPeriod.year => 'month by month',
                        _ => 'day by day',
                      },
                      child: _PeriodChart(metrics: m, f: f, width: chartW(4)),
                    ),
                    _Panel(
                      icon: Icons.checklist,
                      title: 'Action queues',
                      badge: _queueTotal(m),
                      child: _Queues(metrics: m, onTap: _go),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _Row(
                  wide: mid,
                  flex: const [4, 3, 4],
                  children: [
                    _Panel(
                      icon: Icons.leaderboard,
                      title: 'Top products',
                      caption: m.period.label.toLowerCase(),
                      action: 'all',
                      onAction: () => _go('/inventory/reports/stock'),
                      child: _RankedBars(
                          items: m.topProducts,
                          f: f,
                          unit: 'sold',
                          empty: 'No product sales in this period'),
                    ),
                    _Panel(
                      icon: Icons.credit_card,
                      title: 'By payment mode',
                      child: _PaymentModes(data: m.paymentMethods, f: f),
                    ),
                    _Panel(
                      icon: Icons.people_alt,
                      title: 'Top customers',
                      caption: '${m.newCustomers} new',
                      action: 'all',
                      onAction: () => _go('/crm/customers'),
                      child: _RankedBars(
                          items: m.topCustomers,
                          f: f,
                          unit: 'orders',
                          empty: 'No named-customer sales in this period'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _Row(
                  wide: wide,
                  flex: const [5, 3, 3],
                  children: [
                    _Panel(
                      icon: Icons.receipt,
                      title: 'Recent transactions',
                      action: 'all',
                      onAction: () => _go('/sales/invoice'),
                      child: _RecentSales(
                          sales: m.recentSales,
                          f: f,
                          compact: w < 700,
                          onTap: (s) => _go(s.type == 'POS'
                              ? '/sales/pos'
                              : '/sales/invoice')),
                    ),
                    _Panel(
                      icon: Icons.warning_amber,
                      title: 'Stock alerts',
                      badge: m.lowStockCount,
                      action: 'report',
                      onAction: () => _go('/inventory/reports/low-stock'),
                      child: _StockAlerts(metrics: m),
                    ),
                    _Panel(
                      icon: Icons.history,
                      title: 'Recent activity',
                      action: _canView(user, '/users/logs') ? 'logs' : null,
                      onAction: () => _go('/users/logs'),
                      child: _ActivityList(items: m.recentActivity),
                    ),
                  ],
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  int _queueTotal(DashboardMetrics m) =>
      m.pendingReturns +
      m.overdueInvoiceCount +
      m.outstandingInvoiceCount +
      m.draftInvoiceCount +
      m.lowStockCount +
      m.inactiveProducts;
}

// ---------------------------------------------------------------------------
// Formatting
// ---------------------------------------------------------------------------

class _Fmt {
  final String symbol;
  _Fmt(this.symbol);

  String number(num v) {
    final neg = v < 0;
    final s = v.abs().round().toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return '${neg ? '-' : ''}$b';
  }

  String money(double v) {
    if (v == 0) return '0';
    final whole = number(v.truncateToDouble());
    final cents = ((v.abs() - v.abs().truncateToDouble()) * 100).round();
    if (cents == 0 || v.abs() >= 100000) return '$symbol $whole';
    return '$symbol $whole.${cents.toString().padLeft(2, '0')}';
  }

  /// South-Asian compact units (K / Lac / Cr), as in the reference design.
  String units(double v) {
    final a = v.abs();
    String t(double x) =>
        x == x.roundToDouble() ? x.toStringAsFixed(0) : x.toStringAsFixed(2);
    if (a >= 1e7) return '${t(v / 1e7)} Cr';
    if (a >= 1e5) return '${t(v / 1e5)} Lac';
    if (a >= 1e3) return '${t(v / 1e3)}K';
    return t(v);
  }

  String compact(double v) => v == 0 ? '0' : '$symbol ${units(v)}';
}

const _monthsShort = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec'
];

String _d2(int n) => n.toString().padLeft(2, '0');
String _dayMon(DateTime d) => '${_d2(d.day)} ${_monthsShort[d.month - 1]}';
String _dayMonYear(DateTime d) => '${_dayMon(d)} ${d.year}';
String _dayMonYY(DateTime d) =>
    '${_dayMon(d)} ${(d.year % 100).toString().padLeft(2, '0')}';

String _ago(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'just now';
  if (d.inMinutes < 60) return '${d.inMinutes}m ago';
  if (d.inHours < 24) return '${d.inHours}h ago';
  if (d.inDays < 7) return '${d.inDays}d ago';
  return _dayMon(t);
}

// ---------------------------------------------------------------------------
// Theme helpers
// ---------------------------------------------------------------------------

bool _dark(ThemeData t) => t.brightness == Brightness.dark;

Color _pageBg(ThemeData t) =>
    _dark(t) ? t.scaffoldBackgroundColor : Colors.white;

Color _panelBg(ThemeData t) =>
    _dark(t) ? const Color(0xFF1C1D21) : Colors.white;

Color _border(ThemeData t) =>
    _dark(t) ? const Color(0xFF34363C) : const Color(0xFFCCCCCC);

Color _text(ThemeData t) =>
    _dark(t) ? const Color(0xFFE8EAED) : const Color(0xFF2B2F36);

Color _muted(ThemeData t) =>
    _dark(t) ? const Color(0xFF9AA0A6) : const Color(0xFF7A828E);

Color _track(ThemeData t) =>
    _dark(t) ? const Color(0xFF2E3036) : const Color(0xFFE9ECEF);

// ---------------------------------------------------------------------------
// Layout
// ---------------------------------------------------------------------------

class _Grid extends StatelessWidget {
  final int columns;
  final double gap;
  final List<Widget> children;
  const _Grid(
      {required this.columns, required this.gap, required this.children});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      final slice = children.sublist(i, math.min(i + columns, children.length));
      rows.add(IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var j = 0; j < columns; j++) ...[
              if (j > 0) SizedBox(width: gap),
              Expanded(child: j < slice.length ? slice[j] : const SizedBox()),
            ],
          ],
        ),
      ));
    }
    return Column(children: [
      for (var i = 0; i < rows.length; i++) ...[
        if (i > 0) SizedBox(height: gap),
        rows[i],
      ],
    ]);
  }
}

class _Row extends StatelessWidget {
  final bool wide;
  final List<int> flex;
  final List<Widget> children;
  const _Row({required this.wide, required this.flex, required this.children});

  @override
  Widget build(BuildContext context) {
    if (!wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            children[i],
          ],
        ],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(flex: flex[i], child: children[i]),
          ],
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? caption;
  final String? action;
  final VoidCallback? onAction;
  final int? badge;
  final Widget child;

  const _Panel({
    required this.icon,
    required this.title,
    required this.child,
    this.caption,
    this.action,
    this.onAction,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: _panelBg(t),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: _border(t)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
            decoration: BoxDecoration(gradient: Ace.headerGradient(context)),
            child: Row(children: [
              Icon(icon, size: 15, color: Ace.widgetTitle),
              const SizedBox(width: 6),
              Expanded(
                child: Text(title,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        color: _dark(t)
                            ? const Color(0xFF8FB8D8)
                            : Ace.widgetTitle)),
              ),
              if (caption != null)
                Text(caption!,
                    style: TextStyle(fontSize: 11.5, color: _muted(t))),
              if (badge != null) _Badge(badge!, color: _orange),
              if (action != null)
                InkWell(
                  onTap: onAction,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Text('$action ›',
                        style: TextStyle(fontSize: 11.5, color: _muted(t))),
                  ),
                ),
            ]),
          ),
          Divider(height: 1, color: _border(t)),
          Padding(
            padding: const EdgeInsets.all(12),
            child: child,
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final int count;
  final Color color;
  const _Badge(this.count, {required this.color});

  @override
  Widget build(BuildContext context) {
    final c = count == 0 ? _grey : color;
    return Container(
      constraints: const BoxConstraints(minWidth: 22),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration:
          BoxDecoration(color: c, borderRadius: BorderRadius.circular(10)),
      child: Text('$count',
          textAlign: TextAlign.center,
          style: const TextStyle(
              fontSize: 11, color: Colors.white, fontWeight: FontWeight.w600)),
    );
  }
}

class _Empty extends StatelessWidget {
  final String text;
  const _Empty(this.text);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 90,
      child: Center(
        child: Text(text,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: _muted(Theme.of(context)))),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Header
// ---------------------------------------------------------------------------

class _Header extends StatelessWidget {
  final DashboardMetrics metrics;
  final DashboardPeriod period;
  final ValueChanged<DashboardPeriod> onPeriod;
  final bool loading;
  final VoidCallback onRefresh;
  final VoidCallback? onNewSale;
  final bool compact;

  const _Header({
    required this.metrics,
    required this.period,
    required this.onPeriod,
    required this.loading,
    required this.onRefresh,
    required this.onNewSale,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final r = metrics.range, p = metrics.previousRange;
    final sameDay = r.start == r.lastDay;

    final title = Text.rich(
      TextSpan(children: [
        TextSpan(
            text: 'Sales Dashboard',
            style: TextStyle(
                fontSize: 21, fontWeight: FontWeight.w600, color: _text(t))),
        TextSpan(
            text: '  »  sales, stock, customers & receivables',
            style: TextStyle(fontSize: 13, color: _muted(t))),
      ]),
    );

    final controls = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: _panelBg(t),
            border: Border.all(color: _border(t)),
            borderRadius: BorderRadius.circular(3),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<DashboardPeriod>(
              value: period,
              isDense: true,
              dropdownColor: _panelBg(t),
              style: TextStyle(fontSize: 13, color: _text(t)),
              icon: const Icon(Icons.keyboard_arrow_down, size: 18),
              items: [
                for (final p in DashboardPeriod.values)
                  DropdownMenuItem(value: p, child: Text(p.label)),
              ],
              onChanged: (v) => v == null ? null : onPeriod(v),
            ),
          ),
        ),
        Text.rich(TextSpan(children: [
          TextSpan(
              text: sameDay
                  ? _dayMonYear(r.start)
                  : '${_dayMonYear(r.start)} – ${_dayMonYear(r.lastDay)}',
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w600, color: _text(t))),
          TextSpan(
              text: p.start == p.lastDay
                  ? ' · vs ${_dayMonYY(p.start)}'
                  : ' · vs ${_dayMon(p.start)} – ${_dayMonYY(p.lastDay)}',
              style: TextStyle(fontSize: 12, color: _muted(t))),
        ])),
        SizedBox(
          height: 34,
          width: 34,
          child: IconButton(
            tooltip: 'Reload data',
            padding: EdgeInsets.zero,
            onPressed: loading ? null : onRefresh,
            icon: loading
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Icon(Icons.sync, size: 18, color: _muted(t)),
          ),
        ),
        if (onNewSale != null)
          SizedBox(
            height: 34,
            child: FilledButton.icon(
              onPressed: onNewSale,
              icon: const Icon(Icons.add, size: 16),
              label: const Text('New Sale', style: TextStyle(fontSize: 13)),
              style: FilledButton.styleFrom(
                backgroundColor: _green,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(3)),
              ),
            ),
          ),
      ],
    );

    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [title, const SizedBox(height: 10), controls],
      );
    }
    return Row(children: [Expanded(child: title), controls]);
  }
}

// ---------------------------------------------------------------------------
// KPI cards & stat tiles
// ---------------------------------------------------------------------------

class _Span {
  final String text;
  final Color? color;
  const _Span(this.text, {this.color});
}

class _KpiCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final double? change;
  final bool invertChange;
  final String? tail;
  final List<_Span>? sub;
  final VoidCallback? onTap;

  const _KpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.change,
    this.invertChange = false,
    this.tail,
    this.sub,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final spans = <InlineSpan>[];
    if (sub != null) {
      for (final s in sub!) {
        spans.add(TextSpan(
            text: s.text, style: TextStyle(color: s.color ?? _muted(t))));
      }
    } else {
      if (change != null) {
        final up = change! >= 0;
        final good = invertChange ? !up : up;
        final c = good ? _green : _red;
        spans.add(TextSpan(
            text: '${up ? '▲' : '▼'} ',
            style: TextStyle(color: c, fontSize: 9)));
        spans.add(TextSpan(
            text:
                '${change!.abs() >= 1000 ? '999+' : change!.abs().toStringAsFixed(1)}%',
            style: TextStyle(color: c, fontWeight: FontWeight.w600)));
        spans.add(
            TextSpan(text: ' vs previous', style: TextStyle(color: _muted(t))));
      } else {
        spans.add(TextSpan(
            text: 'no previous data', style: TextStyle(color: _muted(t))));
      }
      if (tail != null) {
        spans.add(TextSpan(text: ' · ', style: TextStyle(color: _muted(t))));
        spans.add(TextSpan(text: tail, style: const TextStyle(color: _blue)));
      }
    }

    return Material(
      color: _panelBg(t),
      borderRadius: BorderRadius.circular(4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: _border(t)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 3, color: color),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(11, 10, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(
                          child: Text(label.toUpperCase(),
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 11.5,
                                  letterSpacing: 0.3,
                                  fontWeight: FontWeight.w600,
                                  color: _muted(t))),
                        ),
                        Icon(icon, size: 16, color: color),
                      ]),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(value,
                            style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w500,
                                color: _text(t))),
                      ),
                      const SizedBox(height: 2),
                      Text.rich(TextSpan(children: spans),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TileShell extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  const _TileShell({required this.child, this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Material(
      color: _panelBg(t),
      borderRadius: BorderRadius.circular(4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: _border(t)),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final int value;
  final int total;
  final Color color;
  final VoidCallback? onTap;
  const _StatTile(this.label, this.value, this.total, this.color, {this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return _TileShell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
                width: 8,
                height: 8,
                decoration:
                    BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Expanded(
                child: Text(label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: _muted(t)))),
            Text('$total', style: TextStyle(fontSize: 11, color: _muted(t))),
          ]),
          const SizedBox(height: 3),
          Text('$value',
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w600, color: _text(t))),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : (value / total).clamp(0, 1).toDouble(),
              minHeight: 5,
              backgroundColor: _track(t),
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _InOutTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final int count;
  final String amount;
  const _InOutTile(
      {required this.icon,
      required this.label,
      required this.count,
      required this.amount});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return _TileShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, size: 13, color: _muted(t)),
            const SizedBox(width: 5),
            Expanded(
                child: Text(label,
                    style: TextStyle(fontSize: 12, color: _muted(t)))),
          ]),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(
                TextSpan(children: [
                  TextSpan(
                      text: '$count',
                      style: const TextStyle(
                          color: _green, fontWeight: FontWeight.w700)),
                  TextSpan(
                      text: ' orders · ', style: TextStyle(color: _text(t))),
                  TextSpan(
                      text: amount,
                      style: const TextStyle(
                          color: _blue, fontWeight: FontWeight.w700)),
                ]),
                style: const TextStyle(fontSize: 14)),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Charts
// ---------------------------------------------------------------------------

class _Legend extends StatelessWidget {
  final List<(String, Color)> items;
  const _Legend(this.items);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 12,
      children: [
        for (final (label, color) in items)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 10, height: 10, color: color),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(fontSize: 11.5, color: _muted(t))),
          ]),
      ],
    );
  }
}

/// Shared axis styling for both charts.
FlTitlesData _titles(
        ThemeData t, _Fmt f, double interval, String Function(int) bottom,
        {int every = 1}) =>
    FlTitlesData(
      topTitles: const AxisTitles(),
      rightTitles: const AxisTitles(),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 46,
          interval: interval,
          getTitlesWidget: (v, meta) => Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Text(f.units(v),
                textAlign: TextAlign.right,
                style: TextStyle(fontSize: 10.5, color: _muted(t))),
          ),
        ),
      ),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 22,
          interval: 1,
          getTitlesWidget: (v, meta) {
            final i = v.round();
            if ((v - i).abs() > 0.01 || i % every != 0) return const SizedBox();
            return Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(bottom(i),
                  style: TextStyle(fontSize: 10.5, color: _muted(t))),
            );
          },
        ),
      ),
    );

/// Round an axis bound up to a "nice" number.
double _niceMax(double v) {
  if (v <= 0) return 1;
  final p = math.pow(10, (math.log(v) / math.ln10).floor()).toDouble();
  for (final m in [1, 2, 2.5, 5, 10]) {
    if (v <= m * p) return m * p;
  }
  return 10 * p;
}

class _MonthlyChart extends StatelessWidget {
  final List<SeriesPoint> data;
  final _Fmt f;
  final double width; // approximate chart width, for label density
  const _MonthlyChart(
      {required this.data, required this.f, required this.width});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final hi =
        data.fold(0.0, (s, d) => math.max(s, math.max(d.sales, d.returns)));
    final lo = data.fold(0.0, (s, d) => math.min(s, d.net));
    final maxY = _niceMax(hi);
    final minY = lo < 0 ? -_niceMax(-lo) : 0.0;
    final interval = (maxY - minY) / 4;
    String label(int i) => i < 0 || i >= data.length
        ? ''
        : '${_monthsShort[data[i].start.month - 1]} ${(data[i].start.year % 100)}';
    final every = width < 380 ? 3 : (width < 560 ? 2 : 1);

    final grid = FlGridData(
      drawVerticalLine: false,
      horizontalInterval: interval,
      getDrawingHorizontalLine: (_) =>
          FlLine(color: _border(t), strokeWidth: 1),
    );
    final border = FlBorderData(
        show: true,
        border: Border(
            left: BorderSide(color: _border(t)),
            bottom: BorderSide(color: _border(t))));

    return Column(children: [
      SizedBox(
        height: 210,
        child: Stack(children: [
          BarChart(BarChartData(
            minY: minY,
            maxY: maxY,
            alignment: BarChartAlignment.spaceAround,
            gridData: grid,
            borderData: border,
            titlesData: _titles(t, f, interval, label, every: every),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => t.colorScheme.inverseSurface,
                getTooltipItem: (g, gi, rod, ri) => BarTooltipItem(
                  '${label(g.x)}\n${ri == 0 ? 'Sales' : 'Returns'}: ${f.money(rod.toY)}',
                  TextStyle(
                      color: t.colorScheme.onInverseSurface, fontSize: 11),
                ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < data.length; i++)
                BarChartGroupData(x: i, barsSpace: 1, barRods: [
                  BarChartRodData(
                      toY: data[i].sales,
                      color: _green,
                      width: 7,
                      borderRadius: BorderRadius.zero),
                  BarChartRodData(
                      toY: data[i].returns,
                      color: _red,
                      width: 7,
                      borderRadius: BorderRadius.zero),
                ]),
            ],
          )),
          // Net line overlaid on the bars (same axes, invisible titles).
          IgnorePointer(
            child: LineChart(LineChartData(
              minY: minY,
              maxY: maxY,
              minX: -0.5,
              maxX: data.length - 0.5,
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 46,
                        getTitlesWidget: (_, __) => const SizedBox())),
                bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 22,
                        getTitlesWidget: (_, __) => const SizedBox())),
              ),
              lineTouchData: const LineTouchData(enabled: false),
              lineBarsData: [
                LineChartBarData(
                  spots: [
                    for (var i = 0; i < data.length; i++)
                      FlSpot(i.toDouble(), data[i].net),
                  ],
                  isCurved: true,
                  preventCurveOverShooting: true,
                  color: _blue,
                  barWidth: 2,
                  dotData: FlDotData(
                    getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                        radius: 3, color: _blue, strokeWidth: 0),
                  ),
                ),
              ],
            )),
          ),
        ]),
      ),
      const SizedBox(height: 8),
      const _Legend([('Sales', _green), ('Returns', _red), ('Net', _blue)]),
    ]);
  }
}

class _PeriodChart extends StatelessWidget {
  final DashboardMetrics metrics;
  final _Fmt f;
  final double width; // approximate chart width, for label density
  const _PeriodChart(
      {required this.metrics, required this.f, required this.width});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final data = metrics.periodSeries;
    final hi =
        data.fold(0.0, (s, d) => math.max(s, math.max(d.sales, d.returns)));
    final maxY = _niceMax(hi);
    final interval = maxY / 5;
    String label(int i) {
      if (i < 0 || i >= data.length) return '';
      final d = data[i].start;
      return switch (metrics.period) {
        DashboardPeriod.today => '${_d2(d.hour)}h',
        DashboardPeriod.year => _monthsShort[d.month - 1],
        _ => _dayMon(d),
      };
    }

    // Roughly one label per 48px of chart width.
    final every =
        math.max(1, (data.length * 48 / math.max(width - 50, 1)).ceil());
    final barW = data.length > 20 ? 3.0 : (data.length > 10 ? 6.0 : 10.0);

    return Column(children: [
      SizedBox(
        height: 210,
        child: BarChart(BarChartData(
          minY: 0,
          maxY: maxY,
          alignment: BarChartAlignment.spaceAround,
          gridData: FlGridData(
            drawVerticalLine: false,
            horizontalInterval: interval,
            getDrawingHorizontalLine: (_) =>
                FlLine(color: _border(t), strokeWidth: 1),
          ),
          borderData: FlBorderData(
              show: true,
              border: Border(
                  left: BorderSide(color: _border(t)),
                  bottom: BorderSide(color: _border(t)))),
          titlesData: _titles(t, f, interval, label, every: every),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => t.colorScheme.inverseSurface,
              getTooltipItem: (g, gi, rod, ri) => BarTooltipItem(
                '${label(g.x)}\n${ri == 0 ? 'Sales' : 'Returns'}: ${f.money(rod.toY)}',
                TextStyle(color: t.colorScheme.onInverseSurface, fontSize: 11),
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < data.length; i++)
              BarChartGroupData(x: i, barsSpace: 1, barRods: [
                BarChartRodData(
                    toY: data[i].sales,
                    color: _green,
                    width: barW,
                    borderRadius: BorderRadius.zero),
                BarChartRodData(
                    toY: data[i].returns,
                    color: _red,
                    width: barW,
                    borderRadius: BorderRadius.zero),
              ]),
          ],
        )),
      ),
      const SizedBox(height: 8),
      const _Legend([('Sales', _green), ('Returns', _red)]),
    ]);
  }
}

// ---------------------------------------------------------------------------
// Lists
// ---------------------------------------------------------------------------

class _Queues extends StatelessWidget {
  final DashboardMetrics metrics;
  final void Function(String) onTap;
  const _Queues({required this.metrics, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final m = metrics;
    final rows = <(IconData, Color, String, int, Color, String)>[
      (
        Icons.assignment_return,
        _blue,
        'Returns to approve',
        m.pendingReturns,
        _orange,
        '/sales/return'
      ),
      (
        Icons.schedule,
        _red,
        'Overdue invoices',
        m.overdueInvoiceCount,
        _red,
        '/sales/invoice'
      ),
      (
        Icons.request_quote,
        _orange,
        'Unpaid invoices',
        m.outstandingInvoiceCount,
        _orange,
        '/sales/invoice'
      ),
      (
        Icons.edit_note,
        _grey,
        'Draft invoices',
        m.draftInvoiceCount,
        _blue,
        '/sales/invoice'
      ),
      (
        Icons.remove_shopping_cart,
        _red,
        'Out of stock',
        m.outOfStockCount,
        _red,
        '/inventory/reports/low-stock'
      ),
      (
        Icons.trending_down,
        _orange,
        'Below minimum stock',
        m.lowStockCount - m.outOfStockCount,
        _orange,
        '/inventory/reports/low-stock'
      ),
      (
        Icons.inventory,
        _purple,
        'Inactive products',
        m.inactiveProducts,
        _grey,
        '/inventory/products'
      ),
      (
        Icons.person_off,
        _pink,
        'Inactive customers',
        m.totalCustomers - m.activeCustomers,
        _grey,
        '/crm/customers'
      ),
    ];
    return Column(children: [
      for (final (icon, color, label, count, badge, route) in rows)
        InkWell(
          onTap: () => onTap(route),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              CircleAvatar(
                radius: 11,
                backgroundColor: color.withValues(alpha: 0.85),
                child: Icon(icon, size: 12, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: _text(t)))),
              _Badge(count, color: badge),
            ]),
          ),
        ),
    ]);
  }
}

class _RankedBars extends StatelessWidget {
  final List<RankedItem> items;
  final _Fmt f;
  final String unit;
  final String empty;
  const _RankedBars(
      {required this.items,
      required this.f,
      required this.unit,
      required this.empty});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    if (items.isEmpty) return _Empty(empty);
    final max = items.first.amount;
    return Column(children: [
      for (var i = 0; i < items.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(
                    child: Text(items[i].name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, color: _blue))),
                Text('${items[i].count} $unit · ',
                    style: TextStyle(fontSize: 11.5, color: _muted(t))),
                Text(f.money(items[i].amount),
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _text(t))),
              ]),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: max == 0 ? 0 : items[i].amount / max,
                  minHeight: 5,
                  backgroundColor: _track(t),
                  color: const Color(0xFF2C6E9B),
                ),
              ),
            ],
          ),
        ),
    ]);
  }
}

const _modeColors = [_green, _blue, _orange, _purple, _teal, _pink, _red];

class _PaymentModes extends StatelessWidget {
  final Map<String, double> data;
  final _Fmt f;
  const _PaymentModes({required this.data, required this.f});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    if (data.isEmpty) return const _Empty('No data');
    final total = data.values.fold(0.0, (s, v) => s + v);
    final entries = data.entries.toList();
    return Column(children: [
      SizedBox(
        height: 120,
        child: PieChart(PieChartData(
          sectionsSpace: 2,
          centerSpaceRadius: 32,
          sections: [
            for (var i = 0; i < entries.length; i++)
              PieChartSectionData(
                value: entries[i].value,
                color: _modeColors[i % _modeColors.length],
                radius: 22,
                showTitle: false,
              ),
          ],
        )),
      ),
      const SizedBox(height: 10),
      for (var i = 0; i < entries.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Row(children: [
            Container(
                width: 9,
                height: 9,
                color: _modeColors[i % _modeColors.length]),
            const SizedBox(width: 6),
            Expanded(
                child: Text(entries[i].key,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: _text(t)))),
            Text(
                '${(total == 0 ? 0 : entries[i].value / total * 100).toStringAsFixed(0)}% · ',
                style: TextStyle(fontSize: 11.5, color: _muted(t))),
            Text(f.money(entries[i].value),
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: _text(t))),
          ]),
        ),
    ]);
  }
}

class _StatusPill extends StatelessWidget {
  final String status;
  const _StatusPill(this.status);

  @override
  Widget build(BuildContext context) {
    final color = switch (status.toLowerCase()) {
      'completed' || 'paid' || 'approved' => _green,
      'pending' || 'sent' => _orange,
      'overdue' || 'cancelled' || 'rejected' => _red,
      _ => _grey,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration:
          BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
      child: Text(status,
          style: const TextStyle(
              fontSize: 10.5,
              color: Colors.white,
              fontWeight: FontWeight.w600)),
    );
  }
}

class _RecentSales extends StatelessWidget {
  final List<DashboardSale> sales;
  final _Fmt f;
  final bool compact;
  final void Function(DashboardSale) onTap;
  const _RecentSales(
      {required this.sales,
      required this.f,
      required this.compact,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    if (sales.isEmpty) {
      return const _Empty(
          'No transactions yet — use "New Sale" to record the first one.');
    }
    final head =
        TextStyle(fontSize: 11, color: _muted(t), fontWeight: FontWeight.w700);
    final cell = TextStyle(fontSize: 12.5, color: _text(t));
    return Column(children: [
      if (!compact)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [
            Expanded(flex: 3, child: Text('NUMBER', style: head)),
            Expanded(flex: 4, child: Text('CUSTOMER', style: head)),
            Expanded(flex: 2, child: Text('DATE', style: head)),
            Expanded(flex: 2, child: Text('STATUS', style: head)),
            Expanded(
                flex: 3,
                child: Text('AMOUNT', style: head, textAlign: TextAlign.right)),
          ]),
        ),
      for (final s in sales)
        InkWell(
          onTap: () => onTap(s),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(
                border: Border(top: BorderSide(color: _border(t)))),
            child: compact
                ? Row(children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.customerName, style: cell),
                          Text('${s.number} · ${_dayMon(s.date)}',
                              style: TextStyle(fontSize: 11, color: _muted(t))),
                        ],
                      ),
                    ),
                    Text(f.money(s.amount),
                        style: cell.copyWith(fontWeight: FontWeight.w600)),
                  ])
                : Row(children: [
                    Expanded(
                        flex: 3,
                        child: Text(s.number,
                            overflow: TextOverflow.ellipsis,
                            style:
                                const TextStyle(fontSize: 12.5, color: _blue))),
                    Expanded(
                        flex: 4,
                        child: Text(s.customerName,
                            overflow: TextOverflow.ellipsis, style: cell)),
                    Expanded(
                        flex: 2,
                        child: Text(_dayMon(s.date),
                            style: TextStyle(fontSize: 12, color: _muted(t)))),
                    Expanded(
                        flex: 2,
                        child: Align(
                            alignment: Alignment.centerLeft,
                            child: _StatusPill(s.status))),
                    Expanded(
                        flex: 3,
                        child: Text(f.money(s.amount),
                            textAlign: TextAlign.right,
                            style: cell.copyWith(fontWeight: FontWeight.w600))),
                  ]),
          ),
        ),
    ]);
  }
}

class _StockAlerts extends StatelessWidget {
  final DashboardMetrics metrics;
  const _StockAlerts({required this.metrics});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final items = metrics.lowStockProducts.take(7).toList();
    if (items.isEmpty) return const _Empty('All products are well stocked');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final p in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Icon(p.stock <= 0 ? Icons.error : Icons.warning_amber_rounded,
                  size: 15, color: p.stock <= 0 ? _red : _orange),
              const SizedBox(width: 8),
              Expanded(
                child: Text(p.name,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: _text(t))),
              ),
              Text(p.stock <= 0 ? 'out' : '${p.stock}/${p.minStock}',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: p.stock <= 0 ? _red : _orange)),
            ]),
          ),
        if (metrics.lowStockProducts.length > items.length)
          Text('+${metrics.lowStockProducts.length - items.length} more',
              style: TextStyle(fontSize: 11.5, color: _muted(t))),
      ],
    );
  }
}

class _ActivityList extends StatelessWidget {
  final List<ActivityLog> items;
  const _ActivityList({required this.items});

  (IconData, Color) _style(String action) {
    final a = action.toLowerCase();
    if (a.contains('creat') || a.contains('add')) return (Icons.add, _green);
    if (a.contains('delet')) return (Icons.delete, _red);
    if (a.contains('updat') || a.contains('edit')) return (Icons.edit, _blue);
    if (a.contains('login')) return (Icons.login, _purple);
    return (Icons.history, _grey);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    if (items.isEmpty) return const _Empty('No recent activity');
    return Column(children: [
      for (final a in items)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Builder(builder: (_) {
                final (icon, color) = _style(a.action);
                return CircleAvatar(
                    radius: 9,
                    backgroundColor: color,
                    child: Icon(icon, size: 10, color: Colors.white));
              }),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${a.action} ${a.entityType}${a.entityName == null ? '' : ': ${a.entityName}'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: _text(t)),
                    ),
                    Text('${a.userName ?? 'System'} · ${_ago(a.timestamp)}',
                        style: TextStyle(fontSize: 11, color: _muted(t))),
                  ],
                ),
              ),
            ],
          ),
        ),
    ]);
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off, size: 40, color: _red),
          const SizedBox(height: 10),
          const Text('Could not load dashboard data',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 14),
          FilledButton(onPressed: onRetry, child: const Text('Retry')),
        ]),
      ),
    );
  }
}
