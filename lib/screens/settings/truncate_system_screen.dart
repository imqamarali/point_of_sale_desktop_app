import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/system_truncate_service.dart';
import '../../services/settings_service.dart';
import '../../providers/session_provider.dart';
import '../../widgets/custom_dialog.dart';

class TruncateSystemScreen extends StatefulWidget {
  const TruncateSystemScreen({super.key});

  @override
  State<TruncateSystemScreen> createState() => _TruncateSystemScreenState();
}

class _TruncateSystemScreenState extends State<TruncateSystemScreen> {
  bool _isLoading = true;
  bool _isTruncatingSales = false;
  bool _isTruncatingAccounts = false;
  bool _isTruncatingCrm = false;
  Map<String, dynamic>? _statistics;
  String _currencySymbol = '\$';

  @override
  void initState() {
    super.initState();
    _loadStatistics();
  }

  Future<void> _loadStatistics() async {
    setState(() {
      _isLoading = true;
    });
    try {
      await SettingsService.initializeSystemConfiguration();
      final stats = await SystemTruncateService.getSystemStatistics();
      if (mounted) {
        final defaultCurrency = SettingsService.getDefaultCurrency();
        setState(() {
          _statistics = stats;
          _currencySymbol = defaultCurrency?.currencySymbol ?? '\$';
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ErrorDialog.show(
          context: context,
          title: 'Error',
          message: 'Failed to load statistics: $e',
        );
      }
    }
  }

  Future<void> _truncateSales() async {
    final confirm = await ConfirmationDialog.show(
      context: context,
      title: 'Truncate Sales & Billing',
      message:
          'Are you absolutely sure you want to truncate all Sales & Billing data?\n\n'
          'This will permanently delete:\n'
          '• All POS Billings\n'
          '• All Sales Invoices\n'
          '• All Sales Returns\n'
          '• All Receipts\n\n'
          'This action CANNOT be undone!\n\n'
          'Activity Logs, Users, Roles, Inventory, and Accounts setup will be preserved.',
      confirmText: 'Yes, Truncate Sales & Billing',
      cancelText: 'Cancel',
      isDanger: true,
      icon: Icons.warning_amber_rounded,
    );

    if (confirm != true || !mounted) return;

    // Double confirmation
    final doubleConfirm = await ConfirmationDialog.show(
      context: context,
      title: 'Final Confirmation',
      message: 'This is your last chance to cancel.\n\n'
          'All Sales & Billing data will be permanently deleted.\n\n'
          'Are you absolutely certain you want to proceed?',
      confirmText: 'Yes, Delete All Sales Data',
      cancelText: 'Cancel',
      isDanger: true,
      icon: Icons.error_outline,
    );

    if (doubleConfirm != true || !mounted) return;

    setState(() {
      _isTruncatingSales = true;
    });

    try {
      final sessionProvider =
          Provider.of<SessionProvider>(context, listen: false);
      final currentUser = sessionProvider.currentUser;

      await SystemTruncateService.truncateSalesData(
        userId: currentUser?.id,
      );

      if (mounted) {
        setState(() {
          _isTruncatingSales = false;
        });
        SuccessDialog.show(
          context: context,
          title: 'Success',
          message: 'All Sales & Billing data has been truncated successfully.',
        );
        await _loadStatistics();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isTruncatingSales = false;
        });
        ErrorDialog.show(
          context: context,
          title: 'Error',
          message: 'Failed to truncate Sales & Billing data: $e',
        );
      }
    }
  }

