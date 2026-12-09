import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/user_management_service.dart';
import '../../models/user.dart';
import '../../models/role.dart';
import '../../widgets/custom_dialog.dart';
import '../../providers/session_provider.dart';
import 'package:point_of_sale/theme/ace.dart';

class UsersListScreen extends StatefulWidget {
  const UsersListScreen({super.key});

  @override
  State<UsersListScreen> createState() => _UsersListScreenState();
}

class _UsersListScreenState extends State<UsersListScreen> {
  List<User> _users = [];
  List<Role> _roles = [];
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
          _users = UserManagementService.getUsers();
          _roles = UserManagementService.getRoles();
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

  List<User> get _filteredUsers {
    if (_searchQuery.isEmpty) return _users;
    final query = _searchQuery.toLowerCase();
    return _users.where((user) {
      return user.username.toLowerCase().contains(query) ||
          user.email.toLowerCase().contains(query) ||
          (user.fullName?.toLowerCase().contains(query) ?? false);
    }).toList();
  }

  String _getRoleName(String? roleId) {
    if (roleId == null) return '-';
    final role = _roles.firstWhere((r) => r.id == roleId,
        orElse: () => Role(id: '', name: '-', createdAt: DateTime.now()));
    return role.name;
  }

  Future<void> _showUserForm({User? user}) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _UserFormDialog(
        user: user,
        roles: _roles,
        onSaved: () {
          Navigator.of(dialogContext).pop();
          _loadData();
        },
      ),
    );
  }

  Future<void> _deleteUser(User user) async {
    final confirm = await ConfirmationDialog.show(
      context: context,
      title: 'Delete User',
      message: 'Are you sure you want to delete user "${user.username}"?',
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
        await UserManagementService.deleteUser(user.id,
            userId: currentUser?.id);
        _loadData();
        if (mounted) {
          SuccessDialog.show(
            context: context,
            title: 'Success',
            message: 'User deleted successfully.',
          );
        }
      } catch (e) {
        if (mounted) {
          ErrorDialog.show(
            context: context,
            title: 'Error',
            message: 'Failed to delete user: $e',
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentUser = Provider.of<SessionProvider>(context).currentUser;
    const route = '/users/list';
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
                'Users',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: theme.textTheme.headlineMedium?.color,
                ),
              ),
              if (canAdd)
                ElevatedButton.icon(
                  onPressed: () => _showUserForm(),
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
                hintText: 'Search users...',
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
                : _filteredUsers.isEmpty
                    ? Center(
                        child: Text(
                          'No users found',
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
                                  label: Text('Username',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14))),
                              DataColumn(
                                  label: Text('Full Name',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14))),
                              DataColumn(
                                  label: Text('Email',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14))),
                              DataColumn(
                                  label: Text('Role',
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
                            rows: _filteredUsers.map((user) {
                              return DataRow(
                                cells: [
                                  DataCell(Text(user.username,
                                      style: const TextStyle(fontSize: 14))),
                                  DataCell(Text(user.fullName ?? '-',
                                      style: const TextStyle(fontSize: 14))),
                                  DataCell(Text(user.email,
                                      style: const TextStyle(fontSize: 14))),
                                  DataCell(Text(_getRoleName(user.roleId),
                                      style: const TextStyle(fontSize: 14))),
                                  DataCell(
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: user.isActive
                                            ? Colors.green.shade50
                                            : Colors.red.shade50,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        user.isActive ? 'Active' : 'Inactive',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: user.isActive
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
                                                _showUserForm(user: user),
                                            tooltip: 'Edit',
                                          ),
                                        if (canDelete)
                                          IconButton(
                                            icon: const Icon(Icons.delete,
                                                size: 18, color: Colors.red),
                                            onPressed: () => _deleteUser(user),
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

class _UserFormDialog extends StatefulWidget {
  final User? user;
  final List<Role> roles;
  final VoidCallback onSaved;

  const _UserFormDialog({
    required this.user,
    required this.roles,
    required this.onSaved,
  });

  @override
  State<_UserFormDialog> createState() => _UserFormDialogState();
}

class _UserFormDialogState extends State<_UserFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _usernameController;
  late TextEditingController _emailController;
  late TextEditingController _passwordController;
  late TextEditingController _fullNameController;
  late TextEditingController _phoneController;
  String? _selectedRoleId;
  bool _isActive = true;
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    _usernameController =
        TextEditingController(text: widget.user?.username ?? '');
    _emailController = TextEditingController(text: widget.user?.email ?? '');
    _passwordController = TextEditingController();
    _fullNameController =
        TextEditingController(text: widget.user?.fullName ?? '');
    _phoneController = TextEditingController(text: widget.user?.phone ?? '');
    _selectedRoleId = widget.user?.roleId;
    _isActive = widget.user?.isActive ?? true;
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _fullNameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_formKey.currentState!.validate()) {
      try {
        final now = DateTime.now();
        if (widget.user == null) {
          // Create new user
          final newUser = User(
            id: 'user_${DateTime.now().millisecondsSinceEpoch}',
            username: _usernameController.text.trim(),
            email: _emailController.text.trim(),
            password: _passwordController.text.isEmpty
                ? 'password123'
                : _passwordController.text,
            fullName: _fullNameController.text.trim().isEmpty
                ? null
                : _fullNameController.text.trim(),
            phone: _phoneController.text.trim().isEmpty
                ? null
                : _phoneController.text.trim(),
            roleId: _selectedRoleId,
            isActive: _isActive,
            createdAt: now,
          );
          final sessionProvider =
              Provider.of<SessionProvider>(context, listen: false);
          final currentUser = sessionProvider.currentUser;
          await UserManagementService.createUser(newUser,
              userId: currentUser?.id);
        } else {
          // Update existing user
          final updatedUser = widget.user!.copyWith(
            username: _usernameController.text.trim(),
            email: _emailController.text.trim(),
            password: _passwordController.text.isEmpty
                ? widget.user!.password
                : _passwordController.text,
            fullName: _fullNameController.text.trim().isEmpty
                ? null
                : _fullNameController.text.trim(),
            phone: _phoneController.text.trim().isEmpty
                ? null
                : _phoneController.text.trim(),
            roleId: _selectedRoleId,
            isActive: _isActive,
            updatedAt: now,
          );
          final sessionProvider =
              Provider.of<SessionProvider>(context, listen: false);
          final currentUser = sessionProvider.currentUser;
          await UserManagementService.updateUser(updatedUser,
              userId: currentUser?.id);
        }
        widget.onSaved();
      } catch (e) {
        if (mounted) {
          ErrorDialog.show(
            context: context,
            title: 'Error',
            message: 'Failed to save user: $e',
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CustomDialog(
      title: widget.user == null ? 'Add User' : 'Edit User',
      width: 600,
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Username
              TextFormField(
                controller: _usernameController,
                decoration: InputDecoration(
                  labelText: 'Username *',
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
                enabled: widget.user == null,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter username';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),

              // Email
              TextFormField(
                controller: _emailController,
                decoration: InputDecoration(
                  labelText: 'Email *',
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
                keyboardType: TextInputType.emailAddress,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter email';
                  }
                  if (!value.contains('@')) {
                    return 'Please enter a valid email';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),

              // Password
              TextFormField(
                controller: _passwordController,
                decoration: InputDecoration(
                  labelText: widget.user == null
                      ? 'Password *'
                      : 'Password (leave empty to keep current)',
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
                  suffixIcon: IconButton(
                    icon: Icon(_obscurePassword
                        ? Icons.visibility
                        : Icons.visibility_off),
                    onPressed: () {
                      setState(() {
                        _obscurePassword = !_obscurePassword;
                      });
                    },
                  ),
                ),
                obscureText: _obscurePassword,
                validator: (value) {
                  if (widget.user == null && (value == null || value.isEmpty)) {
                    return 'Please enter password';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),

              // Full Name
              TextFormField(
                controller: _fullNameController,
                decoration: InputDecoration(
                  labelText: 'Full Name',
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
              const SizedBox(height: 10),

              // Phone
              TextFormField(
                controller: _phoneController,
                decoration: InputDecoration(
                  labelText: 'Phone',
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
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 10),

              // Role
              DropdownButtonFormField<String>(
                initialValue: _selectedRoleId,
                decoration: InputDecoration(
                  labelText: 'Role',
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
                items: [
                  const DropdownMenuItem(value: null, child: Text('None')),
                  ...widget.roles.map((role) =>
                      DropdownMenuItem(value: role.id, child: Text(role.name))),
                ],
                onChanged: (value) {
                  setState(() {
                    _selectedRoleId = value;
                  });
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
