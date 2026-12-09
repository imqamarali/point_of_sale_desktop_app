import 'package:flutter/material.dart';
import 'package:point_of_sale/theme/ace.dart';

class ListScreenWidget extends StatelessWidget {
  final String title;
  final List<Map<String, dynamic>> data;
  final List<String> columns;
  final Function(Map<String, dynamic>)? onRowTap;

  const ListScreenWidget({
    super.key,
    required this.title,
    required this.data,
    required this.columns,
    this.onRowTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      color: theme.scaffoldBackgroundColor,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF202123),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add New'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF10A37F),
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Search Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(2),
            ),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search...',
                border: InputBorder.none,
                icon: Icon(Icons.search, color: Colors.grey.shade600),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Data Table
          Expanded(
            child: data.isEmpty
                ? const Center(
                    child: Text(
                      'No data available',
                      style: TextStyle(color: Color(0xFF71717A)),
                    ),
                  )
                : Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade200),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        border: Ace.tableBorder(context),
                        columns: columns
                            .map((col) => DataColumn(
                                  label: Text(
                                    col,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                    ),
                                  ),
                                ))
                            .toList(),
                        rows: data.map((item) {
                          return DataRow(
                            onSelectChanged: onRowTap != null
                                ? (_) => onRowTap!(item)
                                : null,
                            cells: columns
                                .map((col) => DataCell(
                                      Text(
                                        _getCellValue(item, col).toString(),
                                        style: const TextStyle(fontSize: 14),
                                      ),
                                    ))
                                .toList(),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  dynamic _getCellValue(Map<String, dynamic> item, String column) {
    // Map column names to data keys
    final columnMap = {
      'ID': 'id',
      'Customer': 'customer',
      'Amount': 'amount',
      'Date': 'date',
      'Status': 'status',
      'Payment Method': 'paymentMethod',
      'Invoice Number': 'invoiceNumber',
      'Due Date': 'dueDate',
      'Return Number': 'returnNumber',
      'Original Sale': 'originalSale',
      'Reason': 'reason',
      'Receipt Number': 'receiptNumber',
      'Sale ID': 'saleId',
      'Name': 'name',
      'Email': 'email',
      'Role': 'role',
      'Last Login': 'lastLogin',
      'Description': 'description',
      'Permissions': 'permissions',
      'Users': 'users',
      'Phone': 'phone',
      'Total Purchases': 'totalPurchases',
      'Last Purchase': 'lastPurchase',
      'Customers': 'customers',
      'Discount (%)': 'discount',
      'Points Per Dollar': 'pointsPerDollar',
      'Redeem Rate': 'redeemRate',
      'Type': 'type',
      'Balance': 'balance',
      'Reference': 'reference',
      'SKU': 'sku',
      'Category': 'category',
      'Price': 'price',
      'Stock': 'stock',
      'Unit': 'unit',
      'Products': 'products',
      'From': 'from',
      'To': 'to',
      'Quantity': 'quantity',
      'Location': 'location',
      'Code': 'code',
      'Group': 'group',
      'Voucher Number': 'voucherNumber',
      'Account': 'account',
      'Narration': 'narration',
      'Debit Account': 'debitAccount',
      'Credit Account': 'creditAccount',
      'Debit': 'debit',
      'Credit': 'credit',
      'Rate (%)': 'rate',
      'Default': 'isDefault',
      'Size': 'size',
    };

    final key = columnMap[column] ?? column.toLowerCase().replaceAll(' ', '');

    // Try exact match first
    if (item.containsKey(key)) {
      return _formatValue(item[key]);
    }

    // Try case-insensitive match
    for (var itemKey in item.keys) {
      if (itemKey.toLowerCase() == key.toLowerCase()) {
        return _formatValue(item[itemKey]);
      }
    }

    // Try partial match
    for (var itemKey in item.keys) {
      if (itemKey.toLowerCase().contains(key) ||
          key.contains(itemKey.toLowerCase())) {
        return _formatValue(item[itemKey]);
      }
    }

    return '-';
  }

  String _formatValue(dynamic value) {
    if (value == null) return '-';
    if (value is double) return value.toStringAsFixed(2);
    if (value is bool) return value ? 'Yes' : 'No';
    return value.toString();
  }
}
