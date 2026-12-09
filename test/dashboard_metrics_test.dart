import 'package:flutter_test/flutter_test.dart';

import 'package:point_of_sale/models/customer.dart';
import 'package:point_of_sale/models/pos_billing.dart';
import 'package:point_of_sale/models/product.dart';
import 'package:point_of_sale/models/sales_invoice.dart';
import 'package:point_of_sale/models/sales_return.dart';
import 'package:point_of_sale/services/dashboard_metrics.dart';

final now = DateTime(2026, 12, 8, 15, 0);

SaleItem item(String id, int qty, double price) => SaleItem(
    productId: id,
    productName: 'Product $id',
    productSku: 'SKU$id',
    unitPrice: price,
    quantity: qty,
    total: qty * price);

PosBilling bill(String id, double total, DateTime at,
        {String status = 'Completed',
        String method = 'Cash',
        List<SaleItem>? items}) =>
    PosBilling(
        id: id,
        saleNumber: 'POS-$id',
        items: items ?? [item('p1', 1, total)],
        subtotal: total,
        totalAmount: total,
        paymentMethod: method,
        status: status,
        createdBy: 'u',
        createdAt: at);

SalesInvoice invoice(String id, double total, DateTime at,
        {String status = 'Paid', DateTime? due}) =>
    SalesInvoice(
        id: id,
        invoiceNumber: 'INV-$id',
        items: [item('p2', 2, total / 2)],
        subtotal: total,
        totalAmount: total,
        invoiceDate: at,
        dueDate: due ?? at.add(const Duration(days: 30)),
        status: status,
        createdBy: 'u',
        createdAt: at);

Product product(String id,
        {int stock = 10,
        int min = 2,
        double price = 10,
        double cost = 6,
        bool active = true}) =>
    Product(
        id: id,
        name: 'Prod $id',
        sku: id,
        price: price,
        costPrice: cost,
        stock: stock,
        minStock: min,
        isActive: active,
        createdAt: DateTime(2026, 1, 1));

