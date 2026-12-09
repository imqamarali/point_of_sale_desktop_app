import 'package:flutter/material.dart';
import 'transaction_base_screen.dart';

class ReceivingVoucherScreen extends StatelessWidget {
  const ReceivingVoucherScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const TransactionBaseScreen(
      route: '/accounts/transactions/receiving',
      title: 'Receiving (Receipt Voucher)',
      transactionType: 'Receiving',
    );
  }
}
