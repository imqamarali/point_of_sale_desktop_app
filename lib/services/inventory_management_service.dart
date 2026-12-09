import '../models/product.dart';
import '../models/category.dart';
import '../models/warehouse.dart';
import '../models/stock_adjustment.dart';
import '../models/stock_transfer.dart';
import 'activity_log_service.dart';
import 'user_management_service.dart';
import '../server/database_file_service.dart';

class InventoryManagementService {
  // In-memory storage
  static List<Product> _products = [];
  static List<Category> _categories = [];
  static List<Warehouse> _warehouses = [];
  static List<StockAdjustment> _stockAdjustments = [];
  static List<StockTransfer> _stockTransfers = [];

  static bool _initialized = false;
  static const String _productsFileName = 'products.json';
  static const String _categoriesFileName = 'categories.json';
  static const String _warehousesFileName = 'warehouses.json';
  static const String _stockAdjustmentsFileName = 'stock_adjustments.json';
  static const String _stockTransfersFileName = 'stock_transfers.json';

  // Load from files using central DatabaseFileService
  static Future<List<Product>> _loadProductsFromFile() async {
    return DatabaseFileService.loadJsonArray<Product>(
      _productsFileName,
      (json) => Product.fromJson(json),
    );
  }

  static Future<List<Category>> _loadCategoriesFromFile() async {
    return DatabaseFileService.loadJsonArray<Category>(
      _categoriesFileName,
      (json) => Category.fromJson(json),
    );
  }

  static Future<List<Warehouse>> _loadWarehousesFromFile() async {
    return DatabaseFileService.loadJsonArray<Warehouse>(
      _warehousesFileName,
      (json) => Warehouse.fromJson(json),
    );
  }

  static Future<List<StockAdjustment>> _loadStockAdjustmentsFromFile() async {
    return DatabaseFileService.loadJsonArray<StockAdjustment>(
      _stockAdjustmentsFileName,
      (json) => StockAdjustment.fromJson(json),
    );
  }

  static Future<List<StockTransfer>> _loadStockTransfersFromFile() async {
    return DatabaseFileService.loadJsonArray<StockTransfer>(
      _stockTransfersFileName,
      (json) => StockTransfer.fromJson(json),
    );
  }

  // Save to files using central DatabaseFileService
  static Future<void> _saveProductsToFile() async {
    await DatabaseFileService.saveJsonArray<Product>(
      _productsFileName,
      _products,
      (product) => product.toJson(),
    );
  }

  static Future<void> _saveCategoriesToFile() async {
    await DatabaseFileService.saveJsonArray<Category>(
      _categoriesFileName,
      _categories,
      (category) => category.toJson(),
    );
  }

  static Future<void> _saveWarehousesToFile() async {
    await DatabaseFileService.saveJsonArray<Warehouse>(
      _warehousesFileName,
      _warehouses,
      (warehouse) => warehouse.toJson(),
    );
  }

  static Future<void> _saveStockAdjustmentsToFile() async {
    await DatabaseFileService.saveJsonArray<StockAdjustment>(
      _stockAdjustmentsFileName,
      _stockAdjustments,
      (adjustment) => adjustment.toJson(),
    );
  }

  static Future<void> _saveStockTransfersToFile() async {
    await DatabaseFileService.saveJsonArray<StockTransfer>(
      _stockTransfersFileName,
      _stockTransfers,
      (transfer) => transfer.toJson(),
    );
  }

