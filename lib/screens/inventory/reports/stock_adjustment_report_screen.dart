import 'dart:async';
import 'package:flutter/material.dart';
import '../../../services/inventory_management_service.dart';
import '../../../services/settings_service.dart';
import '../../../models/stock_adjustment.dart';
import '../../../models/product.dart';
import 'package:point_of_sale/theme/ace.dart';

class StockAdjustmentReportScreen extends StatefulWidget {
  const StockAdjustmentReportScreen({super.key});

  @override
  State<StockAdjustmentReportScreen> createState() =>
      _StockAdjustmentReportScreenState();
}

class _StockAdjustmentReportScreenState
    extends State<StockAdjustmentReportScreen> {
  List<StockAdjustment> _adjustments = [];
  List<Product> _products = [];
  String _currencySymbol = '\$';
  bool _isLoading = true;
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  DateTime _startDate = DateTime.now().subtract(const Duration(days: 30));
  DateTime _endDate = DateTime.now();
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
        _adjustments = InventoryManagementService.getStockAdjustments();
        _products = InventoryManagementService.getProducts();
        _currencySymbol = SettingsService.getCurrencySymbol();
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2000),
      lastDate: _endDate,
    );
    if (picked != null && picked != _startDate) {
      setState(() => _startDate = picked);
    }
  }

  Future<void> _pickEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate,
      firstDate: _startDate,
      lastDate: DateTime(2100),
    );
    if (picked != null && picked != _endDate) {
      setState(() => _endDate = picked);
    }
  }

  List<StockAdjustment> get _filteredAdjustments {
    var filtered = _adjustments.where((adj) {
      final adjDate = DateTime(adj.date.year, adj.date.month, adj.date.day);
      final start = DateTime(_startDate.year, _startDate.month, _startDate.day);
      final end = DateTime(_endDate.year, _endDate.month, _endDate.day);
      return (adjDate.isAfter(start) || adjDate.isAtSameMomentAs(start)) &&
          (adjDate.isBefore(end) || adjDate.isAtSameMomentAs(end));
    }).toList();

    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      filtered = filtered.where((adj) {
        return adj.reference.toLowerCase().contains(query) ||
            _getProductName(adj.productId).toLowerCase().contains(query) ||
            adj.reason.toLowerCase().contains(query);
      }).toList();
    }

    filtered.sort((a, b) => b.date.compareTo(a.date));
    return filtered;
  }

  String _getProductName(String productId) {
    try {
      final product = _products.firstWhere((p) => p.id == productId);
      return product.name;
    } catch (e) {
      return 'Unknown';
    }
  }

  Product? _getProduct(String productId) {
    try {
      return _products.firstWhere((p) => p.id == productId);
    } catch (e) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filteredAdjustments = _filteredAdjustments;

    // Calculate totals
    int totalIncrease = 0;
    int totalDecrease = 0;
    double totalValue = 0.0;

    for (var adj in filteredAdjustments) {
      final product = _getProduct(adj.productId);
      if (product != null) {
        final adjValue = product.costPrice * adj.quantity;
        if (adj.type == AdjustmentType.increase) {
          totalIncrease += adj.quantity;
        } else {
          totalDecrease += adj.quantity;
        }
        totalValue += adjValue;
      }
    }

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
                    Icon(Icons.swap_vert, color: Colors.blue, size: 28),
                    SizedBox(width: 12),
                    Text(
                      'Stock Adjustment Report',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w400,
                        color: Ace.title,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Search and Date Filters Row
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
                            hintText:
                                'Search by reference, product, or reason...',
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
                    // Date From
                    SizedBox(
                      height: 40,
                      width: 140,
                      child: OutlinedButton(
                        onPressed: () async {
                          await _pickStartDate();
                          _performSearch();
                        },
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          side: BorderSide(color: theme.dividerColor),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.calendar_today, size: 14),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                _startDate.toString().split(' ')[0],
                                style: const TextStyle(fontSize: 11),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Date To
                    SizedBox(
                      height: 40,
                      width: 140,
                      child: OutlinedButton(
                        onPressed: () async {
                          await _pickEndDate();
                          _performSearch();
                        },
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          side: BorderSide(color: theme.dividerColor),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.calendar_today, size: 14),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                _endDate.toString().split(' ')[0],
                                style: const TextStyle(fontSize: 11),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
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

          // Summary
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.cardColor,
              border: Border(
                bottom: BorderSide(color: theme.dividerColor, width: 1),
              ),
            ),
            child: Row(
              children: [
                _buildSummaryCard(theme, 'Total Adjustments',
                    filteredAdjustments.length.toString(), Colors.blue),
                const SizedBox(width: 16),
                _buildSummaryCard(
                    theme, 'Increases', totalIncrease.toString(), Colors.green),
                const SizedBox(width: 16),
                _buildSummaryCard(
                    theme, 'Decreases', totalDecrease.toString(), Colors.red),
                const SizedBox(width: 16),
                _buildSummaryCard(
                    theme,
                    'Total Value',
                    '$_currencySymbol${totalValue.toStringAsFixed(2)}',
                    Colors.purple),
              ],
            ),
          ),

          // Content
          Expanded(
            child: _isLoading || _isSearching
                ? const Center(child: CircularProgressIndicator())
                : filteredAdjustments.isEmpty
                    ? const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.inventory_2_outlined,
                                size: 64, color: Colors.grey),
                            SizedBox(height: 10),
                            Text(
                              'No adjustments found',
                              style:
                                  TextStyle(fontSize: 16, color: Colors.grey),
                            ),
                          ],
                        ),
                      )
                    : Scrollbar(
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
                                        'Date',
                                        style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                    DataColumn(
                                      label: Text(
                                        'Reference',
                                        style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                    DataColumn(
                                      label: Text(
                                        'Product',
                                        style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                    DataColumn(
                                      label: Text(
                                        'Type',
                                        style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                    DataColumn(
                                      label: Text(
                                        'Quantity',
                                        style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600),
                                      ),
                                      numeric: true,
                                    ),
                                    DataColumn(
                                      label: Text(
                                        'Reason',
                                        style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                    DataColumn(
                                      label: Text(
                                        'Value',
                                        style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600),
                                      ),
                                      numeric: true,
                                    ),
                                  ],
                                  rows: filteredAdjustments.map((adj) {
                                    final product = _getProduct(adj.productId);
                                    final value = product != null
                                        ? product.costPrice * adj.quantity
                                        : 0.0;
                                    return DataRow(
                                      cells: [
                                        DataCell(
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 4, vertical: 2),
                                            child: Text(
                                              adj.date.toString().split(' ')[0],
                                              style:
                                                  const TextStyle(fontSize: 11),
                                            ),
                                          ),
                                        ),
                                        DataCell(
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 4, vertical: 2),
                                            child: Text(
                                              adj.reference,
                                              style:
                                                  const TextStyle(fontSize: 11),
                                            ),
                                          ),
                                        ),
                                        DataCell(
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 4, vertical: 2),
                                            child: Text(
                                              _getProductName(adj.productId),
                                              style:
                                                  const TextStyle(fontSize: 11),
                                            ),
                                          ),
                                        ),
                                        DataCell(
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 4, vertical: 2),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2),
                                              decoration: BoxDecoration(
                                                color: adj.type ==
                                                        AdjustmentType.increase
                                                    ? Colors.green
                                                        .withValues(alpha: 0.1)
                                                    : Colors.red
                                                        .withValues(alpha: 0.1),
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                adj.type ==
                                                        AdjustmentType.increase
                                                    ? 'Increase'
                                                    : 'Decrease',
                                                style: TextStyle(
                                                  color: adj.type ==
                                                          AdjustmentType
                                                              .increase
                                                      ? Colors.green
                                                      : Colors.red,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        DataCell(
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 4, vertical: 2),
                                            child: Text(
                                              adj.quantity.toString(),
                                              style:
                                                  const TextStyle(fontSize: 11),
                                            ),
                                          ),
                                        ),
                                        DataCell(
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 4, vertical: 2),
                                            child: Text(
                                              adj.reason,
                                              style:
                                                  const TextStyle(fontSize: 11),
                                            ),
                                          ),
                                        ),
                                        DataCell(
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 4, vertical: 2),
                                            child: Text(
                                              '$_currencySymbol${value.toStringAsFixed(2)}',
                                              style:
                                                  const TextStyle(fontSize: 11),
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
    );
  }

  Widget _buildSummaryCard(
      ThemeData theme, String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(2),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: theme.textTheme.bodyMedium?.color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
