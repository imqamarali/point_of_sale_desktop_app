import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../services/user_management_service.dart';
import '../../models/role.dart';
import '../../models/sidebar_menu_item.dart';
import '../../widgets/custom_dialog.dart';
import '../../providers/session_provider.dart';
import '../../providers/navigation_provider.dart';
import 'package:point_of_sale/theme/ace.dart';

class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({super.key});

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen> {
  List<SidebarMenuItem> _menuItems = [];
  List<Role> _roles = [];
  Map<String, String> _routeDescriptions = {};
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

      // Load sidebar menu
      final String jsonString =
          await rootBundle.loadString('lib/data/sider_meni.json');
      final Map<String, dynamic> jsonData = json.decode(jsonString);
      final menuData = SidebarMenuData.fromJson(jsonData);

      // Extract all routes with their titles and descriptions
      final List<SidebarMenuItem> allItems = [];
      final Map<String, String> descriptions = {};

      void extractItems(List<SidebarMenuItem> items,
          {String? parentDescription}) {
        for (var item in items) {
          if (item.route.isNotEmpty) {
            allItems.add(item);
            descriptions[item.route] =
                item.description ?? parentDescription ?? '';
          }
          if (item.children.isNotEmpty) {
            extractItems(item.children,
                parentDescription: item.description ?? parentDescription);
          }
        }
      }

      extractItems(menuData.sidebarMenu);

      if (mounted) {
        setState(() {
          _menuItems = allItems;
          _routeDescriptions = descriptions;
          _roles = UserManagementService.getRoles();
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading menu data: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  List<SidebarMenuItem> get _filteredMenuItems {
    if (_searchQuery.isEmpty) return _menuItems;
    final query = _searchQuery.toLowerCase();
    return _menuItems.where((item) {
      return item.title.toLowerCase().contains(query) ||
          item.route.toLowerCase().contains(query) ||
          (item.description?.toLowerCase().contains(query) ?? false);
    }).toList();
  }

  String _getRolesPermissionsSummary(String route) {
    final roles = UserManagementService.getRoles();
    final List<String> roleNames = [];

    for (var role in roles) {
      final permissions =
          UserManagementService.getRoutePermissionsForRole(route, role.id);
      if (permissions.isNotEmpty) {
        final permList = permissions.toList()..sort();
        roleNames.add('${role.name} (${permList.join(', ')})');
      }
    }

    return roleNames.isEmpty ? '-' : roleNames.join('; ');
  }

  Future<void> _showPermissionsModal(
      String route, String title, String? description) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _PermissionsModalDialog(
        route: route,
        title: title,
        description: description,
        roles: _roles,
        onSaved: () {
          Navigator.of(dialogContext).pop();
          setState(() {}); // Refresh the display
          // Force sidebar/screens to re-check permissions immediately
          final nav = Provider.of<NavigationProvider>(context, listen: false);
          nav.bumpPermissions();
        },
      ),
    );
  }

  Future<void> _clearRoutePermissions(String route, String title) async {
    final confirm = await ConfirmationDialog.show(
      context: context,
      title: 'Clear Permissions',
      message: 'Are you sure you want to clear all permissions for "$title"?',
      confirmText: 'Clear',
      cancelText: 'Cancel',
      isDanger: true,
      icon: Icons.delete_outline,
    );

    if (confirm == true && mounted) {
      try {
        final sessionProvider =
            Provider.of<SessionProvider>(context, listen: false);
        final currentUser = sessionProvider.currentUser;
        await UserManagementService.clearRoutePermissionsAndSave(route,
            userId: currentUser?.id);
        setState(() {}); // Refresh the display
        if (mounted) {
          SuccessDialog.show(
            context: context,
            title: 'Success',
            message: 'Permissions cleared successfully.',
          );
        }
      } catch (e) {
        if (mounted) {
          ErrorDialog.show(
            context: context,
            title: 'Error',
            message: 'Failed to clear permissions: $e',
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentUser = Provider.of<SessionProvider>(context).currentUser;
    const route = '/users/permissions';
    final canEdit = UserManagementService.hasRoutePermissionType(
      currentUser,
      route,
      'edit',
    );
    final canDelete = UserManagementService.hasRoutePermissionType(
      currentUser,
      route,
      'delete',
    );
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
                'Permissions',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: theme.textTheme.headlineSmall?.color,
                ),
              ),
              ElevatedButton.icon(
                onPressed: () {
                  // Refresh permissions - reload data
                  _loadData();
                  setState(() {});
                },
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Refresh'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.primaryColor,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Search Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: theme.cardColor,
              border: Border.all(color: theme.dividerColor),
              borderRadius: BorderRadius.circular(2),
            ),
            child: TextField(
              style: TextStyle(
                  fontSize: 13, color: theme.textTheme.bodyLarge?.color),
              decoration: InputDecoration(
                hintText: 'Search modules...',
                hintStyle: TextStyle(
                    fontSize: 13,
                    color: theme.textTheme.bodyMedium?.color
                        ?.withValues(alpha: 0.6)),
                border: InputBorder.none,
                icon: Icon(Icons.search,
                    size: 18, color: theme.textTheme.bodyMedium?.color),
              ),
              onChanged: (value) {
                setState(() {
                  _searchQuery = value;
                });
              },
            ),
          ),
          const SizedBox(height: 14),

          // Data Table
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(),
                  )
                : _filteredMenuItems.isEmpty
                    ? Center(
                        child: Text(
                          'No modules found',
                          style: TextStyle(
                              fontSize: 13,
                              color: theme.textTheme.bodyMedium?.color),
                        ),
                      )
                    : Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: theme.dividerColor),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.vertical,
                          child: SizedBox(
                            width: double.infinity,
                            child: DataTable(
                              border: Ace.tableBorder(context),
                              columnSpacing: 16,
                              columns: const [
                                DataColumn(
                                    label: Text('Name',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14))),
                                DataColumn(
                                    label: Text('Route',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14))),
                                DataColumn(
                                    label: Text('Roles & Permissions',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14))),
                                DataColumn(
                                    label: Text('Actions',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14))),
                              ],
                              rows: _filteredMenuItems.map((item) {
                                final route = item.route;
                                final description = _routeDescriptions[route] ??
                                    item.description ??
                                    '';
                                final rolesSummary =
                                    _getRolesPermissionsSummary(route);

                                return DataRow(
                                  cells: [
                                    DataCell(Text(item.title,
                                        style: const TextStyle(fontSize: 14))),
                                    DataCell(Text(route,
                                        style: const TextStyle(
                                            fontSize: 14,
                                            fontFamily: 'monospace'))),
                                    DataCell(
                                      Container(
                                        constraints:
                                            const BoxConstraints(maxWidth: 400),
                                        child: Text(
                                          rolesSummary,
                                          style: const TextStyle(fontSize: 14),
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (canEdit)
                                            IconButton(
                                              icon: Icon(Icons.security,
                                                  size: 18,
                                                  color: theme.primaryColor),
                                              padding: EdgeInsets.zero,
                                              constraints:
                                                  const BoxConstraints(),
                                              onPressed: () =>
                                                  _showPermissionsModal(route,
                                                      item.title, description),
                                              tooltip: 'Configure Permissions',
                                            ),
                                          if (canDelete)
                                            IconButton(
                                              icon: const Icon(Icons.delete,
                                                  size: 18, color: Colors.red),
                                              padding: EdgeInsets.zero,
                                              constraints:
                                                  const BoxConstraints(),
                                              onPressed: () =>
                                                  _clearRoutePermissions(
                                                      route, item.title),
                                              tooltip: 'Clear Permissions',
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
          ),
        ],
      ),
    );
  }
}

class _PermissionsModalDialog extends StatefulWidget {
  final String route;
  final String title;
  final String? description;
  final List<Role> roles;
  final VoidCallback onSaved;

  const _PermissionsModalDialog({
    required this.route,
    required this.title,
    this.description,
    required this.roles,
    required this.onSaved,
  });

  @override
  State<_PermissionsModalDialog> createState() =>
      _PermissionsModalDialogState();
}

class _PermissionsModalDialogState extends State<_PermissionsModalDialog> {
  // Map<roleId, Set<permissionType>>
  final Map<String, Set<String>> _rolePermissions = {};

  @override
  void initState() {
    super.initState();
    // Load existing permissions for this route
    for (var role in widget.roles) {
      final permissions = UserManagementService.getRoutePermissionsForRole(
          widget.route, role.id);
      _rolePermissions[role.id] = Set.from(permissions);
    }
  }

  void _togglePermission(String roleId, String permissionType) {
    setState(() {
      _rolePermissions.putIfAbsent(roleId, () => {});
      if (_rolePermissions[roleId]!.contains(permissionType)) {
        _rolePermissions[roleId]!.remove(permissionType);
      } else {
        _rolePermissions[roleId]!.add(permissionType);
      }
    });
  }

  Future<void> _save() async {
    try {
      final sessionProvider =
          Provider.of<SessionProvider>(context, listen: false);
      final currentUser = sessionProvider.currentUser;
      final userId = currentUser?.id;

      // Save permissions for each role
      for (var role in widget.roles) {
        final permissions = _rolePermissions[role.id] ?? <String>{};
        await UserManagementService.updateRoutePermissionsForRoleAndSave(
            widget.route, role.id, permissions,
            userId: userId);
      }
      if (mounted) {
        widget.onSaved();
      }
    } catch (e) {
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Error',
          message: 'Failed to save permissions: $e',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final supportsPdfDownload =
        UserManagementService.routeSupportsPdfDownload(widget.route);
    final supportsViewCategories =
        UserManagementService.routeSupportsViewCategories(widget.route);
    final supportsViewAccounts =
        UserManagementService.routeSupportsViewAccounts(widget.route);
    final disabledHintStyle = TextStyle(
      fontWeight: FontWeight.w600,
      fontSize: 14,
      color: Theme.of(context)
          .textTheme
          .bodyMedium
          ?.color
          ?.withValues(alpha: 0.45),
    );
    return CustomDialog(
      title: 'Configure Permissions: ${widget.title}',
      width: 980,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Route info
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(2),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Route: ${widget.route}',
                  style: const TextStyle(
                      fontSize: 13,
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w500),
                ),
                if (widget.description != null &&
                    widget.description!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    widget.description!,
                    style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).textTheme.bodyMedium?.color),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Permission matrix
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: Theme.of(context).dividerColor),
              borderRadius: BorderRadius.circular(2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Permission types header
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color:
                        Theme.of(context).colorScheme.surfaceContainerHighest,
                    border: Border(
                      bottom: BorderSide(color: Theme.of(context).dividerColor),
                    ),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(
                          width: 200,
                          child: Text('Role',
                              style: TextStyle(
                                  fontWeight: FontWeight.w600, fontSize: 14))),
                      const SizedBox(
                          width: 70,
                          child: Center(
                              child: Text('View',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14)))),
                      const SizedBox(
                          width: 70,
                          child: Center(
                              child: Text('Add',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14)))),
                      const SizedBox(
                          width: 70,
                          child: Center(
                              child: Text('Edit',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14)))),
                      const SizedBox(
                          width: 70,
                          child: Center(
                              child: Text('Delete',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14)))),
                      SizedBox(
                          width: 85,
                          child: Center(
                              child: Text(
                            'PDF',
                            style: supportsPdfDownload
                                ? const TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 14)
                                : disabledHintStyle,
                          ))),
                      SizedBox(
                          width: 90,
                          child: Center(
                              child: Text(
                            'Download',
                            style: supportsPdfDownload
                                ? const TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 14)
                                : disabledHintStyle,
                          ))),
                      SizedBox(
                        width: 130,
                        child: Center(
                          child: Text(
                            'Categories',
                            style: supportsViewCategories
                                ? const TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 14)
                                : disabledHintStyle,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 120,
                        child: Center(
                          child: Text(
                            'Accounts',
                            style: supportsViewAccounts
                                ? const TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 14)
                                : disabledHintStyle,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Roles with checkboxes
                ...widget.roles.map((role) {
                  final permissions = _rolePermissions[role.id] ?? {};
                  return Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 12),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom:
                            BorderSide(color: Theme.of(context).dividerColor),
                      ),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 200,
                          child: Text(role.name,
                              style: const TextStyle(fontSize: 14)),
                        ),
                        SizedBox(
                          width: 70,
                          child: Center(
                            child: Checkbox(
                              value: permissions.contains('view'),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                              onChanged: (value) =>
                                  _togglePermission(role.id, 'view'),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 80,
                          child: Center(
                            child: Checkbox(
                              value: permissions.contains('add'),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                              onChanged: (value) =>
                                  _togglePermission(role.id, 'add'),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 80,
                          child: Center(
                            child: Checkbox(
                              value: permissions.contains('edit'),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                              onChanged: (value) =>
                                  _togglePermission(role.id, 'edit'),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 70,
                          child: Center(
                            child: Checkbox(
                              value: permissions.contains('delete'),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                              onChanged: (value) =>
                                  _togglePermission(role.id, 'delete'),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 60,
                          child: Center(
                            child: Checkbox(
                              value: permissions.contains('pdf'),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                              onChanged: supportsPdfDownload
                                  ? (value) => _togglePermission(role.id, 'pdf')
                                  : null,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 90,
                          child: Center(
                            child: Checkbox(
                              value: permissions.contains('download'),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                              onChanged: supportsPdfDownload
                                  ? (value) =>
                                      _togglePermission(role.id, 'download')
                                  : null,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 130,
                          child: Center(
                            child: Checkbox(
                              value: permissions.contains('view_categories'),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                              onChanged: supportsViewCategories
                                  ? (value) => _togglePermission(
                                      role.id, 'view_categories')
                                  : null,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 120,
                          child: Center(
                            child: Checkbox(
                              value: permissions.contains('view_accounts'),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                              onChanged: supportsViewAccounts
                                  ? (value) => _togglePermission(
                                      role.id, 'view_accounts')
                                  : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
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
