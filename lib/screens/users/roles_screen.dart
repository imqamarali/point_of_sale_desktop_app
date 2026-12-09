import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/user_management_service.dart';
import '../../models/role.dart';
import '../../models/permission.dart';
import '../../widgets/custom_dialog.dart';
import '../../providers/session_provider.dart';
import 'package:point_of_sale/theme/ace.dart';

class RolesScreen extends StatefulWidget {
  const RolesScreen({super.key});

  @override
  State<RolesScreen> createState() => _RolesScreenState();
}

class _RolesScreenState extends State<RolesScreen> {
  List<Role> _roles = [];
  List<Permission> _permissions = [];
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
      // Initialize service and load from files
      await UserManagementService.initialize();
      if (mounted) {
        setState(() {
          _roles = UserManagementService.getRoles();
          _permissions = UserManagementService.getPermissions();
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

  List<Role> get _filteredRoles {
    if (_searchQuery.isEmpty) return _roles;
    final query = _searchQuery.toLowerCase();
    return _roles.where((role) {
      return role.name.toLowerCase().contains(query) ||
          (role.description?.toLowerCase().contains(query) ?? false);
    }).toList();
  }

  String _getPermissionsCount(Role role) {
    return '${role.permissionIds.length} permissions';
  }

  String _getUsersCount(Role role) {
    final users = UserManagementService.getUsers();
    final count = users.where((user) => user.roleId == role.id).length;
    return '$count users';
  }

  Future<void> _showRoleForm({Role? role}) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _RoleFormDialog(
        role: role,
        permissions: _permissions,
        onSaved: () {
          Navigator.of(dialogContext).pop();
          _loadData();
        },
      ),
    );
  }

  Future<void> _deleteRole(Role role) async {
    final confirm = await ConfirmationDialog.show(
      context: context,
      title: 'Delete Role',
      message: 'Are you sure you want to delete role "${role.name}"?',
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
        await UserManagementService.deleteRole(role.id,
            userId: currentUser?.id);
        _loadData();
        if (mounted) {
          SuccessDialog.show(
            context: context,
            title: 'Success',
            message: 'Role deleted successfully.',
          );
        }
      } catch (e) {
        if (mounted) {
          ErrorDialog.show(
            context: context,
            title: 'Error',
            message: 'Failed to delete role: $e',
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentUser = Provider.of<SessionProvider>(context).currentUser;
    const route = '/users/roles';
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
              Text(
                'Roles',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: theme.textTheme.headlineMedium?.color,
                ),
              ),
              if (canAdd)
                ElevatedButton.icon(
                  onPressed: () => _showRoleForm(),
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
                hintText: 'Search roles...',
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
                ? const Center(
                    child: CircularProgressIndicator(),
                  )
                : _filteredRoles.isEmpty
                    ? Center(
                        child: Text(
                          'No roles found',
                          style: TextStyle(
                              color: theme.textTheme.bodyMedium?.color),
                        ),
                      )
                    : Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: theme.dividerColor),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: SizedBox(
                          width: double.infinity,
                          child: DataTable(
                            border: Ace.tableBorder(context),
                            columns: const [
                              DataColumn(
                                  label: Text('Name',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14))),
                              DataColumn(
                                  label: Text('Description',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14))),
                              DataColumn(
                                  label: Text('Permissions',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14))),
                              DataColumn(
                                  label: Text('Users',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14))),
                              DataColumn(
                                  label: Text('Status',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14))),
                              DataColumn(
                                  label: Text('Actions',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14))),
                            ],
                            rows: _filteredRoles.map((role) {
                              return DataRow(
                                cells: [
                                  DataCell(Text(role.name,
                                      style: const TextStyle(fontSize: 14))),
                                  DataCell(Text(role.description ?? '-',
                                      style: const TextStyle(fontSize: 14))),
                                  DataCell(Text(_getPermissionsCount(role),
                                      style: const TextStyle(fontSize: 14))),
                                  DataCell(Text(_getUsersCount(role),
                                      style: const TextStyle(fontSize: 14))),
                                  DataCell(
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: role.isActive
                                            ? Colors.green.shade50
                                            : Colors.red.shade50,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        role.isActive ? 'Active' : 'Inactive',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: role.isActive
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
                                                color: theme.primaryColor),
                                            onPressed: () =>
                                                _showRoleForm(role: role),
                                            tooltip: 'Edit',
                                          ),
                                        if (canDelete)
                                          IconButton(
                                            icon: const Icon(Icons.delete,
                                                size: 18, color: Colors.red),
                                            onPressed: () => _deleteRole(role),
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
          ),
        ],
      ),
    );
  }
}

