import 'dart:io';
import 'account_management_service.dart';
import 'sales_management_service.dart';
import 'user_management_service.dart';
import 'activity_log_service.dart';
import 'crm_management_service.dart';
import '../utils/app_paths.dart';

class SystemTruncateService {
  /// Get statistics about Sales & Billing, Accounts & Finance, and CRM data
  static Future<Map<String, dynamic>> getSystemStatistics() async {
    // Initialize required services
    await AccountManagementService.initialize();
    await SalesManagementService.initialize();
    await CrmManagementService.initialize();

    // Get counts from Sales service
    final posBillings = SalesManagementService.getPosBillings();
    final salesInvoices = SalesManagementService.getSalesInvoices();
    final salesReturns = SalesManagementService.getSalesReturns();
    final receipts = SalesManagementService.getReceipts();

    // Get counts from Accounts service
    final transactions = AccountManagementService.getTransactions();
    // Get all payments by getting payments for all accounts
    final accounts = AccountManagementService.getAccounts();
    int totalPayments = 0;
    for (final account in accounts) {
      final payments =
          AccountManagementService.getPaymentsByAccountId(account.id);
      totalPayments += payments.length;
    }

    // Get counts from CRM service
    final customers = CrmManagementService.getCustomers();
    final customerGroups = CrmManagementService.getCustomerGroups();
    final loyaltyPrograms = CrmManagementService.getLoyaltyPrograms();
    final allLedgerEntries = CrmManagementService.getCustomers()
        .expand((c) => CrmManagementService.getCustomerLedger(c.id))
        .toList();

    // Calculate totals
    double totalSalesAmount = 0.0;
    for (final billing in posBillings) {
      totalSalesAmount += billing.totalAmount;
    }
    for (final invoice in salesInvoices) {
      totalSalesAmount += invoice.totalAmount;
    }

    double totalTransactionAmount = 0.0;
    for (final txn in transactions) {
      totalTransactionAmount += txn.amount;
    }

    double totalCustomerPurchases = 0.0;
    for (final customer in customers) {
      totalCustomerPurchases += customer.totalPurchases;
    }

    return {
      'sales': {
        'posBillings': posBillings.length,
        'salesInvoices': salesInvoices.length,
        'salesReturns': salesReturns.length,
        'receipts': receipts.length,
        'totalSalesAmount': totalSalesAmount,
      },
      'accounts': {
        'transactions': transactions.length,
        'payments': totalPayments,
        'accounts': accounts.length,
        'totalTransactionAmount': totalTransactionAmount,
      },
      'crm': {
        'customers': customers.length,
        'customerGroups': customerGroups.length,
        'loyaltyPrograms': loyaltyPrograms.length,
        'ledgerEntries': allLedgerEntries.length,
        'totalCustomerPurchases': totalCustomerPurchases,
      },
    };
  }

  /// Truncate Sales & Billing data (preserves Activity Logs, Inventory, Users, Accounts setup)
  static Future<void> truncateSalesData({String? userId}) async {
    // Log the truncation before clearing (so it gets saved)
    // Activity logs are preserved - we only append, never clear or reinitialize
    if (userId != null) {
      await UserManagementService.initialize();
      await ActivityLogService.initialize();
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Settings',
        action: 'Truncated',
        entityType: 'Sales & Billing Data',
        entityId: 'sales',
        entityName: 'Sales & Billing Data',
        details:
            'Truncated Sales & Billing data (POS Billings, Sales Invoices, Sales Returns, Receipts). Activity Logs, Inventory, Users, Roles, and Accounts setup preserved.',
      );
    }

    // Clear only Sales data from service
    SalesManagementService.clearData();

    // Note: We preserve Activity Logs, Inventory, UserManagementService, and AccountManagementService

    // Delete only Sales data files
    await _deleteSalesDataFiles();

