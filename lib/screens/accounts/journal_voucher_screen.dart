import 'package:flutter/material.dart';
import 'transaction_base_screen.dart';

class JournalVoucherScreen extends StatelessWidget {
  const JournalVoucherScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const TransactionBaseScreen(
      route: '/accounts/transactions/jv',
      title: 'Journal Voucher (JV)',
      transactionType: 'Journal',
    );
  }
}
