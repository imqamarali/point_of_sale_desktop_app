import '../models/pos_billing.dart';
import '../models/sales_invoice.dart';
import '../models/sales_return.dart';
import '../models/receipt.dart';
import 'activity_log_service.dart';
import 'user_management_service.dart';
import 'account_management_service.dart';
import '../server/database_file_service.dart';

class SalesManagementService {
  // In-memory storage
  static List<PosBilling> _posBillings = [];
  static List<SalesInvoice> _salesInvoices = [];
  static List<SalesReturn> _salesReturns = [];
  static List<Receipt> _receipts = [];

  static bool _initialized = false;
  static const String _posBillingsFileName = 'pos_billings.json';
  static const String _salesInvoicesFileName = 'sales_invoices.json';
  static const String _salesReturnsFileName = 'sales_returns.json';
  static const String _receiptsFileName = 'receipts.json';

  // Load from files using central DatabaseFileService
  static Future<List<PosBilling>> _loadPosBillingsFromFile() async {
    return DatabaseFileService.loadJsonArray<PosBilling>(
      _posBillingsFileName,
      (json) => PosBilling.fromJson(json),
    );
  }

  static Future<List<SalesInvoice>> _loadSalesInvoicesFromFile() async {
    return DatabaseFileService.loadJsonArray<SalesInvoice>(
      _salesInvoicesFileName,
      (json) => SalesInvoice.fromJson(json),
    );
  }

  static Future<List<SalesReturn>> _loadSalesReturnsFromFile() async {
    return DatabaseFileService.loadJsonArray<SalesReturn>(
      _salesReturnsFileName,
      (json) => SalesReturn.fromJson(json),
    );
  }

  static Future<List<Receipt>> _loadReceiptsFromFile() async {
    return DatabaseFileService.loadJsonArray<Receipt>(
      _receiptsFileName,
      (json) => Receipt.fromJson(json),
    );
  }

  // Save to files using central DatabaseFileService
  static Future<void> _savePosBillingsToFile() async {
    await DatabaseFileService.saveJsonArray<PosBilling>(
      _posBillingsFileName,
      _posBillings,
      (billing) => billing.toJson(),
    );
  }

  static Future<void> _saveSalesInvoicesToFile() async {
    await DatabaseFileService.saveJsonArray<SalesInvoice>(
      _salesInvoicesFileName,
      _salesInvoices,
      (invoice) => invoice.toJson(),
    );
  }

  static Future<void> _saveSalesReturnsToFile() async {
    await DatabaseFileService.saveJsonArray<SalesReturn>(
      _salesReturnsFileName,
      _salesReturns,
      (returnItem) => returnItem.toJson(),
    );
  }

  static Future<void> _saveReceiptsToFile() async {
    await DatabaseFileService.saveJsonArray<Receipt>(
      _receiptsFileName,
      _receipts,
      (receipt) => receipt.toJson(),
    );
  }

  // Initialize
  static Future<void> initialize() async {
    if (_initialized) return;

    // Try to load from files first
    final loadedPosBillings = await _loadPosBillingsFromFile();
    final loadedSalesInvoices = await _loadSalesInvoicesFromFile();
    final loadedSalesReturns = await _loadSalesReturnsFromFile();
    final loadedReceipts = await _loadReceiptsFromFile();

    if (loadedPosBillings.isNotEmpty ||
        loadedSalesInvoices.isNotEmpty ||
        loadedSalesReturns.isNotEmpty ||
        loadedReceipts.isNotEmpty) {
      // Use loaded data
      _posBillings = loadedPosBillings;
      _salesInvoices = loadedSalesInvoices;
      _salesReturns = loadedSalesReturns;
      _receipts = loadedReceipts;
    } else {
      // Initialize with empty data
      _posBillings = [];
      _salesInvoices = [];
      _salesReturns = [];
      _receipts = [];

      // Save empty data to files
      await _savePosBillingsToFile();
      await _saveSalesInvoicesToFile();
      await _saveSalesReturnsToFile();
      await _saveReceiptsToFile();
    }

    _initialized = true;
  }

