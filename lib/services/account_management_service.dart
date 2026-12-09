import '../models/account_group.dart';
import '../models/account_category.dart';
import '../models/account.dart';
import '../models/chart_of_account.dart';
import '../models/accounting_transaction.dart';
import '../models/payment_entry.dart';
import 'activity_log_service.dart';
import 'user_management_service.dart';
import 'sales_management_service.dart';
import '../server/database_file_service.dart';

class AccountManagementService {
  // In-memory storage
  static List<AccountGroup> _accountGroups = [];
  static List<AccountCategory> _accountCategories = [];
  static List<Account> _accounts = [];
  static List<ChartOfAccountNode> _chartOfAccountNodes = [];
  static List<AccountingTransaction> _transactions = [];
  static List<PaymentEntry> _payments = [];

  static bool _initialized = false;
  static const String _accountGroupsFileName = 'account_groups.json';
  static const String _accountCategoriesFileName = 'account_categories.json';
  static const String _accountsFileName = 'accounts.json';
  static const String _chartOfAccountsFileName = 'chart_of_accounts.json';
  static const String _transactionsFileName = 'account_transactions.json';
  static const String _paymentsFileName = 'account_payments.json';

  // Load from files using central DatabaseFileService
  static Future<List<AccountGroup>> _loadAccountGroupsFromFile() async {
    return DatabaseFileService.loadJsonArray<AccountGroup>(
      _accountGroupsFileName,
      (json) => AccountGroup.fromJson(json),
    );
  }

  static Future<List<AccountCategory>> _loadAccountCategoriesFromFile() async {
    return DatabaseFileService.loadJsonArray<AccountCategory>(
      _accountCategoriesFileName,
      (json) => AccountCategory.fromJson(json),
    );
  }

  static Future<List<Account>> _loadAccountsFromFile() async {
    return DatabaseFileService.loadJsonArray<Account>(
      _accountsFileName,
      (json) => Account.fromJson(json),
    );
  }

  static Future<List<ChartOfAccountNode>> _loadChartOfAccountsFromFile() async {
    return DatabaseFileService.loadJsonArray<ChartOfAccountNode>(
      _chartOfAccountsFileName,
      (json) => ChartOfAccountNode.fromJson(json),
    );
  }

  static Future<List<AccountingTransaction>> _loadTransactionsFromFile() async {
    return DatabaseFileService.loadJsonArray<AccountingTransaction>(
      _transactionsFileName,
      (json) => AccountingTransaction.fromJson(json),
    );
  }

  static Future<List<PaymentEntry>> _loadPaymentsFromFile() async {
    return DatabaseFileService.loadJsonArray<PaymentEntry>(
      _paymentsFileName,
      (json) => PaymentEntry.fromJson(json),
    );
  }

  // Save to files using central DatabaseFileService
  static Future<void> _saveAccountGroupsToFile() async {
    await DatabaseFileService.saveJsonArray<AccountGroup>(
      _accountGroupsFileName,
      _accountGroups,
      (group) => group.toJson(),
    );
  }

  static Future<void> _saveAccountCategoriesToFile() async {
    await DatabaseFileService.saveJsonArray<AccountCategory>(
      _accountCategoriesFileName,
      _accountCategories,
      (category) => category.toJson(),
    );
  }

  static Future<void> _saveAccountsToFile() async {
    await DatabaseFileService.saveJsonArray<Account>(
      _accountsFileName,
      _accounts,
      (account) => account.toJson(),
    );
  }

  static Future<void> _saveChartOfAccountsToFile() async {
    await DatabaseFileService.saveJsonArray<ChartOfAccountNode>(
      _chartOfAccountsFileName,
      _chartOfAccountNodes,
      (node) => node.toJson(),
    );
  }

  static Future<void> _saveTransactionsToFile() async {
    await DatabaseFileService.saveJsonArray<AccountingTransaction>(
      _transactionsFileName,
      _transactions,
      (transaction) => transaction.toJson(),
    );
  }

  static Future<void> _savePaymentsToFile() async {
    await DatabaseFileService.saveJsonArray<PaymentEntry>(
      _paymentsFileName,
      _payments,
      (payment) => payment.toJson(),
    );
  }

