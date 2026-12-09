import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/payment_method.dart';
import '../../services/payment_method_service.dart';
import '../../services/user_management_service.dart';
import '../../widgets/custom_dialog.dart';
import '../../providers/session_provider.dart';
import 'package:point_of_sale/theme/ace.dart';

class PaymentMethodsScreen extends StatefulWidget {
  const PaymentMethodsScreen({super.key});

  @override
  State<PaymentMethodsScreen> createState() => _PaymentMethodsScreenState();
}

class _PaymentMethodsScreenState extends State<PaymentMethodsScreen> {
  List<PaymentMethod> _paymentMethods = [];
  String _searchQuery = '';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });
    try {
      await PaymentMethodService.initialize();
      if (mounted) {
        setState(() {
          _paymentMethods = PaymentMethodService.getPaymentMethods();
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

  List<PaymentMethod> get _filteredPaymentMethods {
    if (_searchQuery.isEmpty) return _paymentMethods;
    final query = _searchQuery.toLowerCase();
    return _paymentMethods.where((method) {
      return method.name.toLowerCase().contains(query) ||
          method.type.toLowerCase().contains(query) ||
          (method.description?.toLowerCase().contains(query) ?? false);
    }).toList();
  }

  Future<void> _showPaymentMethodForm({PaymentMethod? method}) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _PaymentMethodFormDialog(
        method: method,
        onSaved: () {
          Navigator.of(dialogContext).pop();
          _loadData();
        },
      ),
    );
  }

  Future<void> _deletePaymentMethod(PaymentMethod method) async {
    final confirm = await ConfirmationDialog.show(
      context: context,
      title: 'Delete Payment Method',
      message:
          'Are you sure you want to delete payment method "${method.name}"?',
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
        await PaymentMethodService.deletePaymentMethod(method.id,
            userId: currentUser?.id);
        _loadData();
        if (mounted) {
          SuccessDialog.show(
            context: context,
            title: 'Success',
            message: 'Payment method deleted successfully.',
          );
        }
      } catch (e) {
        if (mounted) {
          ErrorDialog.show(
            context: context,
            title: 'Error',
            message: 'Failed to delete payment method: $e',
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentUser = Provider.of<SessionProvider>(context).currentUser;
    const route = '/settings/payment_methods';
    final canAdd =
        UserManagementService.hasRoutePermissionType(currentUser, route, 'add');
    final canEdit = UserManagementService.hasRoutePermissionType(
        currentUser, route, 'edit');
    final canDelete = UserManagementService.hasRoutePermissionType(
        currentUser, route, 'delete');

    return Container(
      color: theme.scaffoldBackgroundColor,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.payment, size: 28, color: theme.primaryColor),
                  const SizedBox(width: 12),
                  Text(
                    'Payment Methods',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: theme.textTheme.headlineMedium?.color,
                    ),
                  ),
                ],
              ),
              if (canAdd)
                ElevatedButton.icon(
                  onPressed: () => _showPaymentMethodForm(),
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

          // Search Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: theme.cardColor,
              border: Border.all(color: theme.dividerColor),
              borderRadius: BorderRadius.circular(2),
            ),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search payment methods...',
                border: InputBorder.none,
                icon: Icon(Icons.search,
                    color: theme.textTheme.bodyMedium?.color),
              ),
              style: TextStyle(color: theme.textTheme.bodyLarge?.color),
              onChanged: (value) {
                setState(() {
                  _searchQuery = value;
                });
              },
            ),
          ),
          const SizedBox(height: 10),

          // Data Table
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredPaymentMethods.isEmpty
                    ? Center(
                        child: Text(
                          'No payment methods found',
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
                                        label: Text('Name',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Type',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Status',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Default',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Description',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Actions',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                  ],
                                  rows: _filteredPaymentMethods.map((method) {
                                    return DataRow(
                                      cells: [
                                        DataCell(Text(method.name,
                                            style:
                                                const TextStyle(fontSize: 12),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis)),
                                        DataCell(
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: _getTypeColor(method.type)
                                                  .withValues(alpha: 0.1),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                              border: Border.all(
                                                color:
                                                    _getTypeColor(method.type)
                                                        .withValues(alpha: 0.3),
                                              ),
                                            ),
                                            child: Text(
                                              method.type,
                                              style: TextStyle(
                                                fontSize: 11,
                                                color:
                                                    _getTypeColor(method.type),
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                        ),
                                        DataCell(
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: method.status == 'Active'
                                                  ? Colors.green.shade50
                                                  : Colors.red.shade50,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              method.status,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: method.status == 'Active'
                                                    ? Colors.green.shade700
                                                    : Colors.red.shade700,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                        ),
                                        DataCell(
                                          method.isDefault
                                              ? Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 8,
                                                      vertical: 4),
                                                  decoration: BoxDecoration(
                                                    color: Colors.blue.shade50,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            4),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Icon(Icons.star,
                                                          size: 14,
                                                          color: Colors
                                                              .blue.shade700),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        'Default',
                                                        style: TextStyle(
                                                          fontSize: 11,
                                                          color: Colors
                                                              .blue.shade700,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                )
                                              : const Text('-',
                                                  style:
                                                      TextStyle(fontSize: 12)),
                                        ),
                                        DataCell(ConstrainedBox(
                                          constraints: const BoxConstraints(
                                              maxWidth: 200),
                                          child: Text(method.description ?? '-',
                                              style:
                                                  const TextStyle(fontSize: 12),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis),
                                        )),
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
                                                      _showPaymentMethodForm(
                                                          method: method),
                                                  tooltip: 'Edit',
                                                ),
                                              if (canDelete)
                                                IconButton(
                                                  icon: const Icon(Icons.delete,
                                                      size: 18,
                                                      color: Colors.red),
                                                  onPressed: () =>
                                                      _deletePaymentMethod(
                                                          method),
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

  Color _getTypeColor(String type) {
    switch (type.toLowerCase()) {
      case 'cash':
        return Colors.green;
      case 'card':
        return Colors.blue;
      case 'bank':
        return Colors.purple;
      case 'mobile payment':
        return Colors.orange;
      case 'check':
        return Colors.teal;
      default:
        return Colors.grey;
    }
  }
}

class _PaymentMethodFormDialog extends StatefulWidget {
  final PaymentMethod? method;
  final VoidCallback onSaved;

  const _PaymentMethodFormDialog({
    required this.method,
    required this.onSaved,
  });

  @override
  State<_PaymentMethodFormDialog> createState() =>
      _PaymentMethodFormDialogState();
}

class _PaymentMethodFormDialogState extends State<_PaymentMethodFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _descriptionController;
  String _selectedType = 'Cash';
  String _selectedStatus = 'Active';
  bool _isDefault = false;

  final List<String> _paymentTypes = [
    'Cash',
    'Card',
    'Bank',
    'Mobile Payment',
    'Check',
    'Other'
  ];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.method?.name ?? '');
    _descriptionController =
        TextEditingController(text: widget.method?.description ?? '');
    _selectedType = widget.method?.type ?? 'Cash';
    _selectedStatus = widget.method?.status ?? 'Active';
    _isDefault = widget.method?.isDefault ?? false;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_formKey.currentState!.validate()) {
      try {
        final now = DateTime.now();
        final method = PaymentMethod(
          id: widget.method?.id ??
              'pm_${DateTime.now().millisecondsSinceEpoch}',
          name: _nameController.text.trim(),
          type: _selectedType,
          status: _selectedStatus,
          isDefault: _isDefault,
          description: _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          createdAt: widget.method?.createdAt ?? now,
          updatedAt: now,
        );

        final sessionProvider =
            Provider.of<SessionProvider>(context, listen: false);
        final currentUser = sessionProvider.currentUser;

        if (widget.method == null) {
          await PaymentMethodService.createPaymentMethod(method,
              userId: currentUser?.id);
        } else {
          await PaymentMethodService.updatePaymentMethod(method,
              userId: currentUser?.id);
        }

        widget.onSaved();
        if (mounted) {
          SuccessDialog.show(
            context: context,
            title: 'Success',
            message: widget.method == null
                ? 'Payment method created successfully.'
                : 'Payment method updated successfully.',
          );
        }
      } catch (e) {
        if (mounted) {
          ErrorDialog.show(
            context: context,
            title: 'Error',
            message: 'Failed to save payment method: $e',
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CustomDialog(
      title:
          widget.method == null ? 'Add Payment Method' : 'Edit Payment Method',
      icon: Icons.payment,
      width: 600,
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Name
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: 'Payment Method Name *',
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
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter payment method name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),

              // Type and Status
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedType,
                      decoration: InputDecoration(
                        labelText: 'Type *',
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
                      ),
                      items: _paymentTypes.map((type) {
                        return DropdownMenuItem(value: type, child: Text(type));
                      }).toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedType = value!;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedStatus,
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
                      ),
                      items: const [
                        DropdownMenuItem(
                            value: 'Active', child: Text('Active')),
                        DropdownMenuItem(
                            value: 'Inactive', child: Text('Inactive')),
                      ],
                      onChanged: (value) {
                        setState(() {
                          _selectedStatus = value!;
                        });
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Default Checkbox
              CheckboxListTile(
                title: Text('Set as Default Payment Method',
                    style: TextStyle(color: theme.textTheme.bodyLarge?.color)),
                value: _isDefault,
                onChanged: (value) {
                  setState(() {
                    _isDefault = value ?? false;
                  });
                },
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
              const SizedBox(height: 8),

              // Description
              TextFormField(
                controller: _descriptionController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Description',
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
