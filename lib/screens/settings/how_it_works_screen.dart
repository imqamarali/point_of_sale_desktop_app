import 'package:flutter/material.dart';
import 'package:point_of_sale/theme/ace.dart';

class HowItWorksScreen extends StatelessWidget {
  const HowItWorksScreen({super.key});

  Widget _sectionTitle(BuildContext context, String text) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: theme.textTheme.titleLarge?.color,
      ),
    );
  }

  Widget _bullet(BuildContext context, String title, String body) {
    final theme = Theme.of(context);
    final iconBg = theme.colorScheme.primary.withValues(alpha: 0.10);
    final iconFg = theme.colorScheme.primary;
    final titleColor = theme.textTheme.titleMedium?.color;
    final bodyColor = theme.textTheme.bodyMedium?.color;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 2),
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(2),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Icon(
              Icons.check,
              size: 14,
              color: iconFg,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: TextStyle(fontSize: 14, height: 1.35, color: bodyColor),
                children: [
                  TextSpan(
                    text: '$title: ',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: titleColor,
                    ),
                  ),
                  TextSpan(text: body),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _exampleBox(BuildContext context, String title, List<String> lines) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: theme.textTheme.titleMedium?.color,
            ),
          ),
          const SizedBox(height: 10),
          ...lines.map(
            (l) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                l,
                style: TextStyle(
                  fontSize: 14,
                  color: theme.textTheme.bodyMedium?.color,
                  height: 1.25,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Column(
        children: [
          // Header (match other Sales/Details screens)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.cardColor,
              border: Border(
                bottom: BorderSide(color: theme.dividerColor, width: 1),
              ),
            ),
            child: const Row(
              children: [
                Text(
                  'How it works (Receipts & Transactions)',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w400,
                    color: Ace.title,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Text(
                  'This guide explains how to record customer invoices, receive payments, and keep accounts balanced using vouchers (transactions).',
                  style: TextStyle(
                    fontSize: 14,
                    color: theme.textTheme.bodyMedium?.color,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 18),
                _sectionTitle(context, '1) Setup (one-time)'),
                const SizedBox(height: 10),
                _bullet(
                  context,
                  'Create Accounts',
                  'Create accounts like Cash, Bank, Accounts Receivable (AR), Sales Revenue, Inventory, and COGS in Accounts list.',
                ),
                _bullet(
                  context,
                  'Create Products & Warehouses',
                  'Add products and warehouses so sales and stock flows work properly.',
                ),
                _bullet(
                  context,
                  'Set Permissions',
                  'Give roles view/add/edit/delete permissions for Sales & Accounts modules as needed.',
                ),
                const SizedBox(height: 18),
                _sectionTitle(context, '2) Sales Invoice (Customer Invoice)'),
                const SizedBox(height: 10),
                _bullet(
                  context,
                  'Create invoice',
                  'Go to Sales Invoice → New Invoice → add items → save. This creates the customer invoice total.',
                ),
                _bullet(
                  context,
                  'Accounting meaning',
                  'Invoice means customer owes you money (AR increases).',
                ),
                _exampleBox(
                  context,
                  'Recommended accounting entry (when customer invoice is created):',
                  const [
                    'Debit: Accounts Receivable (AR)',
                    'Credit: Sales Revenue',
                    'Amount: Invoice total',
                  ],
                ),
                const SizedBox(height: 18),
                _sectionTitle(context, '3) Receipts (Payment collection)'),
                const SizedBox(height: 10),
                _bullet(
                  context,
                  'Record receipt',
                  'Go to Receipts → New Receipt → select sale/invoice reference → save.',
                ),
                _bullet(
                  context,
                  'Accounting meaning',
                  'Receipt means money received (Cash/Bank increases) and customer balance reduces (AR decreases) if it was an invoice.',
                ),
                _exampleBox(
                  context,
                  'Recommended accounting entry (when payment is received against an invoice):',
                  const [
                    'Debit: Cash / Bank',
                    'Credit: Accounts Receivable (AR)',
                    'Amount: Received amount',
                  ],
                ),
                const SizedBox(height: 18),
                _sectionTitle(context, '4) Transactions (Vouchers)'),
                const SizedBox(height: 10),
                _bullet(
                  context,
                  'What is a voucher?',
                  'A voucher is a single accounting transaction. When you save a voucher, the system stores 1 Transaction record and 2 Payment entries (Debit + Credit).',
                ),
                _bullet(
                  context,
                  'Voucher types',
                  'Receiving Voucher (RV), Payment Voucher (PV), Journal Voucher (JV), and Adjustments (ADJ).',
                ),
                _bullet(
                  context,
                  'Invoice number auto-fill',
                  'In Add Voucher, you can enter Invoice/Reference No to auto-fetch the amount from Sales Invoice or POS sale.',
                ),
                _exampleBox(
                  context,
                  'Standard save behavior (always):',
                  const [
                    '1) Transaction: voucherNo, voucherDate, amount, debitAccount, creditAccount, narration, approvalStatus',
                    '2) PaymentEntry (Debit): debitAmount = amount, creditAmount = 0',
                    '3) PaymentEntry (Credit): debitAmount = 0, creditAmount = amount',
                  ],
                ),
                const SizedBox(height: 18),
                _sectionTitle(context,
                    '5) Suggested Debit/Credit accounts (common cases)'),
                const SizedBox(height: 10),
                _bullet(
                  context,
                  'Customer invoice (on Sales Invoice)',
                  'Debit AR, Credit Sales Revenue.',
                ),
                _bullet(
                  context,
                  'Payment received (Receipt / Receiving voucher)',
                  'Debit Cash/Bank, Credit AR (for invoice) or Credit Sales Revenue (if you record direct sale in accounts).',
                ),
                _bullet(
                  context,
                  'Payment made (Payment voucher)',
                  'Debit Expense / Payable, Credit Cash/Bank.',
                ),
                _bullet(
                  context,
                  'Journal voucher (JV)',
                  'Use for non-cash adjustments (e.g., reclassification: Debit one account, Credit another).',
                ),
                _bullet(
                  context,
                  'Adjustments',
                  'Use for corrections. Always ensure Debit and Credit totals match.',
                ),
                const SizedBox(height: 18),
                _sectionTitle(context, '6) Approval status'),
                const SizedBox(height: 10),
                _bullet(
                  context,
                  'Pending',
                  'Entry is saved but awaiting approval.',
                ),
                _bullet(
                  context,
                  'Approved / Rejected / Completed',
                  'Use as your business process requires. Status is stored in both the Transaction and its Payment entries.',
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