  Future<void> _truncateAccounts() async {
    final confirm = await ConfirmationDialog.show(
      context: context,
      title: 'Truncate Accounts & Finance',
      message:
          'Are you absolutely sure you want to truncate all Accounts & Finance transaction data?\n\n'
          'This will permanently delete:\n'
          '• All Accounting Transactions\n'
          '• All Payment Entries\n'
          '• Chart of Accounts data\n\n'
          'This action CANNOT be undone!\n\n'
          'Activity Logs, Users, Roles, and Accounts setup (accounts.json, account_categories.json, account_groups.json) will be preserved.',
      confirmText: 'Yes, Truncate Accounts & Finance',
      cancelText: 'Cancel',
      isDanger: true,
      icon: Icons.warning_amber_rounded,
    );

    if (confirm != true || !mounted) return;

    // Double confirmation
    final doubleConfirm = await ConfirmationDialog.show(
      context: context,
      title: 'Final Confirmation',
      message: 'This is your last chance to cancel.\n\n'
          'All Accounts & Finance transaction data will be permanently deleted.\n\n'
          'Are you absolutely certain you want to proceed?',
      confirmText: 'Yes, Delete All Accounts Data',
      cancelText: 'Cancel',
      isDanger: true,
      icon: Icons.error_outline,
    );

    if (doubleConfirm != true || !mounted) return;

    setState(() {
      _isTruncatingAccounts = true;
    });

    try {
      final sessionProvider =
          Provider.of<SessionProvider>(context, listen: false);
      final currentUser = sessionProvider.currentUser;

      await SystemTruncateService.truncateAccountsData(
        userId: currentUser?.id,
      );

      if (mounted) {
        setState(() {
          _isTruncatingAccounts = false;
        });
        SuccessDialog.show(
          context: context,
          title: 'Success',
          message:
              'All Accounts & Finance transaction data has been truncated successfully.',
        );
        await _loadStatistics();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isTruncatingAccounts = false;
        });
        ErrorDialog.show(
          context: context,
          title: 'Error',
          message: 'Failed to truncate Accounts & Finance data: $e',
        );
      }
    }
  }

  Future<void> _truncateCrm() async {
    final confirm = await ConfirmationDialog.show(
      context: context,
      title: 'Truncate CRM Data',
      message: 'Are you absolutely sure you want to truncate all CRM data?\n\n'
          'This will permanently delete:\n'
          '• All Customers\n'
          '• All Customer Groups\n'
          '• All Loyalty Programs\n'
          '• All Customer Ledger Entries\n\n'
          'This action CANNOT be undone!\n\n'
          'Activity Logs, Users, Roles, Sales, Accounts, and Inventory data will be preserved.',
      confirmText: 'Yes, Truncate CRM Data',
      cancelText: 'Cancel',
      isDanger: true,
      icon: Icons.warning_amber_rounded,
    );

    if (confirm != true || !mounted) return;

    // Double confirmation
    final doubleConfirm = await ConfirmationDialog.show(
      context: context,
      title: 'Final Confirmation',
      message: 'This is your last chance to cancel.\n\n'
          'All CRM data will be permanently deleted.\n\n'
          'Are you absolutely certain you want to proceed?',
      confirmText: 'Yes, Delete All CRM Data',
      cancelText: 'Cancel',
      isDanger: true,
      icon: Icons.error_outline,
    );

    if (doubleConfirm != true || !mounted) return;

    setState(() {
      _isTruncatingCrm = true;
    });

    try {
      final sessionProvider =
          Provider.of<SessionProvider>(context, listen: false);
      final currentUser = sessionProvider.currentUser;

      await SystemTruncateService.truncateCrmData(
        userId: currentUser?.id,
      );

      if (mounted) {
        setState(() {
          _isTruncatingCrm = false;
        });
        SuccessDialog.show(
          context: context,
          title: 'Success',
          message: 'All CRM data has been truncated successfully.',
        );
        await _loadStatistics();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isTruncatingCrm = false;
        });
        ErrorDialog.show(
          context: context,
          title: 'Error',
          message: 'Failed to truncate CRM data: $e',
        );
      }
    }
  }

  Widget _buildSection({
    required String title,
    required List<String> items,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(2),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 12),
              Text(
                title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).textTheme.titleLarge?.color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Display all bullet points in one row (horizontal scrollable)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: items.asMap().entries.map((entry) {
                final isLast = entry.key == items.length - 1;
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '• ',
                      style: TextStyle(
                        fontSize: 14,
                        color: Theme.of(context).textTheme.bodyMedium?.color,
                      ),
                    ),
                    Text(
                      entry.value,
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).textTheme.bodyMedium?.color,
                      ),
                    ),
                    if (!isLast) const SizedBox(width: 16),
                  ],
                );
              }).toList(),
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
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _statistics == null
              ? Center(
                  child: Text(
                    'No statistics available',
                    style: TextStyle(color: theme.textTheme.bodyMedium?.color),
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      Row(
                        children: [
                          Icon(
                            Icons.delete_sweep,
                            size: 32,
                            color: theme.primaryColor,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Truncate the System',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: theme.textTheme.titleLarge?.color,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'View Sales & Billing and Accounts & Finance statistics and truncate data',
                        style: TextStyle(
                          fontSize: 14,
                          color: theme.textTheme.bodyMedium?.color,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Statistics - Bullet view for Sales & Billing and Accounts & Finance
                      // Sales & Billing Section
                      _buildSection(
                        title: 'Sales & Billing',
                        icon: Icons.point_of_sale,
                        color: Colors.blue,
                        items: [
                          'POS Billings: ${_statistics!['sales']['posBillings']}',
                          'Sales Invoices: ${_statistics!['sales']['salesInvoices']}',
                          'Sales Returns: ${_statistics!['sales']['salesReturns']}',
                          'Receipts: ${_statistics!['sales']['receipts']}',
                          'Total Sales Amount: $_currencySymbol${(_statistics!['sales']['totalSalesAmount'] as double).toStringAsFixed(2)}',
                        ],
                      ),

                      // Accounts & Finance Section
                      _buildSection(
                        title: 'Accounts & Finance',
                        icon: Icons.account_balance,
                        color: Colors.indigo,
                        items: [
                          'Transactions: ${_statistics!['accounts']['transactions']}',
                          'Payment Entries: ${_statistics!['accounts']['payments']}',
                          'Accounts: ${_statistics!['accounts']['accounts']}',
                          'Total Transaction Amount: $_currencySymbol${(_statistics!['accounts']['totalTransactionAmount'] as double).toStringAsFixed(2)}',
                        ],
                      ),

                      // CRM Section
                      _buildSection(
                        title: 'CRM',
                        icon: Icons.people,
                        color: Colors.purple,
                        items: [
                          'Customers: ${_statistics!['crm']['customers']}',
                          'Customer Groups: ${_statistics!['crm']['customerGroups']}',
                          'Loyalty Programs: ${_statistics!['crm']['loyaltyPrograms']}',
                          'Ledger Entries: ${_statistics!['crm']['ledgerEntries']}',
                          'Total Customer Purchases: $_currencySymbol${(_statistics!['crm']['totalCustomerPurchases'] as double).toStringAsFixed(2)}',
                        ],
                      ),

                      const SizedBox(height: 12),

                      // Truncate Buttons - One for each module
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 16,
                        runSpacing: 16,
                        children: [
                          // Truncate Sales & Billing Button
                          ElevatedButton.icon(
                            onPressed:
                                _isTruncatingSales ? null : _truncateSales,
                            icon: _isTruncatingSales
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.point_of_sale),
                            label: Text(
                              _isTruncatingSales
                                  ? 'Truncating...'
                                  : 'Truncate Sales & Billing',
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 16,
                              ),
                              textStyle: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          // Truncate Accounts & Finance Button
                          ElevatedButton.icon(
                            onPressed: _isTruncatingAccounts
                                ? null
                                : _truncateAccounts,
                            icon: _isTruncatingAccounts
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.account_balance),
                            label: Text(
                              _isTruncatingAccounts
                                  ? 'Truncating...'
                                  : 'Truncate Accounts & Finance',
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.indigo,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 16,
                              ),
                              textStyle: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          // Truncate CRM Button
                          ElevatedButton.icon(
                            onPressed: _isTruncatingCrm ? null : _truncateCrm,
                            icon: _isTruncatingCrm
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.people),
                            label: Text(
                              _isTruncatingCrm
                                  ? 'Truncating...'
                                  : 'Truncate CRM',
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.purple,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 16,
                              ),
                              textStyle: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
    );
  }
}
