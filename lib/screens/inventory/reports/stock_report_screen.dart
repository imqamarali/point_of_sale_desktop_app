import 'dart:async';
import 'package:flutter/material.dart';
import '../../../services/inventory_management_service.dart';
import '../../../services/settings_service.dart';
import '../../../models/product.dart';
import '../../../models/category.dart';
import 'package:point_of_sale/theme/ace.dart';

class StockReportScreen extends StatefulWidget {
  const StockReportScreen({super.key});

  @override
  State<StockReportScreen> createState() => _StockReportScreenState();
}

class _StockReportScreenState extends State<StockReportScreen> {
  List<Product> _products = [];
  List<Category> _categories = [];
  String _currencySymbol = '\$';
  bool _isLoading = true;
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _selectedCategoryId;
  final ScrollController _tableVerticalController = ScrollController();

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      _searchQuery = _searchController.text;
    });
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _tableVerticalController.dispose();
    super.dispose();
  }

  Future<void> _performSearch() async {
    setState(() {
      _isSearching = true;
    });
    // Simulate search delay for UI feedback
    await Future.delayed(const Duration(milliseconds: 300));
    if (mounted) {
      setState(() {
        _isSearching = false;
      });
    }
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      await InventoryManagementService.initialize();
      await SettingsService.initializeSystemConfiguration();
      if (!mounted) return;
      setState(() {
        _products = InventoryManagementService.getProducts();
        _categories = InventoryManagementService.getCategories();
        _currencySymbol = SettingsService.getCurrencySymbol();
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  List<Product> get _filteredProducts {
    var filtered = _products.where((p) => p.isActive).toList();

    if (_selectedCategoryId != null) {
      filtered =
          filtered.where((p) => p.categoryId == _selectedCategoryId).toList();
    }

    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      filtered = filtered.where((p) {
        return p.name.toLowerCase().contains(query) ||
            p.sku.toLowerCase().contains(query);
      }).toList();
    }

    return filtered;
  }

  Category? _getCategory(String? categoryId) {
    if (categoryId == null) return null;
    try {
      return _categories.firstWhere((c) => c.id == categoryId);
    } catch (e) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filteredProducts = _filteredProducts;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Column(
        children: [
          // Header with Search and Filters
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: theme.cardColor,
              border: Border(
                bottom: BorderSide(color: theme.dividerColor, width: 1),
              ),
            ),
            child: Column(
              children: [
                // Title Row
                const Row(
                  children: [
                    Icon(Icons.inventory_2, color: Colors.blue, size: 28),
                    SizedBox(width: 12),
                    Text(
                      'Stock Report',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w400,
                        color: Ace.title,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Search and Category Filter Row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Search Field
                    Expanded(
                      child: SizedBox(
                        height: 40,
                        child: TextField(
                          controller: _searchController,
                          textAlignVertical: TextAlignVertical.center,
                          decoration: InputDecoration(
                            hintText: 'Search by name or SKU...',
                            hintStyle: TextStyle(
                              fontSize: 11,
                              color: theme.textTheme.bodyMedium?.color
                                  ?.withValues(alpha: 0.6),
                            ),
                            prefixIcon: Icon(
                              Icons.search,
                              size: 16,
                              color: theme.textTheme.bodyMedium?.color
                                  ?.withValues(alpha: 0.6),
                            ),
                            prefixIconConstraints: const BoxConstraints(
                              minWidth: 36,
                              minHeight: 36,
                            ),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(2),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(2),
                              borderSide: BorderSide(color: theme.dividerColor),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(2),
                              borderSide: BorderSide(
                                  color: theme.primaryColor, width: 1.2),
                            ),
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.0,
                            color: theme.textTheme.bodyMedium?.color,
                          ),
                          onChanged: (v) => _searchQuery = v,
                          onSubmitted: (_) => _performSearch(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Category Filter
                    SizedBox(
                      height: 40,
                      width: 200,
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedCategoryId,
                        decoration: InputDecoration(
                          hintText: 'All Categories',
                          hintStyle: TextStyle(
                              fontSize: 11,
                              color: theme.textTheme.bodyMedium?.color
                                  ?.withValues(alpha: 0.6)),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(2),
                            borderSide: BorderSide(color: theme.dividerColor),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(2),
                            borderSide: BorderSide(color: theme.dividerColor),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(2),
                            borderSide: BorderSide(
                                color: theme.primaryColor, width: 1.2),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                          isDense: true,
                        ),
                        style: TextStyle(
                            fontSize: 12,
                            color: theme.textTheme.bodyMedium?.color),
                        items: [
                          const DropdownMenuItem<String>(
                            value: null,
                            child: Text('All Categories',
                                style: TextStyle(fontSize: 12)),
                          ),
                          ..._categories
                              .map((category) => DropdownMenuItem<String>(
                                    value: category.id,
                                    child: Text(category.name,
                                        style: const TextStyle(fontSize: 12)),
                                  )),
                        ],
                        onChanged: (value) {
                          setState(() {
                            _selectedCategoryId = value;
                          });
                          _performSearch();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Search/Refresh Button
                    SizedBox(
                      height: 40,
                      width: 40,
                      child: IconButton(
                        onPressed: () {
                          _performSearch();
                          _loadData();
                        },
                        icon: _isSearching
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                      theme.primaryColor),
                                ),
                              )
                            : const Icon(Icons.search, size: 18),
                        style: IconButton.styleFrom(
                          padding: EdgeInsets.zero,
                          backgroundColor:
                              theme.primaryColor.withValues(alpha: 0.1),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Content
          Expanded(
            child: _isLoading || _isSearching
                ? const Center(child: CircularProgressIndicator())
                : filteredProducts.isEmpty
                    ? const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.inventory_2_outlined,
                                size: 64, color: Colors.grey),
                            SizedBox(height: 10),
                            Text(
                              'No products found',
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      )
                    : Column(
                        children: [
                          // Summary
                          Container(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Text(
                                  'Total Products: ${filteredProducts.length}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: theme.textTheme.bodyLarge?.color,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  'Total Value: $_currencySymbol${_getTotalValue(filteredProducts).toStringAsFixed(2)}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: theme.textTheme.bodyLarge?.color,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Table
                          Expanded(
                            child: Scrollbar(
                              controller: _tableVerticalController,
                              child: SingleChildScrollView(
                                controller: _tableVerticalController,
                                child: LayoutBuilder(
                                  builder: (context, constraints) {
                                    return Container(
                                      width: constraints.maxWidth,
                                      padding: const EdgeInsets.all(10),
                                      child: DataTable(
                                        border: Ace.tableBorder(context),
                                        columnSpacing: 8,
                                        headingRowHeight: 36,
                                        dataRowMinHeight: 32,
                                        dataRowMaxHeight: 40,
                                        horizontalMargin: 0,
                                        columns: const [
                                          DataColumn(
                                            label: Text(
                                              'SKU',
                                              style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600),
                                            ),
                                          ),
                                          DataColumn(
                                            label: Text(
                                              'Product Name',
                                              style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600),
                                            ),
                                          ),
                                          DataColumn(
                                            label: Text(
                                              'Category',
                                              style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600),
                                            ),
                                          ),
                                          DataColumn(
                                            label: Text(
                                              'Stock Qty',
                                              style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600),
                                            ),
                                            numeric: true,
                                          ),
                                          DataColumn(
                                            label: Text(
                                              'Min Stock',
                                              style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600),
                                            ),
                                            numeric: true,
                                          ),
                                          DataColumn(
                                            label: Text(
                                              'Unit Price',
                                              style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600),
                                            ),
                                            numeric: true,
                                          ),
                                          DataColumn(
                                            label: Text(
                                              'Stock Value',
                                              style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600),
                                            ),
                                            numeric: true,
                                          ),
                                          DataColumn(
                                            label: Text(
                                              'Status',
                                              style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600),
                                            ),
                                          ),
                                        ],
                                        rows: filteredProducts.map((product) {
                                          final category =
                                              _getCategory(product.categoryId);
                                          final stockValue =
                                              product.price * product.stock;
                                          final isLowStock =
                                              product.stock <= product.minStock;
                                          return DataRow(
                                            cells: [
                                              DataCell(
                                                Padding(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 4,
                                                      vertical: 2),
                                                  child: Text(
                                                    product.sku,
                                                    style: const TextStyle(
                                                        fontSize: 11),
                                                  ),
                                                ),
                                              ),
                                              DataCell(
                                                Padding(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 4,
                                                      vertical: 2),
                                                  child: Text(
                                                    product.name,
                                                    style: const TextStyle(
                                                        fontSize: 11),
                                                  ),
                                                ),
                                              ),
                                              DataCell(
                                                Padding(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 4,
                                                      vertical: 2),
                                                  child: Text(
                                                    category?.name ?? 'N/A',
                                                    style: const TextStyle(
                                                        fontSize: 11),
                                                  ),
                                                ),
                                              ),
                                              DataCell(
                                                Padding(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 4,
                                                      vertical: 2),
                                                  child: Text(
                                                    product.stock
                                                        .toStringAsFixed(2),
                                                    style: const TextStyle(
                                                        fontSize: 11),
                                                  ),
                                                ),
                                              ),
                                              DataCell(
                                                Padding(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 4,
                                                      vertical: 2),
                                                  child: Text(
                                                    product.minStock
                                                        .toStringAsFixed(2),
                                                    style: const TextStyle(
                                                        fontSize: 11),
                                                  ),
                                                ),
                                              ),
                                              DataCell(
                                                Padding(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 4,
                                                      vertical: 2),
                                                  child: Text(
                                                    '$_currencySymbol${product.price.toStringAsFixed(2)}',
                                                    style: const TextStyle(
                                                        fontSize: 11),
                                                  ),
                                                ),
                                              ),
                                              DataCell(
                                                Padding(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 4,
                                                      vertical: 2),
                                                  child: Text(
                                                    '$_currencySymbol${stockValue.toStringAsFixed(2)}',
                                                    style: const TextStyle(
                                                        fontSize: 11),
                                                  ),
                                                ),
                                              ),
                                              DataCell(
                                                Padding(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 4,
                                                      vertical: 2),
                                                  child: Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 6,
                                                        vertical: 2),
                                                    decoration: BoxDecoration(
                                                      color: isLowStock
                                                          ? Colors.red
                                                              .withValues(
                                                                  alpha: 0.1)
                                                          : Colors.green
                                                              .withValues(
                                                                  alpha: 0.1),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              4),
                                                    ),
                                                    child: Text(
                                                      isLowStock
                                                          ? 'Low Stock'
                                                          : 'In Stock',
                                                      style: TextStyle(
                                                        color: isLowStock
                                                            ? Colors.red
                                                            : Colors.green,
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.w500,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          );
                                        }).toList(),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  double _getTotalValue(List<Product> products) {
    return products.fold(
        0.0, (sum, product) => sum + (product.price * product.stock));
  }
}