    // Save empty data to files to ensure they exist
    await SalesManagementService.initialize();
  }

  /// Truncate Accounts & Finance transaction data (preserves Activity Logs, Users, Accounts setup)
  static Future<void> truncateAccountsData({String? userId}) async {
    // Log the truncation before clearing (so it gets saved)
    // Activity logs are preserved - we only append, never clear or reinitialize
    if (userId != null) {
      await UserManagementService.initialize();
      await ActivityLogService.initialize();
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Settings',
        action: 'Truncated',
        entityType: 'Accounts & Finance Data',
        entityId: 'accounts',
        entityName: 'Accounts & Finance Data',
        details:
            'Truncated Accounts & Finance transaction data (Transactions, Payment Entries). Activity Logs, Users, Roles, and Accounts setup (accounts.json, account_categories.json, account_groups.json) preserved.',
      );
    }

    // Clear only Accounts transaction data from service (preserve account setup)
    // We preserve account setup in memory and files, so we'll clear transactions/payments only
    await AccountManagementService.clearTransactionData();

    // Note: We preserve Activity Logs, Inventory, UserManagementService, and Account setup files

    // Delete only Accounts transaction files (preserve account setup)
    // Note: clearTransactionData() already saves empty files, but we delete them here to ensure clean state
    await _deleteAccountsDataFiles();

    // Ensure account setup is loaded (if not already initialized)
    await AccountManagementService.initialize();
  }

  /// Truncate CRM data (preserves Activity Logs, Users, Roles)
  static Future<void> truncateCrmData({String? userId}) async {
    // Log the truncation before clearing (so it gets saved)
    // Activity logs are preserved - we only append, never clear or reinitialize
    if (userId != null) {
      await UserManagementService.initialize();
      await ActivityLogService.initialize();
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Settings',
        action: 'Truncated',
        entityType: 'CRM Data',
        entityId: 'all',
        entityName: 'All CRM Data',
        details:
            'Truncated all CRM data (Customers, Customer Groups, Loyalty Programs, Customer Ledger). Activity Logs, Users, Roles, and other data preserved.',
      );
    }

    // Clear CRM data from service
    CrmManagementService.clearData();

    // Delete CRM data files
    await _deleteCrmDataFiles();

    // Reinitialize with empty data
    await CrmManagementService.initialize();
  }

  /// Delete only CRM data files
  /// Preserves activity_logs.json and other files
  static Future<void> _deleteCrmDataFiles() async {
    try {
      final currentDir = AppPaths.root;
      final databaseDir = Directory('${currentDir.path}/lib/database');

      if (await databaseDir.exists()) {
        // Only delete CRM files
        final files = [
          'customers.json',
          'customer_groups.json',
          'loyalty_programs.json',
          'customer_ledger.json',
        ];

        for (final fileName in files) {
          final file = File('${databaseDir.path}/$fileName');
          if (await file.exists()) {
            await file.delete();
          }
        }
      }
    } catch (e) {
      // Ignore errors
    }
  }

  /// Delete only Sales & Billing data files
  /// Preserves activity_logs.json, inventory files, users.json, roles.json, permissions.json, and all account setup files
  static Future<void> _deleteSalesDataFiles() async {
    try {
      final currentDir = AppPaths.root;
      final databaseDir = Directory('${currentDir.path}/lib/database');

      if (await databaseDir.exists()) {
        // Only delete Sales & Billing files
        // DO NOT delete activity_logs.json, inventory files, users.json, roles.json, permissions.json, or account setup files
        // These files should be permanently preserved
        final files = [
          'pos_billings.json',
          'sales_invoices.json',
          'sales_returns.json',
          'receipts.json',
        ];

        for (final fileName in files) {
          final file = File('${databaseDir.path}/$fileName');
          if (await file.exists()) {
            await file.delete();
          }
        }
      }
    } catch (e) {
      // Ignore errors
    }
  }

  /// Delete only Accounts & Finance transaction data files
  /// Preserves activity_logs.json, users.json, roles.json, permissions.json, and account setup files (accounts.json, account_categories.json, account_groups.json)
  static Future<void> _deleteAccountsDataFiles() async {
    try {
      final currentDir = AppPaths.root;
      final databaseDir = Directory('${currentDir.path}/lib/database');

      if (await databaseDir.exists()) {
        // Only delete Accounts & Finance transaction files
        // DO NOT delete activity_logs.json, users.json, roles.json, permissions.json, or account setup files
        // These files should be permanently preserved
        final files = [
          'account_transactions.json',
          'account_payments.json',
          'chart_of_accounts.json',
        ];

        for (final fileName in files) {
          final file = File('${databaseDir.path}/$fileName');
          if (await file.exists()) {
            await file.delete();
          }
        }
      }
    } catch (e) {
      // Ignore errors
    }
  }
}
