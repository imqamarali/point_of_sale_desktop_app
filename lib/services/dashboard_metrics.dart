import '../models/activity_log.dart';
import '../models/customer.dart';
import '../models/pos_billing.dart';
import '../models/product.dart';
import '../models/sales_invoice.dart';
import '../models/sales_return.dart';

enum DashboardPeriod { today, week, month, year }

extension DashboardPeriodLabel on DashboardPeriod {
  String get label => switch (this) {
        DashboardPeriod.today => 'Today',
        DashboardPeriod.week => 'Last 7 Days',
        DashboardPeriod.month => 'This Month',
        DashboardPeriod.year => 'This Year',
      };
}

/// Half-open date range [start, end).
class DateRange {
  final DateTime start;
  final DateTime end;
  const DateRange(this.start, this.end);

  bool contains(DateTime d) => !d.isBefore(start) && d.isBefore(end);

  /// Last day included in the range.
  DateTime get lastDay => end.subtract(const Duration(days: 1));

  static (DateRange, DateRange) forPeriod(DashboardPeriod p, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    switch (p) {
      case DashboardPeriod.today:
        return (
          DateRange(today, tomorrow),
          DateRange(DateTime(now.year, now.month, now.day - 1), today)
        );
      case DashboardPeriod.week:
        final start = DateTime(now.year, now.month, now.day - 6);
        return (
          DateRange(start, tomorrow),
          DateRange(DateTime(now.year, now.month, now.day - 13), start)
        );
      case DashboardPeriod.month:
        final start = DateTime(now.year, now.month);
        return (
          DateRange(start, DateTime(now.year, now.month + 1)),
          DateRange(DateTime(now.year, now.month - 1), start)
        );
      case DashboardPeriod.year:
        final start = DateTime(now.year);
        return (
          DateRange(start, DateTime(now.year + 1)),
          DateRange(DateTime(now.year - 1), start)
        );
    }
  }
}

/// A single sale (POS bill or sales invoice) normalised for the dashboard.
class DashboardSale {
  final String id;
  final String number;
  final String type; // 'POS' or 'Invoice'
  final String customerName;
  final bool walkIn;
  final double amount;
  final String status;
  final String paymentMethod;
  final DateTime date;
  final List<SaleItem> items;

  const DashboardSale({
    required this.id,
    required this.number,
    required this.type,
    required this.customerName,
    required this.walkIn,
    required this.amount,
    required this.status,
    required this.paymentMethod,
    required this.date,
    required this.items,
  });
}

/// One bucket on a time chart (hour, day or month).
class SeriesPoint {
  final DateTime start;
  final double sales;
  final double returns;
  final int orders;
  const SeriesPoint(this.start, this.sales, this.returns, this.orders);
  double get net => sales - returns;
}

class RankedItem {
  final String name;
  final double amount;
  final int count;
  const RankedItem(this.name, this.amount, this.count);
}

/// All figures shown on the home dashboard, computed from raw records.
class DashboardMetrics {
  final DashboardPeriod period;
  final DateRange range;
  final DateRange previousRange;

  // Period KPIs (current vs previous)
  final double sales, previousSales;
  final int orders, previousOrders;
  final double returns, previousReturns;
  final int returnCount;
  final int posCount, invoiceCount;

  // Snapshot KPIs
  final double outstandingInvoices;
  final int outstandingInvoiceCount;
  final int overdueInvoiceCount;
  final int draftInvoiceCount;
  final int pendingReturns;
  final double todaySales, weekSales;
  final int todayOrders, weekOrders;

  // Inventory
  final int totalProducts, activeProducts, inactiveProducts;
  final int lowStockCount, outOfStockCount;
  final double inventoryCostValue, inventoryRetailValue;
  final List<Product> lowStockProducts; // worst first

  // Customers
  final int totalCustomers, activeCustomers, newCustomers;

  // Series & breakdowns
  final List<SeriesPoint> monthlySeries; // last 12 months, oldest first
  final List<SeriesPoint> periodSeries; // buckets inside the period
  final Map<String, double> paymentMethods; // in period, largest first
  final List<RankedItem> topProducts; // in period
  final List<RankedItem> topCustomers; // in period
  final List<DashboardSale> recentSales;
  final List<ActivityLog> recentActivity;

  const DashboardMetrics({
    required this.period,
    required this.range,
    required this.previousRange,
    required this.sales,
    required this.previousSales,
    required this.orders,
    required this.previousOrders,
    required this.returns,
    required this.previousReturns,
    required this.returnCount,
    required this.posCount,
    required this.invoiceCount,
    required this.outstandingInvoices,
    required this.outstandingInvoiceCount,
    required this.overdueInvoiceCount,
    required this.draftInvoiceCount,
    required this.pendingReturns,
    required this.todaySales,
    required this.weekSales,
    required this.todayOrders,
    required this.weekOrders,
    required this.totalProducts,
    required this.activeProducts,
    required this.inactiveProducts,
    required this.lowStockCount,
    required this.outOfStockCount,
    required this.inventoryCostValue,
    required this.inventoryRetailValue,
    required this.lowStockProducts,
    required this.totalCustomers,
    required this.activeCustomers,
    required this.newCustomers,
    required this.monthlySeries,
    required this.periodSeries,
    required this.paymentMethods,
    required this.topProducts,
    required this.topCustomers,
    required this.recentSales,
    required this.recentActivity,
  });