class _RoleFormDialog extends StatefulWidget {
  final Role? role;
  final List<Permission> permissions;
  final VoidCallback onSaved;

  const _RoleFormDialog({
    required this.role,
    required this.permissions,
    required this.onSaved,
  });

  @override
  State<_RoleFormDialog> createState() => _RoleFormDialogState();
}

class _RoleFormDialogState extends State<_RoleFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _descriptionController;
  Set<String> _selectedPermissionIds = {};
  bool _isActive = true;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.role?.name ?? '');
    _descriptionController =
        TextEditingController(text: widget.role?.description ?? '');
    _selectedPermissionIds = Set.from(widget.role?.permissionIds ?? []);
    _isActive = widget.role?.isActive ?? true;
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
        if (widget.role == null) {
          // Create new role
          final newRole = Role(
            id: 'role_${DateTime.now().millisecondsSinceEpoch}',
            name: _nameController.text.trim(),
            description: _descriptionController.text.trim().isEmpty
                ? null
                : _descriptionController.text.trim(),
            permissionIds: _selectedPermissionIds.toList(),
            isActive: _isActive,
            createdAt: now,
          );
          final sessionProvider =
              Provider.of<SessionProvider>(context, listen: false);
          final currentUser = sessionProvider.currentUser;
          await UserManagementService.createRole(newRole,
              userId: currentUser?.id);
        } else {
          // Update existing role
          final updatedRole = widget.role!.copyWith(
            name: _nameController.text.trim(),
            description: _descriptionController.text.trim().isEmpty
                ? null
                : _descriptionController.text.trim(),
            permissionIds: _selectedPermissionIds.toList(),
            isActive: _isActive,
            updatedAt: now,
          );
          final sessionProvider =
              Provider.of<SessionProvider>(context, listen: false);
          final currentUser = sessionProvider.currentUser;
          await UserManagementService.updateRole(updatedRole,
              userId: currentUser?.id);
        }
        widget.onSaved();
      } catch (e) {
        if (mounted) {
          ErrorDialog.show(
            context: context,
            title: 'Error',
            message: 'Failed to save role: $e',
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CustomDialog(
      title: widget.role == null ? 'Add Role' : 'Edit Role',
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
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter role name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),

              // Description
              TextFormField(
                controller: _descriptionController,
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
                maxLines: 3,
              ),
              const SizedBox(height: 10),

              // Permissions
              Text(
                'Permissions',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Theme.of(context).textTheme.bodyLarge?.color,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                constraints: const BoxConstraints(maxHeight: 300),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.transparent),
                  borderRadius: BorderRadius.circular(2),
                ),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: widget.permissions.length,
                  itemBuilder: (context, index) {
                    final permission = widget.permissions[index];
                    final isSelected =
                        _selectedPermissionIds.contains(permission.id);
                    return CheckboxListTile(
                      title: Text(permission.name),
                      subtitle: permission.description != null
                          ? Text(permission.description!,
                              style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.color))
                          : null,
                      value: isSelected,
                      onChanged: (value) {
                        setState(() {
                          if (value == true) {
                            _selectedPermissionIds.add(permission.id);
                          } else {
                            _selectedPermissionIds.remove(permission.id);
                          }
                        });
                      },
                      controlAffinity: ListTileControlAffinity.leading,
                    );
                  },
                ),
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