  static void initializeSync() {
    // This is a no-op if already initialized
  }

  // Refresh data from files (reloads from files even if already initialized)
  static Future<void> refreshFromFiles() async {
    final loadedPosBillings = await _loadPosBillingsFromFile();
    final loadedSalesInvoices = await _loadSalesInvoicesFromFile();
    final loadedSalesReturns = await _loadSalesReturnsFromFile();
    final loadedReceipts = await _loadReceiptsFromFile();

    _posBillings = loadedPosBillings;
    _salesInvoices = loadedSalesInvoices;
    _salesReturns = loadedSalesReturns;
    _receipts = loadedReceipts;

    // Ensure initialized flag is set
    if (!_initialized) {
      _initialized = true;
    }
  }

  static void clearData() {
    _posBillings.clear();
    _salesInvoices.clear();
    _salesReturns.clear();
    _receipts.clear();
    _initialized = false;
  }

  // Generate next sale number (SALE-YYYY-0001, SALE-YYYY-0002, ...)
  static String _generateNextSaleNumber() {
    final year = DateTime.now().year;
    final prefix = 'SALE-$year-';
    int maxNum = 0;
    for (var billing in _posBillings) {
      if (billing.saleNumber.startsWith(prefix)) {
        final numStr = billing.saleNumber.replaceFirst(prefix, '');
        final num = int.tryParse(numStr) ?? 0;
        if (num > maxNum) maxNum = num;
      }
    }
    return '$prefix${(maxNum + 1).toString().padLeft(4, '0')}';
  }

  // Generate next invoice number (INV-YYYY-0001, INV-YYYY-0002, ...)
  static String _generateNextInvoiceNumber() {
    final year = DateTime.now().year;
    final prefix = 'INV-$year-';
    int maxNum = 0;
    for (var invoice in _salesInvoices) {
      if (invoice.invoiceNumber.startsWith(prefix)) {
        final numStr = invoice.invoiceNumber.replaceFirst(prefix, '');
        final num = int.tryParse(numStr) ?? 0;
        if (num > maxNum) maxNum = num;
      }
    }
    return '$prefix${(maxNum + 1).toString().padLeft(4, '0')}';
  }

  // Generate next return number (RET-YYYY-0001, RET-YYYY-0002, ...)
  static String _generateNextReturnNumber() {
    final year = DateTime.now().year;
    final prefix = 'RET-$year-';
    int maxNum = 0;
    for (var returnItem in _salesReturns) {
      if (returnItem.returnNumber.startsWith(prefix)) {
        final numStr = returnItem.returnNumber.replaceFirst(prefix, '');
        final num = int.tryParse(numStr) ?? 0;
        if (num > maxNum) maxNum = num;
      }
    }
    return '$prefix${(maxNum + 1).toString().padLeft(4, '0')}';
  }

  // Generate next receipt number (RCP-YYYY-0001, RCP-YYYY-0002, ...)
  static String _generateNextReceiptNumber() {
    final year = DateTime.now().year;
    final prefix = 'RCP-$year-';
    int maxNum = 0;
    for (var receipt in _receipts) {
      if (receipt.receiptNumber.startsWith(prefix)) {
        final numStr = receipt.receiptNumber.replaceFirst(prefix, '');
        final num = int.tryParse(numStr) ?? 0;
        if (num > maxNum) maxNum = num;
      }
    }
    return '$prefix${(maxNum + 1).toString().padLeft(4, '0')}';
  }

  // POS Billing CRUD
  static List<PosBilling> getPosBillings() {
    if (!_initialized) {
      initializeSync();
    }
    return List.unmodifiable(_posBillings);
  }

  // Get POS Billings with refresh (for screens that need latest data)
  static Future<List<PosBilling>> getPosBillingsRefreshed() async {
    await refreshFromFiles();
    return List.unmodifiable(_posBillings);
  }