  /// Percentage change helper; null when there is no baseline.
  static double? change(double current, double previous) {
    if (previous == 0) return null;
    return (current - previous) / previous * 100;
  }

  double get netSales => sales - returns;
  double get previousNetSales => previousSales - previousReturns;
  double get averageOrder => orders == 0 ? 0 : sales / orders;
  double get previousAverageOrder =>
      previousOrders == 0 ? 0 : previousSales / previousOrders;

  double? get salesChange => change(sales, previousSales);
  double? get returnsChange => change(returns, previousReturns);
  double? get netChange => change(netSales, previousNetSales);
  double? get averageChange => change(averageOrder, previousAverageOrder);

  bool get hasSales => recentSales.isNotEmpty;

  static bool _posCounts(PosBilling b) => b.status.toLowerCase() != 'cancelled';

  static bool _invoiceCounts(SalesInvoice i) {
    final s = i.status.toLowerCase();
    return s != 'cancelled' && s != 'draft';
  }

  static bool _returnCounts(SalesReturn r) {
    final s = r.status.toLowerCase();
    return s == 'approved' || s == 'completed';
  }

  static DashboardMetrics compute({
    required List<PosBilling> posBillings,
    required List<SalesInvoice> invoices,
    required List<SalesReturn> returns,
    required List<Product> products,
    required List<Customer> customers,
    List<ActivityLog> activity = const [],
    DashboardPeriod period = DashboardPeriod.month,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final (range, prev) = DateRange.forPeriod(period, current);
    final (todayRange, _) = DateRange.forPeriod(DashboardPeriod.today, current);
    final (weekRange, _) = DateRange.forPeriod(DashboardPeriod.week, current);

    // Normalise sales.
    final sales = <DashboardSale>[
      for (final b in posBillings.where(_posCounts))
        DashboardSale(
          id: b.id,
          number: b.saleNumber,
          type: 'POS',
          customerName: (b.customerName?.trim().isNotEmpty ?? false)
              ? b.customerName!.trim()
              : 'Walk-in customer',
          walkIn: !(b.customerName?.trim().isNotEmpty ?? false),
          amount: b.totalAmount,
          status: b.status,
          paymentMethod:
              b.paymentMethod.trim().isEmpty ? 'Other' : b.paymentMethod.trim(),
          date: b.createdAt,
          items: b.items,
        ),
      for (final i in invoices.where(_invoiceCounts))
        DashboardSale(
          id: i.id,
          number: i.invoiceNumber,
          type: 'Invoice',
          customerName: (i.customerName?.trim().isNotEmpty ?? false)
              ? i.customerName!.trim()
              : 'Customer',
          walkIn: !(i.customerName?.trim().isNotEmpty ?? false),
          amount: i.totalAmount,
          status: i.status,
          paymentMethod: 'Credit (Invoice)',
          date: i.invoiceDate,
          items: i.items,
        ),
    ]..sort((a, b) => b.date.compareTo(a.date));

    final countedReturns = returns.where(_returnCounts).toList();

    double salesIn(DateRange r) => sales
        .where((s) => r.contains(s.date))
        .fold(0.0, (t, s) => t + s.amount);
    int ordersIn(DateRange r) => sales.where((s) => r.contains(s.date)).length;
    double returnsIn(DateRange r) => countedReturns
        .where((x) => r.contains(x.createdAt))
        .fold(0.0, (t, x) => t + x.totalAmount);

    SeriesPoint bucket(DateTime s, DateTime e) {
      final r = DateRange(s, e);
      return SeriesPoint(s, salesIn(r), returnsIn(r), ordersIn(r));
    }

    // Last 12 months.
    final monthly = <SeriesPoint>[
      for (var i = 11; i >= 0; i--)
        bucket(DateTime(current.year, current.month - i),
            DateTime(current.year, current.month - i + 1)),
    ];

    // Buckets inside the selected period.
    final periodSeries = <SeriesPoint>[];
    if (period == DashboardPeriod.today) {
      for (var h = 0; h < 24; h++) {
        periodSeries.add(bucket(range.start.add(Duration(hours: h)),
            range.start.add(Duration(hours: h + 1))));
      }
    } else if (period == DashboardPeriod.year) {
      for (var m = 1; m <= 12; m++) {
        periodSeries.add(
            bucket(DateTime(current.year, m), DateTime(current.year, m + 1)));
      }
    } else {
      for (var d = range.start;
          d.isBefore(range.end);
          d = DateTime(d.year, d.month, d.day + 1)) {
        periodSeries.add(bucket(d, DateTime(d.year, d.month, d.day + 1)));
      }
    }

    final inPeriod = sales.where((s) => range.contains(s.date)).toList();

    // Payment methods.
    final methods = <String, double>{};
    for (final s in inPeriod) {
      methods[s.paymentMethod] = (methods[s.paymentMethod] ?? 0) + s.amount;
    }

    // Top products & customers in period.
    final prodAmt = <String, double>{};
    final prodQty = <String, int>{};
    final prodName = <String, String>{};
    final custAmt = <String, double>{};
    final custCnt = <String, int>{};
    for (final s in inPeriod) {
      for (final it in s.items) {
        prodAmt[it.productId] = (prodAmt[it.productId] ?? 0) + it.total;
        prodQty[it.productId] = (prodQty[it.productId] ?? 0) + it.quantity;
        prodName[it.productId] = it.productName;
      }
      if (!s.walkIn) {
        custAmt[s.customerName] = (custAmt[s.customerName] ?? 0) + s.amount;
        custCnt[s.customerName] = (custCnt[s.customerName] ?? 0) + 1;
      }
    }
    List<RankedItem> rank(Map<String, double> amt, Map<String, int> cnt,
            [Map<String, String>? names]) =>
        (amt.keys
                .map((k) => RankedItem(names?[k] ?? k, amt[k]!, cnt[k]!))
                .toList()
              ..sort((a, b) => b.amount.compareTo(a.amount)))
            .take(5)
            .toList();

    // Invoices.
    final unpaid = invoices.where((i) {
      final s = i.status.toLowerCase();
      return s != 'paid' && s != 'cancelled' && s != 'draft';
    }).toList();
    final todayStart = todayRange.start;
    final overdue = unpaid
        .where((i) =>
            i.status.toLowerCase() == 'overdue' ||
            i.dueDate.isBefore(todayStart))
        .length;

    // Inventory.
    final active = products.where((p) => p.isActive).toList();
    double ratio(Product p) => p.stock <= 0
        ? -1
        : (p.minStock <= 0 ? p.stock.toDouble() : p.stock / p.minStock);
    final lowStock = active.where((p) => p.stock <= p.minStock).toList()
      ..sort((a, b) => ratio(a).compareTo(ratio(b)));

    final sortedActivity = [...activity]
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

    return DashboardMetrics(
      period: period,
      range: range,
      previousRange: prev,
      sales: salesIn(range),
      previousSales: salesIn(prev),
      orders: inPeriod.length,
      previousOrders: ordersIn(prev),
      returns: returnsIn(range),
      previousReturns: returnsIn(prev),
      returnCount:
          countedReturns.where((r) => range.contains(r.createdAt)).length,
      posCount: inPeriod.where((s) => s.type == 'POS').length,
      invoiceCount: inPeriod.where((s) => s.type == 'Invoice').length,
      outstandingInvoices: unpaid.fold(0.0, (t, i) => t + i.totalAmount),
      outstandingInvoiceCount: unpaid.length,
      overdueInvoiceCount: overdue,
      draftInvoiceCount:
          invoices.where((i) => i.status.toLowerCase() == 'draft').length,
      pendingReturns:
          returns.where((r) => r.status.toLowerCase() == 'pending').length,
      todaySales: salesIn(todayRange),
      todayOrders: ordersIn(todayRange),
      weekSales: salesIn(weekRange),
      weekOrders: ordersIn(weekRange),
      totalProducts: products.length,
      activeProducts: active.length,
      inactiveProducts: products.length - active.length,
      lowStockCount: lowStock.length,
      outOfStockCount: active.where((p) => p.stock <= 0).length,
      inventoryCostValue: active.fold(
          0.0, (t, p) => t + p.costPrice * (p.stock > 0 ? p.stock : 0)),
      inventoryRetailValue:
          active.fold(0.0, (t, p) => t + p.price * (p.stock > 0 ? p.stock : 0)),
      lowStockProducts: lowStock,
      totalCustomers: customers.length,
      activeCustomers: customers.where((c) => c.isActive).length,
      newCustomers: customers.where((c) => range.contains(c.createdAt)).length,
      monthlySeries: monthly,
      periodSeries: periodSeries,
      paymentMethods: Map.fromEntries(
          methods.entries.toList()..sort((a, b) => b.value.compareTo(a.value))),
      topProducts: rank(prodAmt, prodQty, prodName),
      topCustomers: rank(custAmt, custCnt),
      recentSales: sales.take(8).toList(),
      recentActivity: sortedActivity.take(8).toList(),
    );
  }
}