  // Initialize
  static Future<void> initialize() async {
    if (_initialized) return;

    // Try to load from files first
    final loadedProducts = await _loadProductsFromFile();
    final loadedCategories = await _loadCategoriesFromFile();
    final loadedWarehouses = await _loadWarehousesFromFile();
    final loadedAdjustments = await _loadStockAdjustmentsFromFile();
    final loadedTransfers = await _loadStockTransfersFromFile();

    if (loadedProducts.isNotEmpty ||
        loadedCategories.isNotEmpty ||
        loadedWarehouses.isNotEmpty ||
        loadedAdjustments.isNotEmpty ||
        loadedTransfers.isNotEmpty) {
      // Use loaded data
      _products = loadedProducts;
      _categories = loadedCategories;
      _warehouses = loadedWarehouses;
      _stockAdjustments = loadedAdjustments;
      _stockTransfers = loadedTransfers;
    } else {
      // Initialize with default data
      final defaultCategory = Category(
        id: 'cat_default',
        name: 'General',
        description: 'Default category',
        createdAt: DateTime.now(),
      );

      final defaultWarehouse = Warehouse(
        id: 'wh_main',
        name: 'Main Warehouse',
        location: 'Head Office',
        createdAt: DateTime.now(),
      );

      _categories = [defaultCategory];
      _warehouses = [defaultWarehouse];
      _products = [];
      _stockAdjustments = [];
      _stockTransfers = [];

      // Save default data to files
      await _saveCategoriesToFile();
      await _saveWarehousesToFile();
      await _saveProductsToFile();
      await _saveStockAdjustmentsToFile();
      await _saveStockTransfersToFile();
    }

    _initialized = true;
  }

  static void initializeSync() {
    // This is a no-op if already initialized
  }

  // Refresh data from files (reloads from files even if already initialized)
  static Future<void> refreshFromFiles() async {
    final loadedProducts = await _loadProductsFromFile();
    final loadedCategories = await _loadCategoriesFromFile();
    final loadedWarehouses = await _loadWarehousesFromFile();
    final loadedAdjustments = await _loadStockAdjustmentsFromFile();
    final loadedTransfers = await _loadStockTransfersFromFile();

    _products = loadedProducts;
    _categories = loadedCategories;
    _warehouses = loadedWarehouses;
    _stockAdjustments = loadedAdjustments;
    _stockTransfers = loadedTransfers;

    // Ensure initialized flag is set
    if (!_initialized) {
      _initialized = true;
    }
  }

  static void clearData() {
    _products.clear();
    _categories.clear();
    _warehouses.clear();
    _stockAdjustments.clear();
    _stockTransfers.clear();
    _initialized = false;
  }

  // Product CRUD
  static List<Product> getProducts() {
    if (!_initialized) {
      initializeSync();
    }
    return List.unmodifiable(_products);
  }

  // Load filtered Products from file (on-demand loading)
  static Future<List<Product>> loadProductsFiltered({
    String? searchQuery,
    String? categoryId,
  }) async {
    final allProducts = await _loadProductsFromFile();

    var filtered = allProducts;

    // Category filtering
    if (categoryId != null && categoryId.isNotEmpty) {
      filtered = filtered
          .where((product) => product.categoryId == categoryId)
          .toList();
    }

    // Search filtering
    if (searchQuery != null && searchQuery.isNotEmpty) {
      final query = searchQuery.toLowerCase();
      filtered = filtered.where((product) {
        return product.name.toLowerCase().contains(query) ||
            product.sku.toLowerCase().contains(query) ||
            (product.barcode?.toLowerCase().contains(query) ?? false) ||
            (product.description?.toLowerCase().contains(query) ?? false);
      }).toList();
    }

    // Sort by name
    filtered.sort((a, b) => a.name.compareTo(b.name));

    return filtered;
  }

  static Product? getProductById(String id) {
    if (!_initialized) {
      initializeSync();
    }
    try {
      return _products.firstWhere((p) => p.id == id);
    } catch (e) {
      return null;
    }
  }

  static Product? getProductBySku(String sku) {
    if (!_initialized) {
      initializeSync();
    }
    try {
      return _products.firstWhere((p) => p.sku == sku);
    } catch (e) {
      return null;
    }
  }