  // Initialize
  static Future<void> initialize() async {
    if (_initialized) return;

    // Try to load from files first
    final loadedGroups = await _loadAccountGroupsFromFile();
    final loadedCategories = await _loadAccountCategoriesFromFile();
    final loadedAccounts = await _loadAccountsFromFile();
    final loadedNodes = await _loadChartOfAccountsFromFile();
    final loadedTxns = await _loadTransactionsFromFile();
    final loadedPays = await _loadPaymentsFromFile();

    // Always use loaded data if it exists (preserve accounts.json and account_categories.json permanently)
    // Only initialize defaults if files are completely empty
    if (loadedGroups.isNotEmpty ||
        loadedCategories.isNotEmpty ||
        loadedAccounts.isNotEmpty ||
        loadedNodes.isNotEmpty ||
        loadedTxns.isNotEmpty ||
        loadedPays.isNotEmpty) {
      // Use loaded data - preserve existing accounts and categories
      _accountGroups = loadedGroups;
      _accountCategories = loadedCategories;
      _accounts = loadedAccounts;
      _chartOfAccountNodes = loadedNodes;
      _transactions = loadedTxns;
      _payments = loadedPays;
    } else {
      // Initialize with default data only if ALL files are empty
      final defaultGroups = [
        AccountGroup(
          id: 'grp_assets',
          name: 'Assets',
          code: '1',
          description: 'All asset accounts',
          displayOrder: 1,
          createdAt: DateTime.now(),
        ),
        AccountGroup(
          id: 'grp_liabilities',
          name: 'Liabilities',
          code: '2',
          description: 'All liability accounts',
          displayOrder: 2,
          createdAt: DateTime.now(),
        ),
        AccountGroup(
          id: 'grp_equity',
          name: 'Equity',
          code: '3',
          description: 'All equity accounts',
          displayOrder: 3,
          createdAt: DateTime.now(),
        ),
        AccountGroup(
          id: 'grp_income',
          name: 'Income',
          code: '4',
          description: 'All income accounts',
          displayOrder: 4,
          createdAt: DateTime.now(),
        ),
        AccountGroup(
          id: 'grp_expenses',
          name: 'Expenses',
          code: '5',
          description: 'All expense accounts',
          displayOrder: 5,
          createdAt: DateTime.now(),
        ),
      ];

      _accountGroups = defaultGroups;

      // Save default data to files (only if files were empty)
      // Note: accounts.json and account_categories.json are preserved and never overwritten if they have data
      await _saveAccountGroupsToFile();
      // Only save categories and accounts if they don't already exist
      if (loadedCategories.isEmpty) {
        await _saveAccountCategoriesToFile();
      }
      if (loadedAccounts.isEmpty) {
        await _saveAccountsToFile();
      }
      await _saveChartOfAccountsToFile();
      await _saveTransactionsToFile();
      await _savePaymentsToFile();
    }

    _initialized = true;
  }

  static void initializeSync() {
    // This is a no-op if already initialized
  }

  // Refresh data from files (reloads from files even if already initialized)
  static Future<void> refreshFromFiles() async {
    final loadedGroups = await _loadAccountGroupsFromFile();
    final loadedCategories = await _loadAccountCategoriesFromFile();
    final loadedAccounts = await _loadAccountsFromFile();
    final loadedNodes = await _loadChartOfAccountsFromFile();
    final loadedTxns = await _loadTransactionsFromFile();
    final loadedPays = await _loadPaymentsFromFile();

    _accountGroups = loadedGroups;
    _accountCategories = loadedCategories;
    _accounts = loadedAccounts;
    _chartOfAccountNodes = loadedNodes;
    _transactions = loadedTxns;
    _payments = loadedPays;

    // Ensure initialized flag is set
    if (!_initialized) {
      _initialized = true;
    }
  }

  static void clearData() {
    _accountGroups.clear();
    _accountCategories.clear();
    _accounts.clear();
    _chartOfAccountNodes.clear();
    _transactions.clear();
    _payments.clear();
    _initialized = false;
  }

  /// Clear only transaction data (preserves account setup: groups, categories, accounts)
  static Future<void> clearTransactionData() async {
    _transactions.clear();
    _payments.clear();
    _chartOfAccountNodes.clear();
    // Note: We preserve _accountGroups, _accountCategories, and _accounts

    // Save empty transaction data to files
    await _saveTransactionsToFile();
    await _savePaymentsToFile();
    await _saveChartOfAccountsToFile();
  }

  static List<AccountingTransaction> getTransactions({String? type}) {
    if (!_initialized) initializeSync();
    final list = type == null
        ? _transactions
        : _transactions.where((t) => t.type == type).toList();
    list.sort((a, b) => b.voucherDate.compareTo(a.voucherDate));
    return List.unmodifiable(list);
  }

  static List<PaymentEntry> getPaymentEntries() {
    if (!_initialized) initializeSync();
    return List.unmodifiable(_payments);
  }

  static List<PaymentEntry> getPaymentsByTransactionId(String transactionId) {
    if (!_initialized) initializeSync();
    return List.unmodifiable(
        _payments.where((p) => p.transactionId == transactionId).toList());
  }

  static List<PaymentEntry> getPaymentsByAccountId(String accountId) {
    if (!_initialized) initializeSync();
    return List.unmodifiable(
        _payments.where((p) => p.accountId == accountId).toList());
  }

  /// Calculate account balance from all payment entries
  /// Balance = Opening Balance + Total Debits - Total Credits
  static double calculateAccountBalance(String accountId) {
    if (!_initialized) initializeSync();
    final account = getAccountById(accountId);
    if (account == null) return 0.0;

    final payments = getPaymentsByAccountId(accountId);
    double totalDebits = 0.0;
    double totalCredits = 0.0;

    for (final payment in payments) {
      totalDebits += payment.debitAmount;
      totalCredits += payment.creditAmount;
    }

    // Balance = Opening Balance + Debits - Credits
    return account.openingBalance + totalDebits - totalCredits;
  }

  /// Calculate sum of approved payment entries (debit + credit amounts) for an account
  static double calculateApprovedPaymentSum(String accountId) {
    if (!_initialized) initializeSync();
    final payments = getPaymentsByAccountId(accountId);
    double sum = 0.0;

    for (final payment in payments) {
      if (payment.approvalStatus == 'Approved') {
        sum += payment.debitAmount + payment.creditAmount;
      }
    }

    return sum;
  }

