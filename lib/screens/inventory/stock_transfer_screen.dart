import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/inventory_management_service.dart';
import '../../services/user_management_service.dart';
import '../../models/stock_transfer.dart';
import '../../models/product.dart';
import '../../models/warehouse.dart';
import '../../widgets/custom_dialog.dart';
import '../../providers/session_provider.dart';
import 'package:point_of_sale/theme/ace.dart';

class StockTransferScreen extends StatefulWidget {
  const StockTransferScreen({super.key});

  @override
  State<StockTransferScreen> createState() => _StockTransferScreenState();
}

class _StockTransferScreenState extends State<StockTransferScreen> {
  List<StockTransfer> _transfers = [];
  List<Product> _products = [];
  List<Warehouse> _warehouses = [];
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isLoading = true;
  bool _isSearching = false;
  DateTime _startDate = DateTime.now().subtract(const Duration(days: 30));
  DateTime _endDate = DateTime.now();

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
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });
    try {
      await InventoryManagementService.initialize();
      if (mounted) {
        // Load filtered data on-demand
        final filtered =
            await InventoryManagementService.loadStockTransfersFiltered(
          searchQuery: _searchQuery.isEmpty ? null : _searchQuery,
          startDate: _startDate,
          endDate: _endDate,
        );
        setState(() {
          _transfers = filtered;
          _products = InventoryManagementService.getProducts();
          _warehouses = InventoryManagementService.getWarehouses();
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _performSearch() async {
    setState(() {
      _isSearching = true;
    });
    try {
      final filtered =
          await InventoryManagementService.loadStockTransfersFiltered(
        searchQuery: _searchQuery.isEmpty ? null : _searchQuery,
        startDate: _startDate,
        endDate: _endDate,
      );
      if (mounted) {
        setState(() {
          _transfers = filtered;
          _isSearching = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSearching = false;
        });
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
      setState(() {
        _startDate = picked;
      });
    }
  }

  Future<void> _pickEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate,
      firstDate: _startDate,
      lastDate: DateTime.now(),
    );
    if (picked != null && picked != _endDate) {
      setState(() {
        _endDate = picked;
      });
    }
  }

  List<StockTransfer> get _filteredTransfers {
    return _transfers;
  }

  String _getProductName(String productId) {
    final product = _products.firstWhere(
      (p) => p.id == productId,
      orElse: () => Product(
        id: '',
        name: '-',
        sku: '',
        price: 0.0,
        costPrice: 0.0,
        createdAt: DateTime.now(),
      ),
    );
    return product.name;
  }

  String _getWarehouseName(String warehouseId) {
    final warehouse = _warehouses.firstWhere(
      (w) => w.id == warehouseId,
      orElse: () => Warehouse(id: '', name: '-', createdAt: DateTime.now()),
    );
    return warehouse.name;
  }

  Future<void> _showTransferForm({StockTransfer? transfer}) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _TransferFormDialog(
        transfer: transfer,
        products: _products,
        warehouses: _warehouses,
        onSaved: () {
          Navigator.of(dialogContext).pop();
          _loadData();
        },
      ),
    );
  }

  Future<void> _deleteTransfer(StockTransfer transfer) async {
    final confirm = await ConfirmationDialog.show(
      context: context,
      title: 'Delete Stock Transfer',
      message:
          'Are you sure you want to delete transfer "${transfer.reference}"?',
      confirmText: 'Delete',
      cancelText: 'Cancel',
      isDanger: true,
      icon: Icons.delete_outline,
    );

    if (confirm == true && mounted) {
      try {
        final sessionProvider =
            Provider.of<SessionProvider>(context, listen: false);
        final currentUser = sessionProvider.currentUser;
        await InventoryManagementService.deleteStockTransfer(transfer.id,
            userId: currentUser?.id);
        _loadData();
        if (mounted) {
          SuccessDialog.show(
            context: context,
            title: 'Success',
            message: 'Stock transfer deleted successfully.',
          );
        }
      } catch (e) {
        if (mounted) {
          ErrorDialog.show(
            context: context,
            title: 'Error',
            message: 'Failed to delete stock transfer: $e',
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentUser = Provider.of<SessionProvider>(context).currentUser;
    const route = '/inventory/transfer';
    final canAdd =
        UserManagementService.hasRoutePermissionType(currentUser, route, 'add');
    final canEdit = UserManagementService.hasRoutePermissionType(
        currentUser, route, 'edit');
    final canDelete = UserManagementService.hasRoutePermissionType(
        currentUser, route, 'delete');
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
                // Title and Action Button Row
                Row(
                  children: [
                    const Text(
                      'Stock Transfers',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w400,
                        color: Ace.title,
                      ),
                    ),
                    const Spacer(),
                    if (canAdd)
                      ElevatedButton.icon(
                        onPressed: () => _showTransferForm(),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Add New'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.primaryColor,
                          foregroundColor: Colors.white,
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
                            hintText: 'Search by reference or product...',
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
                        onPressed: _performSearch,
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

          // Data Table
          Expanded(
            child: _isLoading || _isSearching
                ? const Center(child: CircularProgressIndicator())
                : _filteredTransfers.isEmpty
                    ? Center(
                        child: Text(
                          'No stock transfers found',
                          style: TextStyle(
                              color: theme.textTheme.bodyMedium?.color),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          return Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              border: Border.all(color: theme.dividerColor),
                              borderRadius: BorderRadius.circular(2),
                            ),
                            margin: const EdgeInsets.all(12),
                            child: SingleChildScrollView(
                              scrollDirection: Axis.vertical,
                              child: SizedBox(
                                width: constraints.maxWidth,
                                child: DataTable(
                                  border: Ace.tableBorder(context),
                                  columnSpacing: 12,
                                  horizontalMargin: 16,
                                  columns: const [
                                    DataColumn(
                                        label: Text('Reference',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Date',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Product',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('From',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('To',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Quantity',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Status',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Actions',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                  ],
                                  rows: _filteredTransfers.map((transfer) {
                                    return DataRow(
                                      cells: [
                                        DataCell(ConstrainedBox(
                                          constraints: const BoxConstraints(
                                              maxWidth: 150),
                                          child: Text(transfer.reference,
                                              style:
                                                  const TextStyle(fontSize: 12),
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 1),
                                        )),
                                        DataCell(ConstrainedBox(
                                          constraints: const BoxConstraints(
                                              maxWidth: 100),
                                          child: Text(
                                              '${transfer.date.year}-${transfer.date.month.toString().padLeft(2, '0')}-${transfer.date.day.toString().padLeft(2, '0')}',
                                              style:
                                                  const TextStyle(fontSize: 12),
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 1),
                                        )),
                                        DataCell(ConstrainedBox(
                                          constraints: const BoxConstraints(
                                              maxWidth: 150),
                                          child: Text(
                                              _getProductName(
                                                  transfer.productId),
                                              style:
                                                  const TextStyle(fontSize: 12),
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 1),
                                        )),
                                        DataCell(ConstrainedBox(
                                          constraints: const BoxConstraints(
                                              maxWidth: 120),
                                          child: Text(
                                              _getWarehouseName(
                                                  transfer.fromWarehouseId),
                                              style:
                                                  const TextStyle(fontSize: 12),
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 1),
                                        )),
                                        DataCell(ConstrainedBox(
                                          constraints: const BoxConstraints(
                                              maxWidth: 120),
                                          child: Text(
                                              _getWarehouseName(
                                                  transfer.toWarehouseId),
                                              style:
                                                  const TextStyle(fontSize: 12),
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 1),
                                        )),
                                        DataCell(ConstrainedBox(
                                          constraints: const BoxConstraints(
                                              maxWidth: 80),
                                          child: Text(
                                              transfer.quantity.toString(),
                                              style:
                                                  const TextStyle(fontSize: 12),
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 1),
                                        )),
                                        DataCell(
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: transfer.status ==
                                                      TransferStatus.completed
                                                  ? Colors.green.shade50
                                                  : transfer.status ==
                                                          TransferStatus.pending
                                                      ? Colors.orange.shade50
                                                      : Colors.red.shade50,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              transfer.status ==
                                                      TransferStatus.completed
                                                  ? 'Completed'
                                                  : transfer.status ==
                                                          TransferStatus.pending
                                                      ? 'Pending'
                                                      : 'Cancelled',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: transfer.status ==
                                                        TransferStatus.completed
                                                    ? Colors.green.shade700
                                                    : transfer.status ==
                                                            TransferStatus
                                                                .pending
                                                        ? Colors.orange.shade700
                                                        : Colors.red.shade700,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                        ),
                                        DataCell(
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (canEdit)
                                                IconButton(
                                                  icon: Icon(Icons.edit,
                                                      size: 18,
                                                      color:
                                                          theme.primaryColor),
                                                  onPressed: () =>
                                                      _showTransferForm(
                                                          transfer: transfer),
                                                  tooltip: 'Edit',
                                                ),
                                              if (canDelete)
                                                IconButton(
                                                  icon: const Icon(Icons.delete,
                                                      size: 18,
                                                      color: Colors.red),
                                                  onPressed: () =>
                                                      _deleteTransfer(transfer),
                                                  tooltip: 'Delete',
                                                ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    );
                                  }).toList(),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _TransferFormDialog extends StatefulWidget {
  final StockTransfer? transfer;
  final List<Product> products;
  final List<Warehouse> warehouses;
  final VoidCallback onSaved;

  const _TransferFormDialog({
    required this.transfer,
    required this.products,
    required this.warehouses,
    required this.onSaved,
  });

  @override
  State<_TransferFormDialog> createState() => _TransferFormDialogState();
}

class _TransferFormDialogState extends State<_TransferFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _referenceController;
  late DateTime _selectedDate;
  String? _selectedProductId;
  String? _selectedFromWarehouseId;
  String? _selectedToWarehouseId;
  late TextEditingController _quantityController;
  TransferStatus _status = TransferStatus.pending;
  late TextEditingController _notesController;

  @override
  void initState() {
    super.initState();
    _referenceController = TextEditingController(
        text: widget.transfer?.reference ??
            InventoryManagementService.generateReference('TRF'));
    _selectedDate = widget.transfer?.date ?? DateTime.now();
    _selectedProductId = widget.transfer?.productId;
    _selectedFromWarehouseId = widget.transfer?.fromWarehouseId;
    _selectedToWarehouseId = widget.transfer?.toWarehouseId;
    _status = widget.transfer?.status ?? TransferStatus.pending;
    _quantityController =
        TextEditingController(text: widget.transfer?.quantity.toString() ?? '');
    _notesController =
        TextEditingController(text: widget.transfer?.notes ?? '');
  }

  @override
  void dispose() {
    _referenceController.dispose();
    _quantityController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _save() async {
    if (_formKey.currentState!.validate()) {
      if (_selectedFromWarehouseId == _selectedToWarehouseId) {
        if (mounted) {
          ErrorDialog.show(
            context: context,
            title: 'Error',
            message: 'From and To warehouses cannot be the same.',
          );
        }
        return;
      }

      try {
        final now = DateTime.now();
        if (widget.transfer == null) {
          // Create new transfer
          final newTransfer = StockTransfer(
            id: 'trf_${DateTime.now().millisecondsSinceEpoch}',
            reference: _referenceController.text.trim(),
            date: _selectedDate,
            productId: _selectedProductId!,
            fromWarehouseId: _selectedFromWarehouseId!,
            toWarehouseId: _selectedToWarehouseId!,
            quantity: int.tryParse(_quantityController.text) ?? 0,
            status: _status,
            notes: _notesController.text.trim().isEmpty
                ? null
                : _notesController.text.trim(),
            createdAt: now,
          );
          final sessionProvider =
              Provider.of<SessionProvider>(context, listen: false);
          final currentUser = sessionProvider.currentUser;
          await InventoryManagementService.createStockTransfer(newTransfer,
              userId: currentUser?.id);
        } else {
          // Update existing transfer
          final updatedTransfer = widget.transfer!.copyWith(
            reference: _referenceController.text.trim(),
            date: _selectedDate,
            productId: _selectedProductId!,
            fromWarehouseId: _selectedFromWarehouseId!,
            toWarehouseId: _selectedToWarehouseId!,
            quantity: int.tryParse(_quantityController.text) ?? 0,
            status: _status,
            notes: _notesController.text.trim().isEmpty
                ? null
                : _notesController.text.trim(),
            updatedAt: now,
          );
          final sessionProvider =
              Provider.of<SessionProvider>(context, listen: false);
          final currentUser = sessionProvider.currentUser;
          await InventoryManagementService.updateStockTransfer(updatedTransfer,
              userId: currentUser?.id);
        }
        widget.onSaved();
        if (mounted) {
          SuccessDialog.show(
            context: context,
            title: 'Success',
            message: widget.transfer == null
                ? 'Stock transfer created successfully.'
                : 'Stock transfer updated successfully.',
          );
        }
      } catch (e) {
        if (mounted) {
          ErrorDialog.show(
            context: context,
            title: 'Error',
            message: 'Failed to save stock transfer: $e',
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CustomDialog(
      title: widget.transfer == null
          ? 'Add Stock Transfer'
          : 'Edit Stock Transfer',
      width: 600,
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Reference and Date
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _referenceController,
                      decoration: InputDecoration(
                        labelText: 'Reference *',
                        border: OutlineInputBorder(
                          borderSide: BorderSide(color: theme.dividerColor),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: theme.dividerColor),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide:
                              BorderSide(color: theme.primaryColor, width: 2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        errorBorder: OutlineInputBorder(
                          borderSide:
                              BorderSide(color: theme.colorScheme.error),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        focusedErrorBorder: OutlineInputBorder(
                          borderSide: BorderSide(
                              color: theme.colorScheme.error, width: 2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter reference';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: InkWell(
                      onTap: () => _selectDate(context),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'Date *',
                          border: OutlineInputBorder(
                            borderSide: BorderSide(color: theme.dividerColor),
                            borderRadius: BorderRadius.circular(2),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: theme.dividerColor),
                            borderRadius: BorderRadius.circular(2),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderSide:
                                BorderSide(color: theme.primaryColor, width: 2),
                            borderRadius: BorderRadius.circular(2),
                          ),
                          suffixIcon: const Icon(Icons.calendar_today),
                        ),
                        child: Text(
                          '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Product
              DropdownButtonFormField<String>(
                initialValue: _selectedProductId,
                decoration: InputDecoration(
                  labelText: 'Product *',
                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: theme.dividerColor),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: theme.dividerColor),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: theme.primaryColor, width: 2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  errorBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: theme.colorScheme.error),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  focusedErrorBorder: OutlineInputBorder(
                    borderSide:
                        BorderSide(color: theme.colorScheme.error, width: 2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                items: widget.products
                    .map((product) => DropdownMenuItem(
                        value: product.id, child: Text(product.name)))
                    .toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedProductId = value;
                  });
                },
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please select a product';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),

              // From and To Warehouses
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedFromWarehouseId,
                      decoration: InputDecoration(
                        labelText: 'From Warehouse *',
                        border: OutlineInputBorder(
                          borderSide: BorderSide(color: theme.dividerColor),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: theme.dividerColor),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide:
                              BorderSide(color: theme.primaryColor, width: 2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        errorBorder: OutlineInputBorder(
                          borderSide:
                              BorderSide(color: theme.colorScheme.error),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        focusedErrorBorder: OutlineInputBorder(
                          borderSide: BorderSide(
                              color: theme.colorScheme.error, width: 2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      items: widget.warehouses
                          .fold<Map<String, Warehouse>>({}, (map, warehouse) {
                            map[warehouse.id] = warehouse;
                            return map;
                          })
                          .values
                          .map((warehouse) => DropdownMenuItem(
                              value: warehouse.id, child: Text(warehouse.name)))
                          .toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedFromWarehouseId = value;
                          // Reset "To Warehouse" if it matches the selected "From Warehouse"
                          if (_selectedToWarehouseId == value) {
                            _selectedToWarehouseId = null;
                          }
                        });
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please select from warehouse';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedToWarehouseId != null &&
                              _selectedToWarehouseId !=
                                  _selectedFromWarehouseId &&
                              widget.warehouses
                                  .any((w) => w.id == _selectedToWarehouseId)
                          ? _selectedToWarehouseId
                          : null,
                      decoration: InputDecoration(
                        labelText: 'To Warehouse *',
                        border: OutlineInputBorder(
                          borderSide: BorderSide(color: theme.dividerColor),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: theme.dividerColor),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide:
                              BorderSide(color: theme.primaryColor, width: 2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        errorBorder: OutlineInputBorder(
                          borderSide:
                              BorderSide(color: theme.colorScheme.error),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        focusedErrorBorder: OutlineInputBorder(
                          borderSide: BorderSide(
                              color: theme.colorScheme.error, width: 2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      items: widget.warehouses
                          .fold<Map<String, Warehouse>>({}, (map, warehouse) {
                            map[warehouse.id] = warehouse;
                            return map;
                          })
                          .values
                          .where((warehouse) =>
                              warehouse.id != _selectedFromWarehouseId)
                          .map((warehouse) => DropdownMenuItem(
                              value: warehouse.id, child: Text(warehouse.name)))
                          .toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedToWarehouseId = value;
                        });
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please select to warehouse';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Quantity and Status
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _quantityController,
                      decoration: InputDecoration(
                        labelText: 'Quantity *',
                        border: OutlineInputBorder(
                          borderSide: BorderSide(color: theme.dividerColor),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: theme.dividerColor),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide:
                              BorderSide(color: theme.primaryColor, width: 2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        errorBorder: OutlineInputBorder(
                          borderSide:
                              BorderSide(color: theme.colorScheme.error),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        focusedErrorBorder: OutlineInputBorder(
                          borderSide: BorderSide(
                              color: theme.colorScheme.error, width: 2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter quantity';
                        }
                        if (int.tryParse(value) == null ||
                            int.parse(value) <= 0) {
                          return 'Please enter a valid quantity';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: DropdownButtonFormField<TransferStatus>(
                      initialValue: _status,
                      decoration: InputDecoration(
                        labelText: 'Status *',
                        border: OutlineInputBorder(
                          borderSide: BorderSide(color: theme.dividerColor),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: theme.dividerColor),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide:
                              BorderSide(color: theme.primaryColor, width: 2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        errorBorder: OutlineInputBorder(
                          borderSide:
                              BorderSide(color: theme.colorScheme.error),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        focusedErrorBorder: OutlineInputBorder(
                          borderSide: BorderSide(
                              color: theme.colorScheme.error, width: 2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      items: TransferStatus.values.map((status) {
                        return DropdownMenuItem(
                          value: status,
                          child: Text(status == TransferStatus.completed
                              ? 'Completed'
                              : status == TransferStatus.pending
                                  ? 'Pending'
                                  : 'Cancelled'),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() {
                          _status = value ?? TransferStatus.pending;
                        });
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Notes
              TextFormField(
                controller: _notesController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Notes',
                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: theme.dividerColor),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: theme.dividerColor),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: theme.primaryColor, width: 2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  errorBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: theme.colorScheme.error),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  focusedErrorBorder: OutlineInputBorder(
                    borderSide:
                        BorderSide(color: theme.colorScheme.error, width: 2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        const CustomDialogAction(
          label: 'Cancel',
          dismissOnPressed: true,
        ),
        CustomDialogAction(
          label: 'Save',
          isPrimary: true,
          onPressed: _save,
          dismissOnPressed: false,
        ),
      ],
      showCloseButton: true,
    );
  }
}