  static Future<Product> createProduct(Product product,
      {String? userId}) async {
    await initialize();
    _products.add(product);
    await _saveProductsToFile();

    // Log activity
    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Inventory Management',
        action: 'Created',
        entityType: 'Product',
        entityId: product.id,
        entityName: product.name,
        details: 'Created product: ${product.name} (SKU: ${product.sku})',
      );
    }

    return product;
  }

  static Future<Product> updateProduct(Product product,
      {String? userId}) async {
    await initialize();
    final index = _products.indexWhere((p) => p.id == product.id);
    if (index != -1) {
      final oldProduct = _products[index];
      _products[index] = product.copyWith(updatedAt: DateTime.now());
      await _saveProductsToFile();

      // Log activity
      if (userId != null) {
        final currentUser = UserManagementService.getUserById(userId);
        final changes = <String, dynamic>{};
        if (oldProduct.name != product.name) {
          changes['name'] = '${oldProduct.name} → ${product.name}';
        }
        if (oldProduct.price != product.price) {
          changes['price'] = '\$${oldProduct.price} → \$${product.price}';
        }
        if (oldProduct.stock != product.stock) {
          changes['stock'] = '${oldProduct.stock} → ${product.stock}';
        }

        await ActivityLogService.log(
          userId: userId,
          userName: currentUser?.fullName ?? currentUser?.username,
          module: 'Inventory Management',
          action: 'Updated',
          entityType: 'Product',
          entityId: product.id,
          entityName: product.name,
          details: 'Updated product: ${product.name}',
          changes: changes.isNotEmpty ? changes : null,
        );
      }

      return _products[index];
    }
    throw Exception('Product not found');
  }

  static Future<void> deleteProduct(String id, {String? userId}) async {
    await initialize();
    final product = getProductById(id);
    _products.removeWhere((p) => p.id == id);
    await _saveProductsToFile();

    // Log activity
    if (userId != null && product != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Inventory Management',
        action: 'Deleted',
        entityType: 'Product',
        entityId: id,
        entityName: product.name,
        details: 'Deleted product: ${product.name}',
      );
    }
  }

  // Category CRUD
  static List<Category> getCategories() {
    if (!_initialized) {
      initializeSync();
    }
    return List.unmodifiable(_categories);
  }

  // Load filtered Categories from file (on-demand loading)
  static Future<List<Category>> loadCategoriesFiltered({
    String? searchQuery,
  }) async {
    final allCategories = await _loadCategoriesFromFile();

    var filtered = allCategories;

    // Search filtering
    if (searchQuery != null && searchQuery.isNotEmpty) {
      final query = searchQuery.toLowerCase();
      filtered = filtered.where((category) {
        return category.name.toLowerCase().contains(query) ||
            (category.description?.toLowerCase().contains(query) ?? false);
      }).toList();
    }

    // Sort by name
    filtered.sort((a, b) => a.name.compareTo(b.name));

    return filtered;
  }

  static Category? getCategoryById(String id) {
    if (!_initialized) {
      initializeSync();
    }
    try {
      return _categories.firstWhere((c) => c.id == id);
    } catch (e) {
      return null;
    }
  }

  static Future<Category> createCategory(Category category,
      {String? userId}) async {
    await initialize();
    _categories.add(category);
    await _saveCategoriesToFile();

    // Log activity
    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Inventory Management',
        action: 'Created',
        entityType: 'Category',
        entityId: category.id,
        entityName: category.name,
        details: 'Created category: ${category.name}',
      );
    }

    return category;
  }

  static Future<Category> updateCategory(Category category,
      {String? userId}) async {
    await initialize();
    final index = _categories.indexWhere((c) => c.id == category.id);
    if (index != -1) {
      final oldCategory = _categories[index];
      _categories[index] = category.copyWith(updatedAt: DateTime.now());
      await _saveCategoriesToFile();

      // Log activity
      if (userId != null) {
        final currentUser = UserManagementService.getUserById(userId);
        final changes = <String, dynamic>{};
        if (oldCategory.name != category.name) {
          changes['name'] = '${oldCategory.name} → ${category.name}';
        }

        await ActivityLogService.log(
          userId: userId,
          userName: currentUser?.fullName ?? currentUser?.username,
          module: 'Inventory Management',
          action: 'Updated',
          entityType: 'Category',
          entityId: category.id,
          entityName: category.name,
          details: 'Updated category: ${category.name}',
          changes: changes.isNotEmpty ? changes : null,
        );
      }

      return _categories[index];
    }
    throw Exception('Category not found');
  }

  static Future<void> deleteCategory(String id, {String? userId}) async {
    await initialize();
    final category = getCategoryById(id);
    _categories.removeWhere((c) => c.id == id);
    await _saveCategoriesToFile();

    // Log activity
    if (userId != null && category != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Inventory Management',
        action: 'Deleted',
        entityType: 'Category',
        entityId: id,
        entityName: category.name,
        details: 'Deleted category: ${category.name}',
      );
    }
  }

  // Warehouse CRUD
  static List<Warehouse> getWarehouses() {
    if (!_initialized) {
      initializeSync();
    }
    return List.unmodifiable(_warehouses);
  }

  // Load filtered Warehouses from file (on-demand loading)
  static Future<List<Warehouse>> loadWarehousesFiltered({
    String? searchQuery,
  }) async {
    final allWarehouses = await _loadWarehousesFromFile();

    var filtered = allWarehouses;

    // Search filtering
    if (searchQuery != null && searchQuery.isNotEmpty) {
      final query = searchQuery.toLowerCase();
      filtered = filtered.where((warehouse) {
        return warehouse.name.toLowerCase().contains(query) ||
            (warehouse.location?.toLowerCase().contains(query) ?? false);
      }).toList();
    }

    // Sort by name
    filtered.sort((a, b) => a.name.compareTo(b.name));

    return filtered;
  }

  static Warehouse? getWarehouseById(String id) {
    if (!_initialized) {
      initializeSync();
    }
    try {
      return _warehouses.firstWhere((w) => w.id == id);
    } catch (e) {
      return null;
    }
  }

  static Future<Warehouse> createWarehouse(Warehouse warehouse,
      {String? userId}) async {
    await initialize();
    _warehouses.add(warehouse);
    await _saveWarehousesToFile();

    // Log activity
    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Inventory Management',
        action: 'Created',
        entityType: 'Warehouse',
        entityId: warehouse.id,
        entityName: warehouse.name,
        details: 'Created warehouse: ${warehouse.name}',
      );
    }

    return warehouse;
  }

  static Future<Warehouse> updateWarehouse(Warehouse warehouse,
      {String? userId}) async {
    await initialize();
    final index = _warehouses.indexWhere((w) => w.id == warehouse.id);
    if (index != -1) {
      final oldWarehouse = _warehouses[index];
      _warehouses[index] = warehouse.copyWith(updatedAt: DateTime.now());
      await _saveWarehousesToFile();

      // Log activity
      if (userId != null) {
        final currentUser = UserManagementService.getUserById(userId);
        final changes = <String, dynamic>{};
        if (oldWarehouse.name != warehouse.name) {
          changes['name'] = '${oldWarehouse.name} → ${warehouse.name}';
        }
        if (oldWarehouse.location != warehouse.location) {
          changes['location'] =
              '${oldWarehouse.location} → ${warehouse.location}';
        }

        await ActivityLogService.log(
          userId: userId,
          userName: currentUser?.fullName ?? currentUser?.username,
          module: 'Inventory Management',
          action: 'Updated',
          entityType: 'Warehouse',
          entityId: warehouse.id,
          entityName: warehouse.name,
          details: 'Updated warehouse: ${warehouse.name}',
          changes: changes.isNotEmpty ? changes : null,
        );
      }

      return _warehouses[index];
    }
    throw Exception('Warehouse not found');
  }

  static Future<void> deleteWarehouse(String id, {String? userId}) async {
    await initialize();
    final warehouse = getWarehouseById(id);
    _warehouses.removeWhere((w) => w.id == id);
    await _saveWarehousesToFile();

    // Log activity
    if (userId != null && warehouse != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Inventory Management',
        action: 'Deleted',
        entityType: 'Warehouse',
        entityId: id,
        entityName: warehouse.name,
        details: 'Deleted warehouse: ${warehouse.name}',
      );
    }
  }

  // Stock Adjustment CRUD
  static List<StockAdjustment> getStockAdjustments() {
    if (!_initialized) {
      initializeSync();
    }
    return List.unmodifiable(_stockAdjustments);
  }

  // Load filtered Stock Adjustments from file (on-demand loading)
  static Future<List<StockAdjustment>> loadStockAdjustmentsFiltered({
    String? searchQuery,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final allAdjustments = await _loadStockAdjustmentsFromFile();

    var filtered = allAdjustments;

    // Date filtering
    if (startDate != null || endDate != null) {
      filtered = filtered.where((adjustment) {
        final adjustmentDate = DateTime(adjustment.createdAt.year,
            adjustment.createdAt.month, adjustment.createdAt.day);
        if (startDate != null) {
          final start =
              DateTime(startDate.year, startDate.month, startDate.day);
          if (adjustmentDate.isBefore(start)) return false;
        }
        if (endDate != null) {
          final end = DateTime(endDate.year, endDate.month, endDate.day);
          if (adjustmentDate.isAfter(end)) return false;
        }
        return true;
      }).toList();
    }

    // Search filtering
    if (searchQuery != null && searchQuery.isNotEmpty) {
      final query = searchQuery.toLowerCase();
      filtered = filtered.where((adjustment) {
        return adjustment.reference.toLowerCase().contains(query) ||
            (adjustment.notes?.toLowerCase().contains(query) ?? false);
      }).toList();
    }

    // Sort by date (newest first)
    filtered.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return filtered;
  }

  static StockAdjustment? getStockAdjustmentById(String id) {
    if (!_initialized) {
      initializeSync();
    }
    try {
      return _stockAdjustments.firstWhere((a) => a.id == id);
    } catch (e) {
      return null;
    }
  }

  static Future<StockAdjustment> createStockAdjustment(
      StockAdjustment adjustment,
      {String? userId}) async {
    await initialize();

    // Update product stock based on adjustment
    final product = getProductById(adjustment.productId);
    if (product != null) {
      final newStock = adjustment.type == AdjustmentType.increase
          ? product.stock + adjustment.quantity
          : product.stock - adjustment.quantity;
      await updateProduct(product.copyWith(stock: newStock < 0 ? 0 : newStock),
          userId: userId);
    }

    _stockAdjustments.add(adjustment);
    await _saveStockAdjustmentsToFile();

    // Log activity
    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Inventory Management',
        action: 'Created',
        entityType: 'Stock Adjustment',
        entityId: adjustment.id,
        entityName: adjustment.reference,
        details:
            'Created stock adjustment: ${adjustment.reference} (${adjustment.type == AdjustmentType.increase ? 'Increase' : 'Decrease'} ${adjustment.quantity} units)',
      );
    }

    return adjustment;
  }

  static Future<StockAdjustment> updateStockAdjustment(
      StockAdjustment adjustment,
      {String? userId}) async {
    await initialize();
    final index = _stockAdjustments.indexWhere((a) => a.id == adjustment.id);
    if (index != -1) {
      _stockAdjustments[index] = adjustment.copyWith(updatedAt: DateTime.now());
      await _saveStockAdjustmentsToFile();

      // Log activity
      if (userId != null) {
        final currentUser = UserManagementService.getUserById(userId);
        await ActivityLogService.log(
          userId: userId,
          userName: currentUser?.fullName ?? currentUser?.username,
          module: 'Inventory Management',
          action: 'Updated',
          entityType: 'Stock Adjustment',
          entityId: adjustment.id,
          entityName: adjustment.reference,
          details: 'Updated stock adjustment: ${adjustment.reference}',
        );
      }

      return _stockAdjustments[index];
    }
    throw Exception('Stock adjustment not found');
  }

  static Future<void> deleteStockAdjustment(String id, {String? userId}) async {
    await initialize();
    final adjustment = getStockAdjustmentById(id);
    _stockAdjustments.removeWhere((a) => a.id == id);
    await _saveStockAdjustmentsToFile();

    // Log activity
    if (userId != null && adjustment != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Inventory Management',
        action: 'Deleted',
        entityType: 'Stock Adjustment',
        entityId: id,
        entityName: adjustment.reference,
        details: 'Deleted stock adjustment: ${adjustment.reference}',
      );
    }
  }

  // Stock Transfer CRUD
  static List<StockTransfer> getStockTransfers() {
    if (!_initialized) {
      initializeSync();
    }
    return List.unmodifiable(_stockTransfers);
  }

  // Load filtered Stock Transfers from file (on-demand loading)
  static Future<List<StockTransfer>> loadStockTransfersFiltered({
    String? searchQuery,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final allTransfers = await _loadStockTransfersFromFile();

    var filtered = allTransfers;

    // Date filtering
    if (startDate != null || endDate != null) {
      filtered = filtered.where((transfer) {
        final transferDate = DateTime(transfer.createdAt.year,
            transfer.createdAt.month, transfer.createdAt.day);
        if (startDate != null) {
          final start =
              DateTime(startDate.year, startDate.month, startDate.day);
          if (transferDate.isBefore(start)) return false;
        }
        if (endDate != null) {
          final end = DateTime(endDate.year, endDate.month, endDate.day);
          if (transferDate.isAfter(end)) return false;
        }
        return true;
      }).toList();
    }

    // Search filtering
    if (searchQuery != null && searchQuery.isNotEmpty) {
      final query = searchQuery.toLowerCase();
      filtered = filtered.where((transfer) {
        return transfer.reference.toLowerCase().contains(query) ||
            (transfer.notes?.toLowerCase().contains(query) ?? false);
      }).toList();
    }

    // Sort by date (newest first)
    filtered.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return filtered;
  }

  static StockTransfer? getStockTransferById(String id) {
    if (!_initialized) {
      initializeSync();
    }
    try {
      return _stockTransfers.firstWhere((t) => t.id == id);
    } catch (e) {
      return null;
    }
  }

  static Future<StockTransfer> createStockTransfer(StockTransfer transfer,
      {String? userId}) async {
    await initialize();

    // Update stock when transfer is completed
    if (transfer.status == TransferStatus.completed) {
      final product = getProductById(transfer.productId);
      if (product != null) {
        // Reduce from source warehouse, increase in destination warehouse
        // For simplicity, we'll just update the product stock
        // In a real system, you'd track stock per warehouse
        final newStock = product.stock;
        await updateProduct(product.copyWith(stock: newStock), userId: userId);
      }
    }

    _stockTransfers.add(transfer);
    await _saveStockTransfersToFile();

    // Log activity
    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      final fromWarehouse = getWarehouseById(transfer.fromWarehouseId);
      final toWarehouse = getWarehouseById(transfer.toWarehouseId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Inventory Management',
        action: 'Created',
        entityType: 'Stock Transfer',
        entityId: transfer.id,
        entityName: transfer.reference,
        details:
            'Created stock transfer: ${transfer.reference} (${transfer.quantity} units from ${fromWarehouse?.name ?? transfer.fromWarehouseId} to ${toWarehouse?.name ?? transfer.toWarehouseId})',
      );
    }

    return transfer;
  }

  static Future<StockTransfer> updateStockTransfer(StockTransfer transfer,
      {String? userId}) async {
    await initialize();
    final index = _stockTransfers.indexWhere((t) => t.id == transfer.id);
    if (index != -1) {
      final oldTransfer = _stockTransfers[index];

      // If status changed to completed, update stock
      if (oldTransfer.status != TransferStatus.completed &&
          transfer.status == TransferStatus.completed) {
        final product = getProductById(transfer.productId);
        if (product != null) {
          final newStock = product.stock;
          await updateProduct(product.copyWith(stock: newStock),
              userId: userId);
        }
      }

      _stockTransfers[index] = transfer.copyWith(updatedAt: DateTime.now());
      await _saveStockTransfersToFile();

      // Log activity
      if (userId != null) {
        final currentUser = UserManagementService.getUserById(userId);
        await ActivityLogService.log(
          userId: userId,
          userName: currentUser?.fullName ?? currentUser?.username,
          module: 'Inventory Management',
          action: 'Updated',
          entityType: 'Stock Transfer',
          entityId: transfer.id,
          entityName: transfer.reference,
          details: 'Updated stock transfer: ${transfer.reference}',
        );
      }

      return _stockTransfers[index];
    }
    throw Exception('Stock transfer not found');
  }

  static Future<void> deleteStockTransfer(String id, {String? userId}) async {
    await initialize();
    final transfer = getStockTransferById(id);
    _stockTransfers.removeWhere((t) => t.id == id);
    await _saveStockTransfersToFile();

    // Log activity
    if (userId != null && transfer != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Inventory Management',
        action: 'Deleted',
        entityType: 'Stock Transfer',
        entityId: id,
        entityName: transfer.reference,
        details: 'Deleted stock transfer: ${transfer.reference}',
      );
    }
  }

  // Helper methods
  static String generateReference(String prefix) {
    final now = DateTime.now();
    final timestamp = now.millisecondsSinceEpoch.toString().substring(8);
    return '$prefix-$timestamp';
  }

  static int getProductCountByCategory(String categoryId) {
    return _products.where((p) => p.categoryId == categoryId).length;
  }

  static int getProductCountByWarehouse(String warehouseId) {
    return _products.where((p) => p.warehouseId == warehouseId).length;
  }
}
