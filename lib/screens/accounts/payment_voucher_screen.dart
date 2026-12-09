import 'package:flutter/material.dart';
import 'transaction_base_screen.dart';

class PaymentVoucherScreen extends StatelessWidget {
  const PaymentVoucherScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const TransactionBaseScreen(
      route: '/accounts/transactions/payment',
      title: 'Payment Voucher',
      transactionType: 'Payment',
    );
  }
}
