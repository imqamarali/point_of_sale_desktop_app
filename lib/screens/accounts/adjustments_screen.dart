import 'package:flutter/material.dart';
import 'transaction_base_screen.dart';

class AdjustmentsScreen extends StatelessWidget {
  const AdjustmentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const TransactionBaseScreen(
      route: '/accounts/transactions/adjustments',
      title: 'Adjustments',
      transactionType: 'Adjustment',
    );
  }
}