  /// Get all payment entries for an account within a date range (optional)
  static List<PaymentEntry> getPaymentsByAccountIdAndDateRange(
    String accountId, {
    DateTime? startDate,
    DateTime? endDate,
  }) {
    if (!_initialized) initializeSync();
    var payments = _payments.where((p) => p.accountId == accountId).toList();

    if (startDate != null) {
      payments = payments
          .where((p) =>
              p.voucherDate.isAfter(startDate) ||
              p.voucherDate.isAtSameMomentAs(startDate))
          .toList();
    }
    if (endDate != null) {
      payments = payments
          .where((p) =>
              p.voucherDate.isBefore(endDate) ||
              p.voucherDate.isAtSameMomentAs(endDate))
          .toList();
    }

    payments.sort((a, b) => a.voucherDate.compareTo(b.voucherDate));
    return List.unmodifiable(payments);
  }

  static String _voucherPrefixForType(String type) {
    switch (type) {
      case 'Receiving':
        return 'RV';
      case 'Payment':
        return 'PV';
      case 'Journal':
        return 'JV';
      case 'Adjustment':
        return 'ADJ';
      // Sales & Billing auto-created vouchers
      case 'SalesPOS':
        return 'SALE';
      case 'SalesInvoice':
        return 'SIV';
      case 'SalesReturn':
        return 'SRV';
      case 'SalesReceipt':
        return 'RCP';
      default:
        return 'TX';
    }
  }

  static AccountingTransaction? getTransactionByReference({
    required String referenceType,
    required String referenceId,
    String? type,
  }) {
    if (!_initialized) initializeSync();
    final matches = _transactions.where((t) {
      if (t.referenceType != referenceType) return false;
      if (t.referenceId != referenceId) return false;
      if (type != null && t.type != type) return false;
      return true;
    }).toList();

    if (matches.isEmpty) return null;

    // Prefer the latest voucher for the same reference.
    matches.sort((a, b) {
      final ad = a.voucherDate;
      final bd = b.voucherDate;
      final cmp = bd.compareTo(ad);
      if (cmp != 0) return cmp;
      final ac = a.createdAt;
      final bc = b.createdAt;
      return bc.compareTo(ac);
    });
    return matches.first;
  }

  /// Check if a transaction was auto-created from POS Billing
  /// Returns true if transaction has referenceType='PosBilling' or
  /// if it references a SalesInvoice/Receipt that is related to POS Billing
  static bool isTransactionFromPosBilling(AccountingTransaction transaction) {
    if (!_initialized) initializeSync();

    // Direct reference to POS Billing
    if (transaction.referenceType == 'PosBilling') {
      return true;
    }

    // Check if it references a SalesInvoice that is from POS Billing
    if (transaction.referenceType == 'SalesInvoice' &&
        transaction.referenceId != null) {
      try {
        SalesManagementService.initializeSync();
        final invoice = SalesManagementService.getSalesInvoiceById(
            transaction.referenceId!);
        if (invoice != null &&
            SalesManagementService.isSalesInvoiceFromPosBilling(invoice)) {
          return true;
        }
      } catch (e) {
        // Ignore errors
      }
    }

    // Check if it references a Receipt that is from POS Billing
    if (transaction.referenceType == 'Receipt' &&
        transaction.referenceId != null) {
      try {
        SalesManagementService.initializeSync();
        final receipt =
            SalesManagementService.getReceiptById(transaction.referenceId!);
        if (receipt != null &&
            SalesManagementService.isReceiptFromPosBilling(receipt)) {
          return true;
        }
      } catch (e) {
        // Ignore errors
      }
    }

    return false;
  }

  static Future<AccountingTransaction> upsertTransactionForReference({
    required String type,
    required String referenceType,
    required String referenceId,
    required String referenceNo,
    required DateTime voucherDate,
    required String debitAccountId,
    required String creditAccountId,
    required double amount,
    String? narration,
    String approvalStatus = 'Pending',
    String? userId,
  }) async {
    await initialize();

    final existing = getTransactionByReference(
      referenceType: referenceType,
      referenceId: referenceId,
      type: type,
    );

    if (existing == null) {
      return createTransactionWithEntries(
        type: type,
        voucherDate: voucherDate,
        debitAccountId: debitAccountId,
        creditAccountId: creditAccountId,
        amount: amount,
        referenceNo: referenceNo,
        referenceType: referenceType,
        referenceId: referenceId,
        narration: narration,
        approvalStatus: approvalStatus,
        userId: userId,
      );
    }

    // Keep voucherNo/id, just update values and re-generate 2 payment entries.
    final updated = existing.copyWith(
      voucherDate: voucherDate,
      debitAccountId: debitAccountId,
      creditAccountId: creditAccountId,
      amount: amount,
      referenceNo: referenceNo,
      referenceType: referenceType,
      referenceId: referenceId,
      narration: narration,
      approvalStatus: approvalStatus,
    );

    return updateTransactionWithEntries(updated, userId: userId);
  }

