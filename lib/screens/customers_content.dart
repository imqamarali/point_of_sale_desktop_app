import 'package:flutter/material.dart';

class CustomersContent extends StatelessWidget {
  const CustomersContent({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      color: theme.scaffoldBackgroundColor,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Customers',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w400,
                  color: Color(0xFF202123),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.person_add),
                label: const Text('Add Customer'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF10A37F),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: Colors.grey.shade200),
              borderRadius: BorderRadius.circular(2),
            ),
            child: const Column(
              children: [
                _CustomerTableRow(
                  isHeader: true,
                  items: ['Name', 'Email', 'Phone', 'Orders', 'Total Spent'],
                ),
                Divider(height: 1),
                _CustomerTableRow(
                  items: [
                    'John Doe',
                    'john@example.com',
                    '+1 234 567 890',
                    '24',
                    '\$2,450',
                  ],
                ),
                Divider(height: 1),
                _CustomerTableRow(
                  items: [
                    'Jane Smith',
                    'jane@example.com',
                    '+1 234 567 891',
                    '18',
                    '\$1,890',
                  ],
                ),
                Divider(height: 1),
                _CustomerTableRow(
                  items: [
                    'Mike Johnson',
                    'mike@example.com',
                    '+1 234 567 892',
                    '31',
                    '\$3,200',
                  ],
                ),
                Divider(height: 1),
                _CustomerTableRow(
                  items: [
                    'Sarah Wilson',
                    'sarah@example.com',
                    '+1 234 567 893',
                    '12',
                    '\$1,100',
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomerTableRow extends StatelessWidget {
  final List<String> items;
  final bool isHeader;

  const _CustomerTableRow({required this.items, this.isHeader = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Row(
        children: items.map((item) {
          return Expanded(
            child: Text(
              item,
              style: TextStyle(
                fontSize: isHeader ? 12 : 14,
                fontWeight: isHeader ? FontWeight.w600 : FontWeight.normal,
                color: isHeader
                    ? const Color(0xFF71717A)
                    : const Color(0xFF202123),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