void main() {
  test('period ranges and previous ranges', () {
    final (m, pm) = DateRange.forPeriod(DashboardPeriod.month, now);
    expect(m.start, DateTime(2026, 12, 1));
    expect(m.lastDay, DateTime(2026, 12, 31));
    expect(pm.start, DateTime(2026, 11, 1));
    expect(pm.lastDay, DateTime(2026, 11, 30));
    final (w, pw) = DateRange.forPeriod(DashboardPeriod.week, now);
    expect(w.start, DateTime(2026, 12, 2));
    expect(pw.start, DateTime(2026, 11, 25));
    expect(pw.end, w.start);
    final (y, _) = DateRange.forPeriod(DashboardPeriod.year, now);
    expect(y.start, DateTime(2026));
    expect(y.end, DateTime(2027));
  });

  test('empty data produces zeros and full-length series', () {
    final m = DashboardMetrics.compute(
        posBillings: [],
        invoices: [],
        returns: [],
        products: [],
        customers: [],
        now: now);
    expect(m.sales, 0);
    expect(m.orders, 0);
    expect(m.averageOrder, 0);
    expect(m.salesChange, isNull);
    expect(m.monthlySeries, hasLength(12));
    expect(m.monthlySeries.last.start, DateTime(2026, 12));
    expect(m.monthlySeries.first.start, DateTime(2026, 1));
    expect(m.periodSeries, hasLength(31)); // days in December
    expect(m.hasSales, isFalse);

    final today = DashboardMetrics.compute(
        posBillings: [],
        invoices: [],
        returns: [],
        products: [],
        customers: [],
        period: DashboardPeriod.today,
        now: now);
    expect(today.periodSeries, hasLength(24));
  });

  test('sales count POS + non-draft invoices, exclude cancelled', () {
    final m = DashboardMetrics.compute(
      posBillings: [
        bill('a', 100, now.subtract(const Duration(hours: 2))),
        bill('b', 50, now.subtract(const Duration(hours: 1)), method: 'Card'),
        bill('c', 999, now, status: 'Cancelled'),
        bill('d', 40, DateTime(2026, 12, 7, 10)), // yesterday
        bill('e', 70, DateTime(2026, 11, 20)), // last month
      ],
      invoices: [
        invoice('i1', 200, DateTime(2026, 12, 8, 9), status: 'Sent'),
        invoice('i2', 500, DateTime(2026, 12, 3), status: 'Draft'),
      ],
      returns: [],
      products: [],
      customers: [],
      now: now,
    );

    expect(m.todaySales, 350); // 100 + 50 + 200
    expect(m.todayOrders, 3);
    expect(m.sales, 390);
    expect(m.orders, 4);
    expect(m.posCount, 3);
    expect(m.invoiceCount, 1);
    expect(m.averageOrder, 97.5);
    expect(m.previousSales, 70);
    expect(m.salesChange, closeTo((390 - 70) / 70 * 100, 0.001));
    expect(m.paymentMethods.keys.first, 'Credit (Invoice)');
    expect(m.paymentMethods['Cash'], 140);
    expect(m.paymentMethods['Card'], 50);
    expect(m.periodSeries[7].sales, 350); // 8 Dec
    expect(m.monthlySeries.last.sales, 390);
    expect(m.monthlySeries[10].sales, 70); // Nov
    expect(m.recentSales.first.number, 'POS-b');
    expect(m.recentSales.any((s) => s.number == 'POS-c'), isFalse);
    expect(m.draftInvoiceCount, 1);

    final today = DashboardMetrics.compute(
        posBillings: [
          bill('a', 100, DateTime(2026, 12, 8, 13, 30)),
          bill('d', 40, DateTime(2026, 12, 7, 10)),
        ],
        invoices: [],
        returns: [],
        products: [],
        customers: [],
        period: DashboardPeriod.today,
        now: now);
    expect(today.sales, 100);
    expect(today.previousSales, 40);
    expect(today.periodSeries[13].sales, 100);
  });

  test('outstanding and overdue invoices', () {
    final m = DashboardMetrics.compute(
      posBillings: [],
      invoices: [
        invoice('a', 100, DateTime(2026, 11, 1),
            status: 'Sent', due: DateTime(2026, 12, 1)), // overdue by date
        invoice('b', 60, DateTime(2026, 12, 5), status: 'Overdue'),
        invoice('c', 30, DateTime(2026, 12, 5), status: 'Sent'),
        invoice('d', 1000, DateTime(2026, 12, 5), status: 'Paid'),
      ],
      returns: [],
      products: [],
      customers: [],
      now: now,
    );
    expect(m.outstandingInvoices, 190);
    expect(m.outstandingInvoiceCount, 3);
    expect(m.overdueInvoiceCount, 2);
  });

  test('returns, inventory, customers and rankings', () {
    SalesReturn ret(String id, double amt, String status) => SalesReturn(
        id: id,
        returnNumber: 'RET-$id',
        originalSaleId: 'x',
        items: const [],
        subtotal: amt,
        totalAmount: amt,
        reason: 'Damaged',
        status: status,
        createdBy: 'u',
        createdAt: DateTime(2026, 12, 2));

    final m = DashboardMetrics.compute(
      posBillings: [
        bill('x', 30, now, items: [item('p9', 3, 10)]),
        PosBilling(
            id: 'y',
            saleNumber: 'POS-y',
            customerName: 'Ali',
            items: [item('p1', 1, 20)],
            subtotal: 20,
            totalAmount: 20,
            paymentMethod: 'Cash',
            createdBy: 'u',
            createdAt: now),
      ],
      invoices: [],
      returns: [ret('r1', 10, 'Approved'), ret('r2', 5, 'Pending')],
      products: [
        product('ok', stock: 10, min: 2),
        product('low', stock: 2, min: 5),
        product('out', stock: 0, min: 1),
        product('inactive', stock: 0, active: false),
      ],
      customers: [
        Customer(id: 'c1', name: 'Big', createdAt: DateTime(2026, 12, 1)),
        Customer(
            id: 'c2',
            name: 'Old',
            isActive: false,
            createdAt: DateTime(2025, 1, 1)),
      ],
      now: now,
    );

    expect(m.returns, 10);
    expect(m.returnCount, 1);
    expect(m.pendingReturns, 1);
    expect(m.netSales, 40);

    expect(m.totalProducts, 4);
    expect(m.activeProducts, 3);
    expect(m.inactiveProducts, 1);
    expect(m.outOfStockCount, 1);
    expect(m.lowStockCount, 2);
    expect(m.lowStockProducts.first.id, 'out');
    expect(m.inventoryCostValue, 72);
    expect(m.inventoryRetailValue, 120);

    expect(m.totalCustomers, 2);
    expect(m.activeCustomers, 1);
    expect(m.newCustomers, 1);

    expect(m.topProducts.first.name, 'Product p9');
    expect(m.topProducts.first.count, 3);
    expect(m.topCustomers.map((c) => c.name), ['Ali']); // walk-ins excluded
  });
}