  static String _generateNextVoucherNo(String type) {
    final prefix = _voucherPrefixForType(type);
    int max = 0;
    for (final t in _transactions.where((t) => t.type == type)) {
      final parts = t.voucherNo.split('-');
      if (parts.length == 2 && parts[0] == prefix) {
        final n = int.tryParse(parts[1]) ?? 0;
        if (n > max) max = n;
      }
    }
    final next = max + 1;
    return '$prefix-${next.toString().padLeft(6, '0')}';
  }

  static Future<AccountingTransaction> createTransactionWithEntries({
    required String type,
    required DateTime voucherDate,
    required String debitAccountId,
    required String creditAccountId,
    required double amount,
    String? referenceNo,
    String? referenceType,
    String? referenceId,
    String? narration,
    String approvalStatus = 'Pending',
    String? userId,
  }) async {
    await initialize();
    final debitAcc = getAccountById(debitAccountId);
    final creditAcc = getAccountById(creditAccountId);
    if (debitAcc == null || creditAcc == null) {
      throw Exception('Debit/Credit account not found');
    }
    if (amount <= 0) throw Exception('Amount must be greater than 0');

    final now = DateTime.now();
    final txnId = 'txn_${now.microsecondsSinceEpoch}';
    final voucherNo = _generateNextVoucherNo(type);

    final txn = AccountingTransaction(
      id: txnId,
      type: type,
      voucherNo: voucherNo,
      referenceNo: referenceNo,
      referenceType: referenceType,
      referenceId: referenceId,
      amount: amount,
      voucherDate: voucherDate,
      createdAt: now,
      debitAccountId: debitAccountId,
      creditAccountId: creditAccountId,
      narration: narration,
      approvalStatus: approvalStatus,
    );

    final p1 = PaymentEntry(
      id: 'pay_${now.microsecondsSinceEpoch}',
      transactionId: txnId,
      referenceNo: referenceNo,
      referenceType: referenceType,
      referenceId: referenceId,
      accountId: debitAccountId,
      accountNumber: debitAcc.accountNumber,
      debitAmount: amount,
      creditAmount: 0,
      paymentFor: 'Debit',
      voucherDate: voucherDate,
      narration: narration,
      approvalStatus: approvalStatus,
      createdAt: now,
    );
    final p2 = PaymentEntry(
      id: 'pay_${now.microsecondsSinceEpoch + 1}',
      transactionId: txnId,
      referenceNo: referenceNo,
      referenceType: referenceType,
      referenceId: referenceId,
      accountId: creditAccountId,
      accountNumber: creditAcc.accountNumber,
      debitAmount: 0,
      creditAmount: amount,
      paymentFor: 'Credit',
      voucherDate: voucherDate,
      narration: narration,
      approvalStatus: approvalStatus,
      createdAt: now,
    );

    _transactions.add(txn);
    _payments.addAll([p1, p2]);
    await _saveTransactionsToFile();
    await _savePaymentsToFile();

    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Accounts & Finance',
        action: 'Created',
        entityType: 'Transaction',
        entityId: txn.id,
        entityName: txn.voucherNo,
        details: 'Created $type transaction (${txn.voucherNo})',
      );
    }

    return txn;
  }

  static Future<AccountingTransaction> updateTransactionWithEntries(
    AccountingTransaction transaction, {
    String? userId,
  }) async {
    await initialize();
    final idx = _transactions.indexWhere((t) => t.id == transaction.id);
    if (idx == -1) throw Exception('Transaction not found');

    final debitAcc = getAccountById(transaction.debitAccountId);
    final creditAcc = getAccountById(transaction.creditAccountId);
    if (debitAcc == null || creditAcc == null) {
      throw Exception('Debit/Credit account not found');
    }

    final now = DateTime.now();
    _transactions[idx] = transaction.copyWith(updatedAt: now);

    // Replace payment entries with exactly 2 entries
    _payments.removeWhere((p) => p.transactionId == transaction.id);
    _payments.addAll([
      PaymentEntry(
        id: 'pay_${now.microsecondsSinceEpoch}',
        transactionId: transaction.id,
        referenceNo: transaction.referenceNo,
        referenceType: transaction.referenceType,
        referenceId: transaction.referenceId,
        accountId: transaction.debitAccountId,
        accountNumber: debitAcc.accountNumber,
        debitAmount: transaction.amount,
        creditAmount: 0,
        paymentFor: 'Debit',
        voucherDate: transaction.voucherDate,
        narration: transaction.narration,
        approvalStatus: transaction.approvalStatus,
        createdAt: now,
      ),
      PaymentEntry(
        id: 'pay_${now.microsecondsSinceEpoch + 1}',
        transactionId: transaction.id,
        referenceNo: transaction.referenceNo,
        referenceType: transaction.referenceType,
        referenceId: transaction.referenceId,
        accountId: transaction.creditAccountId,
        accountNumber: creditAcc.accountNumber,
        debitAmount: 0,
        creditAmount: transaction.amount,
        paymentFor: 'Credit',
        voucherDate: transaction.voucherDate,
        narration: transaction.narration,
        approvalStatus: transaction.approvalStatus,
        createdAt: now,
      ),
    ]);

    await _saveTransactionsToFile();
    await _savePaymentsToFile();

    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Accounts & Finance',
        action: 'Updated',
        entityType: 'Transaction',
        entityId: transaction.id,
        entityName: transaction.voucherNo,
        details:
            'Updated ${transaction.type} transaction (${transaction.voucherNo})',
      );
    }

    return _transactions[idx];
  }

  static Future<void> deleteTransaction(String id, {String? userId}) async {
    await initialize();
    final txn = _transactions.firstWhere((t) => t.id == id, orElse: () {
      throw Exception('Transaction not found');
    });
    _transactions.removeWhere((t) => t.id == id);
    _payments.removeWhere((p) => p.transactionId == id);
    await _saveTransactionsToFile();
    await _savePaymentsToFile();

    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Accounts & Finance',
        action: 'Deleted',
        entityType: 'Transaction',
        entityId: id,
        entityName: txn.voucherNo,
        details: 'Deleted ${txn.type} transaction (${txn.voucherNo})',
      );
    }
  }

  /// Lookup a reference (invoice/sale number) from Sales module and return the total amount.
  /// Supports Sales Invoice (invoiceNumber) and POS Billing (saleNumber).
  static Future<Map<String, dynamic>?> lookupReferenceByNumber(
    String referenceNo,
  ) async {
    final q = referenceNo.trim().toLowerCase();
    if (q.isEmpty) return null;

    await SalesManagementService.initialize();

    final inv = SalesManagementService.getSalesInvoices().where(
      (i) => i.invoiceNumber.trim().toLowerCase() == q,
    );
    if (inv.isNotEmpty) {
      final i = inv.first;
      return {
        'referenceType': 'SalesInvoice',
        'referenceId': i.id,
        'referenceNo': i.invoiceNumber,
        'amount': i.totalAmount,
        'voucherDate': i.invoiceDate,
      };
    }

    final bill = SalesManagementService.getPosBillings().where(
      (b) => b.saleNumber.trim().toLowerCase() == q,
    );
    if (bill.isNotEmpty) {
      final b = bill.first;
      return {
        'referenceType': 'PosBilling',
        'referenceId': b.id,
        'referenceNo': b.saleNumber,
        'amount': b.totalAmount,
        'voucherDate': b.createdAt,
      };
    }

    return null;
  }

  // Account Group CRUD
  static List<AccountGroup> getAccountGroups() {
    if (!_initialized) {
      initializeSync();
    }
    return List.unmodifiable(_accountGroups);
  }

  static AccountGroup? getAccountGroupById(String id) {
    if (!_initialized) {
      initializeSync();
    }
    try {
      return _accountGroups.firstWhere((g) => g.id == id);
    } catch (e) {
      return null;
    }
  }

  // Generate next group code (1, 2, 3, ...)
  static String _generateNextGroupCode() {
    if (_accountGroups.isEmpty) {
      return '1';
    }
    // Extract numeric codes and find the max
    int maxCode = 0;
    for (var group in _accountGroups) {
      final codeNum = int.tryParse(group.code) ?? 0;
      if (codeNum > maxCode) {
        maxCode = codeNum;
      }
    }
    return (maxCode + 1).toString();
  }

  static Future<AccountGroup> createAccountGroup(AccountGroup group,
      {String? userId}) async {
    await initialize();
    // Auto-generate code if not provided
    final code = group.code.isEmpty ? _generateNextGroupCode() : group.code;
    final newGroup = group.copyWith(code: code);
    _accountGroups.add(newGroup);
    await _saveAccountGroupsToFile();

    // Log activity
    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Accounts & Finance',
        action: 'Created',
        entityType: 'Account Group',
        entityId: newGroup.id,
        entityName: newGroup.name,
        details:
            'Created account group: ${newGroup.name} (Code: ${newGroup.code})',
      );
    }

    return newGroup;
  }

  static Future<AccountGroup> updateAccountGroup(AccountGroup group,
      {String? userId}) async {
    await initialize();
    final index = _accountGroups.indexWhere((g) => g.id == group.id);
    if (index != -1) {
      final oldGroup = _accountGroups[index];
      _accountGroups[index] = group.copyWith(updatedAt: DateTime.now());
      await _saveAccountGroupsToFile();

      // Log activity
      if (userId != null) {
        final currentUser = UserManagementService.getUserById(userId);
        final changes = <String, dynamic>{};
        if (oldGroup.name != group.name) {
          changes['name'] = '${oldGroup.name} → ${group.name}';
        }
        if (oldGroup.code != group.code) {
          changes['code'] = '${oldGroup.code} → ${group.code}';
        }

        await ActivityLogService.log(
          userId: userId,
          userName: currentUser?.fullName ?? currentUser?.username,
          module: 'Accounts & Finance',
          action: 'Updated',
          entityType: 'Account Group',
          entityId: group.id,
          entityName: group.name,
          details: 'Updated account group: ${group.name}',
          changes: changes.isNotEmpty ? changes : null,
        );
      }

      return _accountGroups[index];
    }
    throw Exception('Account group not found');
  }

  static Future<void> deleteAccountGroup(String id, {String? userId}) async {
    await initialize();
    final group = getAccountGroupById(id);

    // Check if group is used by categories
    final categoriesUsingGroup =
        _accountCategories.where((c) => c.groupId == id).toList();
    if (categoriesUsingGroup.isNotEmpty) {
      throw Exception(
          'Cannot delete account group. It is used by ${categoriesUsingGroup.length} category(ies).');
    }

    _accountGroups.removeWhere((g) => g.id == id);
    await _saveAccountGroupsToFile();

    // Log activity
    if (userId != null && group != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Accounts & Finance',
        action: 'Deleted',
        entityType: 'Account Group',
        entityId: id,
        entityName: group.name,
        details: 'Deleted account group: ${group.name}',
      );
    }
  }

  // Account Category CRUD
  static List<AccountCategory> getAccountCategories() {
    if (!_initialized) {
      initializeSync();
    }
    return List.unmodifiable(_accountCategories);
  }

  static AccountCategory? getAccountCategoryById(String id) {
    if (!_initialized) {
      initializeSync();
    }
    try {
      return _accountCategories.firstWhere((c) => c.id == id);
    } catch (e) {
      return null;
    }
  }

  static List<AccountCategory> getAccountCategoriesByGroupId(String groupId) {
    if (!_initialized) {
      initializeSync();
    }
    return _accountCategories.where((c) => c.groupId == groupId).toList();
  }

  // Generate next category code based on group (1001, 1002, ... for group 1, 2001, 2002, ... for group 2)
  static String _generateNextCategoryCode(String groupId) {
    final group = getAccountGroupById(groupId);
    if (group == null) {
      throw Exception('Account group not found');
    }

    final groupCode = int.tryParse(group.code) ?? 0;
    final baseCode = groupCode * 1000; // 1 -> 1000, 2 -> 2000, etc.

    // Get all categories for this group
    final groupCategories =
        _accountCategories.where((c) => c.groupId == groupId).toList();

    if (groupCategories.isEmpty) {
      return (baseCode + 1).toString(); // First category: 1001, 2001, etc.
    }

    // Find max category code for this group
    int maxCode = baseCode;
    for (var cat in groupCategories) {
      final catCode = int.tryParse(cat.code) ?? 0;
      if (catCode > maxCode &&
          catCode >= baseCode &&
          catCode < baseCode + 1000) {
        maxCode = catCode;
      }
    }

    return (maxCode + 1).toString();
  }

  static Future<AccountCategory> createAccountCategory(AccountCategory category,
      {String? userId}) async {
    await initialize();
    // Auto-generate code if not provided
    final code = category.code.isEmpty
        ? _generateNextCategoryCode(category.groupId)
        : category.code;
    final newCategory = category.copyWith(code: code);
    _accountCategories.add(newCategory);
    await _saveAccountCategoriesToFile();

    // Log activity
    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Accounts & Finance',
        action: 'Created',
        entityType: 'Account Category',
        entityId: category.id,
        entityName: category.name,
        details: 'Created account category: ${category.name}',
      );
    }

    return category;
  }

  static Future<AccountCategory> updateAccountCategory(AccountCategory category,
      {String? userId}) async {
    await initialize();
    final index = _accountCategories.indexWhere((c) => c.id == category.id);
    if (index != -1) {
      final oldCategory = _accountCategories[index];
      _accountCategories[index] = category.copyWith(updatedAt: DateTime.now());
      await _saveAccountCategoriesToFile();

      // Log activity
      if (userId != null) {
        final currentUser = UserManagementService.getUserById(userId);
        final changes = <String, dynamic>{};
        if (oldCategory.name != category.name) {
          changes['name'] = '${oldCategory.name} → ${category.name}';
        }
        if (oldCategory.code != category.code) {
          changes['code'] = '${oldCategory.code} → ${category.code}';
        }
        if (oldCategory.groupId != category.groupId) {
          changes['groupId'] = '${oldCategory.groupId} → ${category.groupId}';
        }

        await ActivityLogService.log(
          userId: userId,
          userName: currentUser?.fullName ?? currentUser?.username,
          module: 'Accounts & Finance',
          action: 'Updated',
          entityType: 'Account Category',
          entityId: category.id,
          entityName: category.name,
          details: 'Updated account category: ${category.name}',
          changes: changes.isNotEmpty ? changes : null,
        );
      }

      return _accountCategories[index];
    }
    throw Exception('Account category not found');
  }

  static Future<void> deleteAccountCategory(String id, {String? userId}) async {
    await initialize();
    final category = getAccountCategoryById(id);

    // Check if category is used by accounts
    final accountsUsingCategory =
        _accounts.where((a) => a.categoryId == id).toList();
    if (accountsUsingCategory.isNotEmpty) {
      throw Exception(
          'Cannot delete account category. It is used by ${accountsUsingCategory.length} account(s).');
    }

    _accountCategories.removeWhere((c) => c.id == id);
    await _saveAccountCategoriesToFile();

    // Log activity
    if (userId != null && category != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Accounts & Finance',
        action: 'Deleted',
        entityType: 'Account Category',
        entityId: id,
        entityName: category.name,
        details: 'Deleted account category: ${category.name}',
      );
    }
  }

  // Account CRUD
  static List<Account> getAccounts() {
    if (!_initialized) {
      initializeSync();
    }
    return List.unmodifiable(_accounts);
  }

  static Account? getAccountById(String id) {
    if (!_initialized) {
      initializeSync();
    }
    try {
      return _accounts.firstWhere((a) => a.id == id);
    } catch (e) {
      return null;
    }
  }

  static Account? getAccountByNumber(String accountNumber) {
    if (!_initialized) {
      initializeSync();
    }
    try {
      return _accounts.firstWhere((a) => a.accountNumber == accountNumber);
    } catch (e) {
      return null;
    }
  }

  static List<Account> getAccountsByGroupId(String groupId) {
    if (!_initialized) {
      initializeSync();
    }
    return _accounts.where((a) => a.groupId == groupId).toList();
  }

  static List<Account> getAccountsByCategoryId(String categoryId) {
    if (!_initialized) {
      initializeSync();
    }
    return _accounts.where((a) => a.categoryId == categoryId).toList();
  }

  // Generate next account number based on category (1001001, 1001002, ... for category 1001)
  static String _generateNextAccountNumber(String categoryId) {
    final category = getAccountCategoryById(categoryId);
    if (category == null) {
      throw Exception('Account category not found');
    }

    final categoryCode = int.tryParse(category.code) ?? 0;
    final baseCode =
        categoryCode * 1000; // 1001 -> 1001000, 2001 -> 2001000, etc.

    // Get all accounts for this category
    final categoryAccounts =
        _accounts.where((a) => a.categoryId == categoryId).toList();

    if (categoryAccounts.isEmpty) {
      return (baseCode + 1).toString(); // First account: 1001001, 2001001, etc.
    }

    // Find max account number for this category
    int maxCode = baseCode;
    for (var acc in categoryAccounts) {
      final accCode = int.tryParse(acc.accountNumber) ?? 0;
      if (accCode > maxCode &&
          accCode >= baseCode &&
          accCode < baseCode + 1000) {
        maxCode = accCode;
      }
    }

    return (maxCode + 1).toString();
  }

  static String _generateNextChildAccountNumber(String parentAccountId) {
    final parent = getAccountById(parentAccountId);
    if (parent == null) {
      throw Exception('Parent account not found');
    }

    final parentCode = int.tryParse(parent.accountNumber) ?? 0;
    final baseCode = parentCode * 1000; // 1001001 -> 1001001000

    final directChildren =
        _accounts.where((a) => a.parentId == parentAccountId).toList();

    if (directChildren.isEmpty) {
      return (baseCode + 1).toString();
    }

    int maxCode = baseCode;
    for (final acc in directChildren) {
      final accCode = int.tryParse(acc.accountNumber) ?? 0;
      if (accCode > maxCode &&
          accCode >= baseCode &&
          accCode < baseCode + 1000) {
        maxCode = accCode;
      }
    }

    return (maxCode + 1).toString();
  }

  /// Public helper used by UI for preview + by create/update for consistent numbering.
  /// If [parentId] is provided, the next account number will be generated under that parent
  /// as `parentNumber + next(3 digits)`.
  static String generateNextAccountNumber({
    required String categoryId,
    String? parentId,
    String? excludeAccountId,
  }) {
    if (!_initialized) {
      initializeSync();
    }

    if (parentId != null && parentId.isNotEmpty) {
      final parent = getAccountById(parentId);
      if (parent == null) {
        throw Exception('Parent account not found');
      }
      // Keep hierarchy consistent: parent must be in the same category.
      if (parent.categoryId != categoryId) {
        throw Exception(
            'Parent account must belong to the same category as the account.');
      }
      return _generateNextChildAccountNumber(parentId);
    }

    // Category-level numbering (no parent)
    if (excludeAccountId == null) {
      return _generateNextAccountNumber(categoryId);
    }

    // When previewing on edit, ignore the current account code if it already exists in range
    final category = getAccountCategoryById(categoryId);
    if (category == null) {
      throw Exception('Account category not found');
    }

    final categoryCode = int.tryParse(category.code) ?? 0;
    final baseCode = categoryCode * 1000;
    final categoryAccounts = _accounts
        .where((a) => a.categoryId == categoryId && a.id != excludeAccountId)
        .toList();
    if (categoryAccounts.isEmpty) return (baseCode + 1).toString();
    int maxCode = baseCode;
    for (var acc in categoryAccounts) {
      final accCode = int.tryParse(acc.accountNumber) ?? 0;
      if (accCode > maxCode &&
          accCode >= baseCode &&
          accCode < baseCode + 1000) {
        maxCode = accCode;
      }
    }
    return (maxCode + 1).toString();
  }

  static Future<Account> createAccount(Account account,
      {String? userId}) async {
    await initialize();
    // Auto-generate account number if not provided
    final accountNumber = account.accountNumber.isEmpty
        ? generateNextAccountNumber(
            categoryId: account.categoryId,
            parentId: account.parentId,
          )
        : account.accountNumber;
    final newAccount = account.copyWith(accountNumber: accountNumber);
    _accounts.add(newAccount);
    await _saveAccountsToFile();

    // Auto-create chart of account node
    final node = ChartOfAccountNode(
      id: 'coa_${DateTime.now().millisecondsSinceEpoch}',
      accountId: account.id,
      parentNodeId: account.parentId != null
          ? _getNodeIdByAccountId(account.parentId!)
          : null,
      level: account.parentId != null
          ? (_getNodeLevelByAccountId(account.parentId!) + 1)
          : 0,
      displayOrder: _accounts.length,
      createdAt: DateTime.now(),
    );
    _chartOfAccountNodes.add(node);
    await _saveChartOfAccountsToFile();

    // Log activity
    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Accounts & Finance',
        action: 'Created',
        entityType: 'Account',
        entityId: newAccount.id,
        entityName: newAccount.name,
        details:
            'Created account: ${newAccount.name} (Account #: ${newAccount.accountNumber})',
      );
    }

    return newAccount;
  }

  static Future<Account> updateAccount(Account account,
      {String? userId}) async {
    await initialize();
    final index = _accounts.indexWhere((a) => a.id == account.id);
    if (index != -1) {
      final oldAccount = _accounts[index];

      String nextNumber = account.accountNumber;
      final parentChanged = oldAccount.parentId != account.parentId;
      final categoryChanged = oldAccount.categoryId != account.categoryId;
      if (parentChanged || categoryChanged) {
        // Re-generate account number based on new category/parent.
        nextNumber = generateNextAccountNumber(
          categoryId: account.categoryId,
          parentId: account.parentId,
          excludeAccountId: account.id,
        );
      }

      _accounts[index] = account.copyWith(
        accountNumber: nextNumber,
        updatedAt: DateTime.now(),
      );
      await _saveAccountsToFile();

      // Update chart of account node if parent changed
      if (oldAccount.parentId != account.parentId) {
        final nodeIndex =
            _chartOfAccountNodes.indexWhere((n) => n.accountId == account.id);
        if (nodeIndex != -1) {
          _chartOfAccountNodes[nodeIndex] =
              _chartOfAccountNodes[nodeIndex].copyWith(
            parentNodeId: account.parentId != null
                ? _getNodeIdByAccountId(account.parentId!)
                : null,
            level: account.parentId != null
                ? (_getNodeLevelByAccountId(account.parentId!) + 1)
                : 0,
            updatedAt: DateTime.now(),
          );
          await _saveChartOfAccountsToFile();
        }
      }

      // Log activity
      if (userId != null) {
        final currentUser = UserManagementService.getUserById(userId);
        final changes = <String, dynamic>{};
        if (oldAccount.name != account.name) {
          changes['name'] = '${oldAccount.name} → ${account.name}';
        }
        if (oldAccount.accountNumber != account.accountNumber) {
          changes['accountNumber'] =
              '${oldAccount.accountNumber} → ${account.accountNumber}';
        }
        if (oldAccount.type != account.type) {
          changes['type'] = '${oldAccount.type} → ${account.type}';
        }

        await ActivityLogService.log(
          userId: userId,
          userName: currentUser?.fullName ?? currentUser?.username,
          module: 'Accounts & Finance',
          action: 'Updated',
          entityType: 'Account',
          entityId: account.id,
          entityName: account.name,
          details: 'Updated account: ${account.name}',
          changes: changes.isNotEmpty ? changes : null,
        );
      }

      return _accounts[index];
    }
    throw Exception('Account not found');
  }

  static Future<void> deleteAccount(String id, {String? userId}) async {
    await initialize();
    final account = getAccountById(id);

    if (account?.isSystemAccount == true) {
      throw Exception('Cannot delete system account.');
    }

    // Check if account has child accounts
    final childAccounts = _accounts.where((a) => a.parentId == id).toList();
    if (childAccounts.isNotEmpty) {
      throw Exception(
          'Cannot delete account. It has ${childAccounts.length} sub-account(s).');
    }

    _accounts.removeWhere((a) => a.id == id);

    // Remove from chart of accounts
    _chartOfAccountNodes.removeWhere((n) => n.accountId == id);

    await _saveAccountsToFile();
    await _saveChartOfAccountsToFile();

    // Log activity
    if (userId != null && account != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Accounts & Finance',
        action: 'Deleted',
        entityType: 'Account',
        entityId: id,
        entityName: account.name,
        details: 'Deleted account: ${account.name}',
      );
    }
  }

  // Chart of Accounts helpers
  static List<ChartOfAccountNode> getChartOfAccountNodes() {
    if (!_initialized) {
      initializeSync();
    }
    return List.unmodifiable(_chartOfAccountNodes);
  }

  static String? _getNodeIdByAccountId(String accountId) {
    try {
      return _chartOfAccountNodes
          .firstWhere((n) => n.accountId == accountId)
          .id;
    } catch (e) {
      return null;
    }
  }

  static int _getNodeLevelByAccountId(String accountId) {
    try {
      return _chartOfAccountNodes
          .firstWhere((n) => n.accountId == accountId)
          .level;
    } catch (e) {
      return 0;
    }
  }

  // Helper methods
  static int getAccountCountByGroupId(String groupId) {
    return _accounts.where((a) => a.groupId == groupId).length;
  }

  static int getAccountCountByCategoryId(String categoryId) {
    return _accounts.where((a) => a.categoryId == categoryId).length;
  }

  static int getCategoryCountByGroupId(String groupId) {
    return _accountCategories.where((c) => c.groupId == groupId).length;
  }
}