  // Load filtered POS Billings from file (on-demand loading)
  static Future<List<PosBilling>> loadPosBillingsFiltered({
    String? searchQuery,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    // Refresh from server/files first to get latest data
    await refreshFromFiles();
    final allBillings = _posBillings;

    var filtered = allBillings;

    // Date filtering
    if (startDate != null || endDate != null) {
      filtered = filtered.where((billing) {
        final billingDate = DateTime(billing.createdAt.year,
            billing.createdAt.month, billing.createdAt.day);
        if (startDate != null) {
          final start =
              DateTime(startDate.year, startDate.month, startDate.day);
          if (billingDate.isBefore(start)) return false;
        }
        if (endDate != null) {
          final end = DateTime(endDate.year, endDate.month, endDate.day);
          if (billingDate.isAfter(end)) return false;
        }
        return true;
      }).toList();
    }

    // Search filtering
    if (searchQuery != null && searchQuery.isNotEmpty) {
      final query = searchQuery.toLowerCase();
      filtered = filtered.where((billing) {
        return billing.saleNumber.toLowerCase().contains(query) ||
            (billing.customerName?.toLowerCase().contains(query) ?? false) ||
            billing.paymentMethod.toLowerCase().contains(query);
      }).toList();
    }

    // Sort by date (newest first)
    filtered.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return filtered;
  }

  static PosBilling? getPosBillingById(String id) {
    if (!_initialized) {
      initializeSync();
    }
    try {
      return _posBillings.firstWhere((b) => b.id == id);
    } catch (e) {
      return null;
    }
  }

  static Future<PosBilling> createPosBilling(PosBilling billing,
      {String? userId}) async {
    await initialize();
    // Auto-generate sale number if not provided
    final saleNumber = billing.saleNumber.isEmpty
        ? _generateNextSaleNumber()
        : billing.saleNumber;
    final newBilling = billing.copyWith(saleNumber: saleNumber);
    _posBillings.add(newBilling);
    await _savePosBillingsToFile();

    // Log activity
    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Sales & Billing',
        action: 'Created',
        entityType: 'POS Billing',
        entityId: newBilling.id,
        entityName: newBilling.saleNumber,
        details:
            'Created POS sale: ${newBilling.saleNumber} - Total: \$${newBilling.totalAmount.toStringAsFixed(2)}',
      );
    }

