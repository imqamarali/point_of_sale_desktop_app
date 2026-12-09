import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/crm_management_service.dart';
import '../../services/user_management_service.dart';
import '../../models/customer_group.dart';
import '../../widgets/custom_dialog.dart';
import '../../providers/session_provider.dart';
import 'package:point_of_sale/theme/ace.dart';

class CustomerGroupsScreen extends StatefulWidget {
  const CustomerGroupsScreen({super.key});

  @override
  State<CustomerGroupsScreen> createState() => _CustomerGroupsScreenState();
}

class _CustomerGroupsScreenState extends State<CustomerGroupsScreen> {
  List<CustomerGroup> _groups = [];
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isLoading = true;
  bool _isSearching = false;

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
    setState(() {
      _isLoading = true;
    });
    try {
      await CrmManagementService.initialize();
      if (mounted) {
        setState(() {
          _groups = CrmManagementService.getCustomerGroups();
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

  List<CustomerGroup> get _filteredGroups {
    if (_searchQuery.isEmpty) return _groups;
    final query = _searchQuery.toLowerCase();
    return _groups.where((group) {
      return group.name.toLowerCase().contains(query) ||
          (group.description?.toLowerCase().contains(query) ?? false);
    }).toList();
  }

  int _getCustomerCount(String groupId) {
    return CrmManagementService.getCustomerCountByGroup(groupId);
  }

  Future<void> _showGroupForm({CustomerGroup? group}) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _CustomerGroupFormDialog(
        group: group,
        onSaved: () {
          Navigator.of(dialogContext).pop();
          _loadData();
        },
      ),
    );
  }

  Future<void> _deleteGroup(CustomerGroup group) async {
    final confirm = await ConfirmationDialog.show(
      context: context,
      title: 'Delete Customer Group',
      message: 'Are you sure you want to delete group "${group.name}"?',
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
        await CrmManagementService.deleteCustomerGroup(group.id,
            userId: currentUser?.id);
        _loadData();
        if (mounted) {
          SuccessDialog.show(
            context: context,
            title: 'Success',
            message: 'Customer group deleted successfully.',
          );
        }
      } catch (e) {
        if (mounted) {
          ErrorDialog.show(
            context: context,
            title: 'Error',
            message: 'Failed to delete customer group: $e',
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentUser = Provider.of<SessionProvider>(context).currentUser;
    const route = '/crm/groups';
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
          // Header with Search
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
                      'Customer Groups',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w400,
                        color: Ace.title,
                      ),
                    ),
                    const Spacer(),
                    if (canAdd)
                      ElevatedButton.icon(
                        onPressed: () => _showGroupForm(),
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
                // Search Row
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
                            hintText: 'Search by name or description...',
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
          const SizedBox(height: 10),

          // Data Table
          Expanded(
            child: _isLoading || _isSearching
                ? const Center(
                    child: CircularProgressIndicator(),
                  )
                : _filteredGroups.isEmpty
                    ? Center(
                        child: Text(
                          'No customer groups found',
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
                                        label: Text('Description',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Discount %',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Customers',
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
                                  rows: _filteredGroups.map((group) {
                                    return DataRow(
                                      cells: [
                                        DataCell(ConstrainedBox(
                                          constraints: const BoxConstraints(
                                              maxWidth: 200),
                                          child: Text(group.name,
                                              style:
                                                  const TextStyle(fontSize: 12),
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 1),
                                        )),
                                        DataCell(ConstrainedBox(
                                          constraints: const BoxConstraints(
                                              maxWidth: 250),
                                          child: Text(group.description ?? '-',
                                              style:
                                                  const TextStyle(fontSize: 12),
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 1),
                                        )),
                                        DataCell(Text(
                                            '${group.discountPercent.toStringAsFixed(2)}%',
                                            style:
                                                const TextStyle(fontSize: 12))),
                                        DataCell(Text(
                                            _getCustomerCount(group.id)
                                                .toString(),
                                            style:
                                                const TextStyle(fontSize: 12))),
                                        DataCell(
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: group.isActive
                                                  ? Colors.green.shade50
                                                  : Colors.red.shade50,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              group.isActive
                                                  ? 'Active'
                                                  : 'Inactive',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: group.isActive
                                                    ? Colors.green.shade700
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
                                                      _showGroupForm(
                                                          group: group),
                                                  tooltip: 'Edit',
                                                ),
                                              if (canDelete)
                                                IconButton(
                                                  icon: const Icon(Icons.delete,
                                                      size: 18,
                                                      color: Colors.red),
                                                  onPressed: () =>
                                                      _deleteGroup(group),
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

class _CustomerGroupFormDialog extends StatefulWidget {
  final CustomerGroup? group;
  final VoidCallback onSaved;

  const _CustomerGroupFormDialog({
    required this.group,
    required this.onSaved,
  });

  @override
  State<_CustomerGroupFormDialog> createState() =>
      _CustomerGroupFormDialogState();
}

class _CustomerGroupFormDialogState extends State<_CustomerGroupFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _descriptionController;
  late TextEditingController _discountController;
  bool _isActive = true;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.group?.name ?? '');
    _descriptionController =
        TextEditingController(text: widget.group?.description ?? '');
    _discountController = TextEditingController(
        text: widget.group?.discountPercent.toString() ?? '0.0');
    _isActive = widget.group?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _discountController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_formKey.currentState!.validate()) {
      try {
        final now = DateTime.now();
        if (widget.group == null) {
          // Create new group
          final newGroup = CustomerGroup(
            id: 'grp_${DateTime.now().millisecondsSinceEpoch}',
            name: _nameController.text.trim(),
            description: _descriptionController.text.trim().isEmpty
                ? null
                : _descriptionController.text.trim(),
            discountPercent: double.tryParse(_discountController.text) ?? 0.0,
            isActive: _isActive,
            createdAt: now,
          );
          final sessionProvider =
              Provider.of<SessionProvider>(context, listen: false);
          final currentUser = sessionProvider.currentUser;
          await CrmManagementService.createCustomerGroup(newGroup,
              userId: currentUser?.id);
        } else {
          // Update existing group
          final updatedGroup = widget.group!.copyWith(
            name: _nameController.text.trim(),
            description: _descriptionController.text.trim().isEmpty
                ? null
                : _descriptionController.text.trim(),
            discountPercent: double.tryParse(_discountController.text) ?? 0.0,
            isActive: _isActive,
            updatedAt: now,
          );
          final sessionProvider =
              Provider.of<SessionProvider>(context, listen: false);
          final currentUser = sessionProvider.currentUser;
          await CrmManagementService.updateCustomerGroup(updatedGroup,
              userId: currentUser?.id);
        }
        widget.onSaved();
        if (mounted) {
          SuccessDialog.show(
            context: context,
            title: 'Success',
            message: widget.group == null
                ? 'Customer group created successfully.'
                : 'Customer group updated successfully.',
          );
        }
      } catch (e) {
        if (mounted) {
          ErrorDialog.show(
            context: context,
            title: 'Error',
            message: 'Failed to save customer group: $e',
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
          widget.group == null ? 'Add Customer Group' : 'Edit Customer Group',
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
                  labelText: 'Name *',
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
                    return 'Please enter group name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),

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
              const SizedBox(height: 10),

              // Discount Percent
              TextFormField(
                controller: _discountController,
                decoration: InputDecoration(
                  labelText: 'Discount Percentage',
                  suffixText: '%',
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
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                validator: (value) {
                  if (value != null && value.isNotEmpty) {
                    final discount = double.tryParse(value);
                    if (discount == null) {
                      return 'Please enter a valid number';
                    }
                    if (discount < 0 || discount > 100) {
                      return 'Discount must be between 0 and 100';
                    }
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),

              // Active Status
              CheckboxListTile(
                title: Text('Active',
                    style: TextStyle(color: theme.textTheme.bodyLarge?.color)),
                value: _isActive,
                onChanged: (value) {
                  setState(() {
                    _isActive = value ?? true;
                  });
                },
                controlAffinity: ListTileControlAffinity.leading,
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
