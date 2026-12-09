import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/inventory_management_service.dart';
import '../../services/settings_service.dart';
import '../../services/sales_management_service.dart';
import '../../models/product.dart';
import '../../models/category.dart';

class PosEcommerceDashboardScreen extends StatefulWidget {
  const PosEcommerceDashboardScreen({super.key});

  @override
  State<PosEcommerceDashboardScreen> createState() =>
      _PosEcommerceDashboardScreenState();
}

class _PosEcommerceDashboardScreenState
    extends State<PosEcommerceDashboardScreen> {
  List<Product> _products = [];
  List<Category> _categories = [];
  String _searchQuery = '';
  String? _selectedCategoryId;
  String _currencySymbol = '\$';
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _loadData();
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text;
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      await SettingsService.initializeSystemConfiguration();
      await InventoryManagementService.initialize();
      await InventoryManagementService.refreshFromFiles();

      final currencySym = SettingsService.getCurrencySymbol();
      final products = await InventoryManagementService.loadProductsFiltered(
        searchQuery: _searchQuery.isEmpty ? null : _searchQuery,
        categoryId: _selectedCategoryId,
      );
      final categories = InventoryManagementService.getCategories();

      if (mounted) {
        setState(() {
          _products = products.where((p) => p.isActive).toList();
          _categories = categories;
          _currencySymbol = currencySym;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading products: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? Colors.grey[900] : Colors.grey[100],
      body: Column(
        children: [
          // Header with search and filters
          _buildHeader(theme, isDark),
          // Products grid
          Expanded(
            child: _isLoading
                ? _buildLoadingState()
                : _products.isEmpty
                    ? _buildEmptyState(theme)
                    : _buildProductsGrid(theme, isDark),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(ThemeData theme, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? Colors.grey[850] : Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Title
          Row(
            children: [
              Icon(
                Icons.restaurant_menu,
                color: theme.colorScheme.primary,
                size: 28,
              ),
              const SizedBox(width: 12),
              Text(
                'POS Dashboard',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
              const Spacer(),
              // Category filter
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey[800] : Colors.grey[200],
                  borderRadius: BorderRadius.circular(2),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedCategoryId,
                    hint: Text(
                      'All Categories',
                      style: TextStyle(
                        color: isDark ? Colors.grey[400] : Colors.grey[700],
                      ),
                    ),
                    items: [
                      const DropdownMenuItem<String>(
                        value: null,
                        child: Text('All Categories'),
                      ),
                      ..._categories.map((category) {
                        return DropdownMenuItem<String>(
                          value: category.id,
                          child: Text(category.name),
                        );
                      }),
                    ],
                    onChanged: (value) {
                      setState(() {
                        _selectedCategoryId = value;
                      });
                      _loadData();
                    },
                    icon: Icon(
                      Icons.arrow_drop_down,
                      color: isDark ? Colors.grey[400] : Colors.grey[700],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Search bar
          TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Search products...',
              prefixIcon: Icon(
                Icons.search,
                color: isDark ? Colors.grey[400] : Colors.grey[600],
              ),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: Icon(
                        Icons.clear,
                        color: isDark ? Colors.grey[400] : Colors.grey[600],
                      ),
                      onPressed: () {
                        _searchController.clear();
                        _loadData();
                      },
                    )
                  : null,
              filled: true,
              fillColor: isDark ? Colors.grey[800] : Colors.grey[200],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(2),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
            onSubmitted: (_) => _loadData(),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 10),
          Text('Loading products...'),
        ],
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.inventory_2_outlined,
            size: 80,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 10),
          Text(
            'No products found',
            style: theme.textTheme.titleLarge?.copyWith(
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Try adjusting your search or filters',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: Colors.grey[500],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductsGrid(ThemeData theme, bool isDark) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Calculate responsive columns
        int crossAxisCount;
        double childAspectRatio;
        double spacing = 12;
        double runSpacing = 12;

        // Smaller grid items - more columns, tighter spacing
        if (constraints.maxWidth > 1600) {
          crossAxisCount = 8;
          childAspectRatio = 0.65;
        } else if (constraints.maxWidth > 1400) {
          crossAxisCount = 7;
          childAspectRatio = 0.65;
        } else if (constraints.maxWidth > 1200) {
          crossAxisCount = 6;
          childAspectRatio = 0.65;
        } else if (constraints.maxWidth > 1000) {
          crossAxisCount = 5;
          childAspectRatio = 0.65;
        } else if (constraints.maxWidth > 800) {
          crossAxisCount = 4;
          childAspectRatio = 0.65;
        } else if (constraints.maxWidth > 600) {
          crossAxisCount = 3;
          childAspectRatio = 0.65;
        } else {
          crossAxisCount = 2;
          childAspectRatio = 0.7;
        }

        return Padding(
          padding: const EdgeInsets.all(16),
          child: GridView.builder(
            controller: _scrollController,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              childAspectRatio: childAspectRatio,
              crossAxisSpacing: spacing,
              mainAxisSpacing: runSpacing,
            ),
            itemCount: _products.length,
            itemBuilder: (context, index) {
              return _buildProductCard(_products[index], theme, isDark);
            },
          ),
        );
      },
    );
  }

  Widget _buildProductCard(Product product, ThemeData theme, bool isDark) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(2),
      ),
      color: isDark ? Colors.grey[850] : Colors.white,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          _showProductDetails(product, theme, isDark);
        },
        borderRadius: BorderRadius.circular(2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Product Image
            Expanded(
              flex: 2,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(12),
                ),
                child: _buildProductImage(product, isDark),
              ),
            ),
            // Product Info
            Expanded(
              flex: 1,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Product Name
                    Text(
                      product.name,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : Colors.black87,
                        fontSize: 13,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    // Price and Stock
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Price
                        Text(
                          '$_currencySymbol${product.price.toStringAsFixed(2)}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
                            fontSize: 14,
                          ),
                        ),
                        // Stock badge
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: product.stock > product.minStock
                                ? Colors.green.withValues(alpha: 0.2)
                                : Colors.orange.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(2),
                          ),
                          child: Text(
                            '${product.stock}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: product.stock > product.minStock
                                  ? Colors.green[700]
                                  : Colors.orange[700],
                              fontWeight: FontWeight.w600,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductImage(Product product, bool isDark) {
    if (product.imageUrl != null && product.imageUrl!.isNotEmpty) {
      // Try to load image from URL or local path
      if (product.imageUrl!.startsWith('http')) {
        return Image.network(
          product.imageUrl!,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return _buildPlaceholderImage(product, isDark);
          },
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return _buildPlaceholderImage(product, isDark);
          },
        );
      } else {
        // Local image path
        return Image.asset(
          product.imageUrl!,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return _buildPlaceholderImage(product, isDark);
          },
        );
      }
    }
    return _buildPlaceholderImage(product, isDark);
  }

  Widget _buildPlaceholderImage(Product product, bool isDark) {
    // Generate a color based on product name for consistency
    final hue = (product.name.hashCode % 360).toDouble();
    final color = HSVColor.fromAHSV(1.0, hue, 0.5, 0.8).toColor();

    return Container(
      color: color.withValues(alpha: 0.3),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.restaurant,
              size: 48,
              color: color,
            ),
            const SizedBox(height: 8),
            Text(
              product.name
                  .substring(
                      0, product.name.length > 10 ? 10 : product.name.length)
                  .toUpperCase(),
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showProductDetails(
      Product product, ThemeData theme, bool isDark) async {
    // Get all sales where this product was used
    await SalesManagementService.initialize();
    // Refresh to get latest data
    await SalesManagementService.refreshFromFiles();
    final allBillings = await SalesManagementService.getPosBillingsRefreshed();
    final allInvoices =
        await SalesManagementService.getSalesInvoicesRefreshed();

    // Find sales containing this product
    final salesWithProduct = <Map<String, dynamic>>[];

    for (final billing in allBillings) {
      final hasProduct =
          billing.items.any((item) => item.productId == product.id);
      if (hasProduct) {
        salesWithProduct.add({
          'type': 'POS',
          'number': billing.saleNumber,
          'date': billing.createdAt,
          'customer': billing.customerName ?? 'Walk-in',
          'amount': billing.totalAmount,
        });
      }
    }

    for (final invoice in allInvoices) {
      final hasProduct =
          invoice.items.any((item) => item.productId == product.id);
      if (hasProduct) {
        salesWithProduct.add({
          'type': 'Invoice',
          'number': invoice.invoiceNumber,
          'date': invoice.invoiceDate,
          'customer': invoice.customerName ?? '-',
          'amount': invoice.totalAmount,
        });
      }
    }

    // Sort by date descending
    salesWithProduct.sort(
        (a, b) => (b['date'] as DateTime).compareTo(a['date'] as DateTime));

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (context) => Dialog(
        child: Container(
          width: 700,
          constraints: const BoxConstraints(maxHeight: 600),
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      product.name,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: theme.textTheme.titleLarge?.color,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
              const Divider(height: 20),
              // Product Details
              Text(
                'Product Details',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: theme.textTheme.titleMedium?.color,
                ),
              ),
              const SizedBox(height: 10),
              _detailRow('SKU:', product.sku, theme),
              _detailRow('Barcode:', product.barcode ?? '-', theme),
              _detailRow('Price:',
                  '$_currencySymbol${product.price.toStringAsFixed(2)}', theme),
              _detailRow(
                  'Cost Price:',
                  '$_currencySymbol${product.costPrice.toStringAsFixed(2)}',
                  theme),
              _detailRow(
                'Stock:',
                '${product.stock} ${product.unit}',
                theme,
                textColor: product.stock > product.minStock
                    ? Colors.green.shade700
                    : Colors.orange.shade700,
              ),
              _detailRow(
                  'Min Stock:', '${product.minStock} ${product.unit}', theme),
              if (product.description != null &&
                  product.description!.isNotEmpty) ...[
                const SizedBox(height: 8),
                _detailRow('Description:', product.description!, theme),
              ],
              const Divider(height: 24),
              // Sales History
              Row(
                children: [
                  Text(
                    'Sales History (${salesWithProduct.length})',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: theme.textTheme.titleMedium?.color,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Flexible(
                child: salesWithProduct.isEmpty
                    ? Center(
                        child: Text(
                          'No sales found for this product',
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.textTheme.bodyMedium?.color,
                          ),
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: salesWithProduct.length,
                        itemBuilder: (context, index) {
                          final sale = salesWithProduct[index];
                          return InkWell(
                            onTap: () {
                              // Copy sale number to clipboard
                              Clipboard.setData(ClipboardData(
                                  text: sale['number'] as String));
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                      'Sale number copied: ${sale['number']}'),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  vertical: 8, horizontal: 12),
                              margin: const EdgeInsets.only(bottom: 6),
                              decoration: BoxDecoration(
                                color: sale['type'] == 'POS'
                                    ? Colors.blue.shade50
                                    : Colors.green.shade50,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  color: sale['type'] == 'POS'
                                      ? Colors.blue.shade200
                                      : Colors.green.shade200,
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: sale['type'] == 'POS'
                                          ? Colors.blue.shade100
                                          : Colors.green.shade100,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                    child: Text(
                                      sale['type'] as String,
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w600,
                                        color: sale['type'] == 'POS'
                                            ? Colors.blue.shade800
                                            : Colors.green.shade800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              sale['number'] as String,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: theme.primaryColor,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Icon(
                                              Icons.copy,
                                              size: 12,
                                              color: theme.primaryColor,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Customer: ${sale['customer']} | Date: ${(sale['date'] as DateTime).day}/${(sale['date'] as DateTime).month}/${(sale['date'] as DateTime).year}',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: theme
                                                .textTheme.bodyMedium?.color,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '$_currencySymbol${(sale['amount'] as num).toStringAsFixed(2)}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: theme.textTheme.bodyLarge?.color,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value, ThemeData theme,
      {Color? textColor}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color:
                    theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12,
                color: textColor ?? theme.textTheme.bodyLarge?.color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