    return newBilling;
  }

  static Future<PosBilling> updatePosBilling(PosBilling billing,
      {String? userId}) async {
    await initialize();
    final index = _posBillings.indexWhere((b) => b.id == billing.id);
    if (index != -1) {
      _posBillings[index] = billing.copyWith(updatedAt: DateTime.now());
      await _savePosBillingsToFile();

      // Log activity
      if (userId != null) {
        final currentUser = UserManagementService.getUserById(userId);
        await ActivityLogService.log(
          userId: userId,
          userName: currentUser?.fullName ?? currentUser?.username,
          module: 'Sales & Billing',
          action: 'Updated',
          entityType: 'POS Billing',
          entityId: billing.id,
          entityName: billing.saleNumber,
          details: 'Updated POS sale: ${billing.saleNumber}',
        );
      }

      return _posBillings[index];
    }
    throw Exception('POS Billing not found');
  }

  /// Check if a Sales Invoice is related to a POS Billing entry
  /// (Invoices created from POS Billing have id ending with '_inv')
  static bool isSalesInvoiceFromPosBilling(SalesInvoice invoice) {
    return invoice.id.endsWith('_inv');
  }

  /// Check if a Receipt is related to a POS Billing entry
  static bool isReceiptFromPosBilling(Receipt receipt) {
    if (!_initialized) initializeSync();
    return _posBillings.any((b) => b.id == receipt.saleId);
  }

  /// Get the POS Billing ID that a Sales Invoice is related to (if any)
  /// Returns null if not related to POS Billing
  static String? getPosBillingIdForSalesInvoice(SalesInvoice invoice) {
    if (!isSalesInvoiceFromPosBilling(invoice)) return null;
    if (!_initialized) initializeSync();
    // Find receipt with matching saleId that points to a POS Billing
    final receipt = _receipts.firstWhere(
      (r) => _posBillings.any((b) => b.id == r.saleId),
      orElse: () => Receipt(
        id: '',
        receiptNumber: '',
        saleId: '',
        amount: 0,
        paymentMethod: 'Cash',
        paymentDate: DateTime.now(),
        createdBy: '',
        createdAt: DateTime.now(),
      ),
    );
    if (receipt.id.isEmpty) return null;
    return receipt.saleId;
  }

  static Future<void> deletePosBilling(String id, {String? userId}) async {
    await initialize();
    await AccountManagementService.initialize();
    final index = _posBillings.indexWhere((b) => b.id == id);
    if (index != -1) {
      final billing = _posBillings[index];

      // Find related Receipts first (before deletion)
      final relatedReceipts = _receipts.where((r) => r.saleId == id).toList();
      final relatedReceiptIds = relatedReceipts.map((r) => r.id).toList();

      // Find related Sales Invoices (those with id ending in '_inv' created from POS Billing)
      // We can identify them by checking if invoice id ends with '_inv'
      // and if there's a receipt with saleId matching this POS Billing
      final relatedInvoices = _salesInvoices.where((inv) {
        // Check if invoice id ends with '_inv' (created from POS Billing)
        if (!inv.id.endsWith('_inv')) return false;
        // Verify it's related by checking if there's a receipt with this saleId
        return relatedReceipts.isNotEmpty;
      }).toList();
      final relatedInvoiceIds = relatedInvoices.map((inv) => inv.id).toList();

      // Delete transactions directly related to POS Billing first
      final posBillingTxns = AccountManagementService.getTransactions()
          .where((t) => t.referenceType == 'PosBilling' && t.referenceId == id)
          .toList();
      for (final txn in posBillingTxns) {
        await AccountManagementService.deleteTransaction(
          txn.id,
          userId: userId,
        );
      }

      // Delete transactions related to Receipts
      for (final receipt in relatedReceipts) {
        final receiptTxn = AccountManagementService.getTransactionByReference(
          referenceType: 'Receipt',
          referenceId: receipt.id,
        );
        if (receiptTxn != null) {
          await AccountManagementService.deleteTransaction(
            receiptTxn.id,
            userId: userId,
          );
        }
      }

      // Delete transactions related to Sales Invoices
      for (final invoice in relatedInvoices) {
        final invoiceTxn = AccountManagementService.getTransactionByReference(
          referenceType: 'SalesInvoice',
          referenceId: invoice.id,
        );
        if (invoiceTxn != null) {
          await AccountManagementService.deleteTransaction(
            invoiceTxn.id,
            userId: userId,
          );
        }
      }

      // Delete related Receipts
      _receipts.removeWhere((r) => relatedReceiptIds.contains(r.id));
      await _saveReceiptsToFile();

      // Delete related Sales Invoices
      _salesInvoices.removeWhere((i) => relatedInvoiceIds.contains(i.id));
      await _saveSalesInvoicesToFile();

      // Delete the POS Billing entry
      _posBillings.removeAt(index);
      await _savePosBillingsToFile();

      // Log activity
      if (userId != null) {
        final currentUser = UserManagementService.getUserById(userId);
        await ActivityLogService.log(
          userId: userId,
          userName: currentUser?.fullName ?? currentUser?.username,
          module: 'Sales & Billing',
          action: 'Deleted',
          entityType: 'POS Billing',
          entityId: id,
          entityName: billing.saleNumber,
          details:
              'Deleted POS sale: ${billing.saleNumber} (and all related entries)',
        );
      }
    }
  }

  // Sales Invoice CRUD
  static List<SalesInvoice> getSalesInvoices() {
    if (!_initialized) {
      initializeSync();
    }
    return List.unmodifiable(_salesInvoices);
  }

  // Get Sales Invoices with refresh (for screens that need latest data)
  static Future<List<SalesInvoice>> getSalesInvoicesRefreshed() async {
    await refreshFromFiles();
    return List.unmodifiable(_salesInvoices);
  }

  // Load filtered Sales Invoices from file (on-demand loading)
  static Future<List<SalesInvoice>> loadSalesInvoicesFiltered({
    String? searchQuery,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    // Refresh from server/files first to get latest data
    await refreshFromFiles();
    final allInvoices = _salesInvoices;

    var filtered = allInvoices;

    // Date filtering
    if (startDate != null || endDate != null) {
      filtered = filtered.where((invoice) {
        final invoiceDate = DateTime(invoice.createdAt.year,
            invoice.createdAt.month, invoice.createdAt.day);
        if (startDate != null) {
          final start =
              DateTime(startDate.year, startDate.month, startDate.day);
          if (invoiceDate.isBefore(start)) return false;
        }
        if (endDate != null) {
          final end = DateTime(endDate.year, endDate.month, endDate.day);
          if (invoiceDate.isAfter(end)) return false;
        }
        return true;
      }).toList();
    }

    // Search filtering
    if (searchQuery != null && searchQuery.isNotEmpty) {
      final query = searchQuery.toLowerCase();
      filtered = filtered.where((invoice) {
        return invoice.invoiceNumber.toLowerCase().contains(query) ||
            (invoice.customerName?.toLowerCase().contains(query) ?? false) ||
            invoice.status.toLowerCase().contains(query);
      }).toList();
    }

    // Sort by date (newest first)
    filtered.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return filtered;
  }

  static SalesInvoice? getSalesInvoiceById(String id) {
    if (!_initialized) {
      initializeSync();
    }
    try {
      return _salesInvoices.firstWhere((i) => i.id == id);
    } catch (e) {
      return null;
    }
  }

  static Future<SalesInvoice> createSalesInvoice(SalesInvoice invoice,
      {String? userId}) async {
    await initialize();
    // Auto-generate invoice number if not provided
    final invoiceNumber = invoice.invoiceNumber.isEmpty
        ? _generateNextInvoiceNumber()
        : invoice.invoiceNumber;
    final newInvoice = invoice.copyWith(invoiceNumber: invoiceNumber);
    _salesInvoices.add(newInvoice);
    await _saveSalesInvoicesToFile();

    // Log activity
    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Sales & Billing',
        action: 'Created',
        entityType: 'Sales Invoice',
        entityId: newInvoice.id,
        entityName: newInvoice.invoiceNumber,
        details:
            'Created sales invoice: ${newInvoice.invoiceNumber} - Total: \$${newInvoice.totalAmount.toStringAsFixed(2)}',
      );
    }

    return newInvoice;
  }

  static Future<SalesInvoice> updateSalesInvoice(SalesInvoice invoice,
      {String? userId}) async {
    await initialize();
    final index = _salesInvoices.indexWhere((i) => i.id == invoice.id);
    if (index != -1) {
      _salesInvoices[index] = invoice.copyWith(updatedAt: DateTime.now());
      await _saveSalesInvoicesToFile();

      // Log activity
      if (userId != null) {
        final currentUser = UserManagementService.getUserById(userId);
        await ActivityLogService.log(
          userId: userId,
          userName: currentUser?.fullName ?? currentUser?.username,
          module: 'Sales & Billing',
          action: 'Updated',
          entityType: 'Sales Invoice',
          entityId: invoice.id,
          entityName: invoice.invoiceNumber,
          details: 'Updated sales invoice: ${invoice.invoiceNumber}',
        );
      }

      return _salesInvoices[index];
    }
    throw Exception('Sales Invoice not found');
  }

  static Future<void> deleteSalesInvoice(String id, {String? userId}) async {
    await initialize();
    final index = _salesInvoices.indexWhere((i) => i.id == id);
    if (index != -1) {
      final invoice = _salesInvoices[index];
      _salesInvoices.removeAt(index);
      await _saveSalesInvoicesToFile();

      // Log activity
      if (userId != null) {
        final currentUser = UserManagementService.getUserById(userId);
        await ActivityLogService.log(
          userId: userId,
          userName: currentUser?.fullName ?? currentUser?.username,
          module: 'Sales & Billing',
          action: 'Deleted',
          entityType: 'Sales Invoice',
          entityId: id,
          entityName: invoice.invoiceNumber,
          details: 'Deleted sales invoice: ${invoice.invoiceNumber}',
        );
      }
    }
  }

  // Sales Return CRUD
  static List<SalesReturn> getSalesReturns() {
    if (!_initialized) {
      initializeSync();
    }
    return List.unmodifiable(_salesReturns);
  }

  // Get Sales Returns with refresh (for screens that need latest data)
  static Future<List<SalesReturn>> getSalesReturnsRefreshed() async {
    await refreshFromFiles();
    return List.unmodifiable(_salesReturns);
  }

  // Load filtered Sales Returns from file (on-demand loading)
  static Future<List<SalesReturn>> loadSalesReturnsFiltered({
    String? searchQuery,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    // Refresh from server/files first to get latest data
    await refreshFromFiles();
    final allReturns = _salesReturns;

    var filtered = allReturns;

    // Date filtering
    if (startDate != null || endDate != null) {
      filtered = filtered.where((returnItem) {
        final returnDate = DateTime(returnItem.createdAt.year,
            returnItem.createdAt.month, returnItem.createdAt.day);
        if (startDate != null) {
          final start =
              DateTime(startDate.year, startDate.month, startDate.day);
          if (returnDate.isBefore(start)) return false;
        }
        if (endDate != null) {
          final end = DateTime(endDate.year, endDate.month, endDate.day);
          if (returnDate.isAfter(end)) return false;
        }
        return true;
      }).toList();
    }

    // Search filtering
    if (searchQuery != null && searchQuery.isNotEmpty) {
      final query = searchQuery.toLowerCase();
      filtered = filtered.where((returnItem) {
        return returnItem.returnNumber.toLowerCase().contains(query) ||
            (returnItem.customerName?.toLowerCase().contains(query) ?? false) ||
            returnItem.reason.toLowerCase().contains(query) ||
            returnItem.status.toLowerCase().contains(query);
      }).toList();
    }

    // Sort by date (newest first)
    filtered.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return filtered;
  }

  static SalesReturn? getSalesReturnById(String id) {
    if (!_initialized) {
      initializeSync();
    }
    try {
      return _salesReturns.firstWhere((r) => r.id == id);
    } catch (e) {
      return null;
    }
  }

  static Future<SalesReturn> createSalesReturn(SalesReturn salesReturn,
      {String? userId}) async {
    await initialize();
    // Auto-generate return number if not provided
    final returnNumber = salesReturn.returnNumber.isEmpty
        ? _generateNextReturnNumber()
        : salesReturn.returnNumber;
    final newReturn = salesReturn.copyWith(returnNumber: returnNumber);
    _salesReturns.add(newReturn);
    await _saveSalesReturnsToFile();

    // Log activity
    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Sales & Billing',
        action: 'Created',
        entityType: 'Sales Return',
        entityId: newReturn.id,
        entityName: newReturn.returnNumber,
        details:
            'Created sales return: ${newReturn.returnNumber} - Total: \$${newReturn.totalAmount.toStringAsFixed(2)}',
      );
    }

    return newReturn;
  }

  static Future<SalesReturn> updateSalesReturn(SalesReturn salesReturn,
      {String? userId}) async {
    await initialize();
    final index = _salesReturns.indexWhere((r) => r.id == salesReturn.id);
    if (index != -1) {
      _salesReturns[index] = salesReturn.copyWith(updatedAt: DateTime.now());
      await _saveSalesReturnsToFile();

      // Log activity
      if (userId != null) {
        final currentUser = UserManagementService.getUserById(userId);
        await ActivityLogService.log(
          userId: userId,
          userName: currentUser?.fullName ?? currentUser?.username,
          module: 'Sales & Billing',
          action: 'Updated',
          entityType: 'Sales Return',
          entityId: salesReturn.id,
          entityName: salesReturn.returnNumber,
          details: 'Updated sales return: ${salesReturn.returnNumber}',
        );
      }

      return _salesReturns[index];
    }
    throw Exception('Sales Return not found');
  }

  static Future<void> deleteSalesReturn(String id, {String? userId}) async {
    await initialize();
    final index = _salesReturns.indexWhere((r) => r.id == id);
    if (index != -1) {
      final salesReturn = _salesReturns[index];
      _salesReturns.removeAt(index);
      await _saveSalesReturnsToFile();

      // Log activity
      if (userId != null) {
        final currentUser = UserManagementService.getUserById(userId);
        await ActivityLogService.log(
          userId: userId,
          userName: currentUser?.fullName ?? currentUser?.username,
          module: 'Sales & Billing',
          action: 'Deleted',
          entityType: 'Sales Return',
          entityId: id,
          entityName: salesReturn.returnNumber,
          details: 'Deleted sales return: ${salesReturn.returnNumber}',
        );
      }
    }
  }

  // Receipt CRUD
  static List<Receipt> getReceipts() {
    if (!_initialized) {
      initializeSync();
    }
    return List.unmodifiable(_receipts);
  }

  static Receipt? getReceiptById(String id) {
    if (!_initialized) {
      initializeSync();
    }
    try {
      return _receipts.firstWhere((r) => r.id == id);
    } catch (e) {
      return null;
    }
  }

  static Future<Receipt> createReceipt(Receipt receipt,
      {String? userId}) async {
    await initialize();
    // Auto-generate receipt number if not provided
    final receiptNumber = receipt.receiptNumber.isEmpty
        ? _generateNextReceiptNumber()
        : receipt.receiptNumber;
    final newReceipt = receipt.copyWith(receiptNumber: receiptNumber);
    _receipts.add(newReceipt);
    await _saveReceiptsToFile();

    // Log activity
    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Sales & Billing',
        action: 'Created',
        entityType: 'Receipt',
        entityId: newReceipt.id,
        entityName: newReceipt.receiptNumber,
        details:
            'Created receipt: ${newReceipt.receiptNumber} - Amount: \$${newReceipt.amount.toStringAsFixed(2)}',
      );
    }

    return newReceipt;
  }

  static Future<Receipt> updateReceipt(Receipt receipt,
      {String? userId}) async {
    await initialize();
    final index = _receipts.indexWhere((r) => r.id == receipt.id);
    if (index != -1) {
      _receipts[index] = receipt.copyWith(updatedAt: DateTime.now());
      await _saveReceiptsToFile();

      // Log activity
      if (userId != null) {
        final currentUser = UserManagementService.getUserById(userId);
        await ActivityLogService.log(
          userId: userId,
          userName: currentUser?.fullName ?? currentUser?.username,
          module: 'Sales & Billing',
          action: 'Updated',
          entityType: 'Receipt',
          entityId: receipt.id,
          entityName: receipt.receiptNumber,
          details: 'Updated receipt: ${receipt.receiptNumber}',
        );
      }

      return _receipts[index];
    }
    throw Exception('Receipt not found');
  }

  static Future<void> deleteReceipt(String id, {String? userId}) async {
    await initialize();
    final index = _receipts.indexWhere((r) => r.id == id);
    if (index != -1) {
      final receipt = _receipts[index];
      _receipts.removeAt(index);
      await _saveReceiptsToFile();

      // Log activity
      if (userId != null) {
        final currentUser = UserManagementService.getUserById(userId);
        await ActivityLogService.log(
          userId: userId,
          userName: currentUser?.fullName ?? currentUser?.username,
          module: 'Sales & Billing',
          action: 'Deleted',
          entityType: 'Receipt',
          entityId: id,
          entityName: receipt.receiptNumber,
          details: 'Deleted receipt: ${receipt.receiptNumber}',
        );
      }
    }
  }
}
