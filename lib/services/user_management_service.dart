import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import '../models/user.dart';
import '../models/role.dart';
import '../models/permission.dart';
import 'settings_service.dart';
import 'activity_log_service.dart';
import '../server/database_file_service.dart';

class UserManagementService {
  // In-memory storage
  static List<User> _users = [];
  static List<Role> _roles = [];
  static List<Permission> _permissions = [];

  // Route permissions: Map<route, Map<roleId, Set<permissionType>>>
  // permissionType: 'view', 'add', 'edit', 'delete', 'pdf', 'download'
  static final Map<String, Map<String, Set<String>>> _routePermissions = {};

  static bool _initialized = false;
  static const String _usersFileName = 'users.json';
  static const String _rolesFileName = 'roles.json';
  static const String _permissionsFileName = 'permissions.json';
  static const List<String> _actionTypes = [
    'view',
    'add',
    'edit',
    'delete',
    'pdf',
    'download',
    'view_categories',
    'view_accounts',
  ];

  static Future<Set<String>> _loadSidebarRoutes() async {
    try {
      // Read from assets (works on all platforms)
      // This file is in lib/data/, not lib/database/, so use rootBundle directly
      final contents = await rootBundle.loadString('lib/data/sider_meni.json');
      final jsonData = json.decode(contents) as Map<String, dynamic>;
      final routes = <String>{};

      void walk(dynamic node) {
        if (node is Map<String, dynamic>) {
          final r = node['route'];
          if (r is String && r.isNotEmpty) routes.add(r);
          final children = node['children'];
          if (children is List) {
            for (final c in children) {
              walk(c);
            }
          }
        } else if (node is List) {
          for (final c in node) {
            walk(c);
          }
        }
      }

      walk(jsonData['sidebarMenu']);
      return routes;
    } catch (_) {
      return {};
    }
  }

  static Map<String, Map<String, bool>> _buildFullRoutePermissionsForAdmin(
    Set<String> routes,
  ) {
    final rp = <String, Map<String, bool>>{};
    for (final route in routes) {
      final supportsPdf = routeSupportsPdfDownload(route);
      final supportsViewCategories = routeSupportsViewCategories(route);
      final supportsViewAccounts = routeSupportsViewAccounts(route);
      rp[route] = {
        for (final a in _actionTypes)
          a: a == 'pdf' || a == 'download' ? supportsPdf : true,
      };
      rp[route]!['view_categories'] = supportsViewCategories;
      rp[route]!['view_accounts'] = supportsViewAccounts;
    }
    return rp;
  }

  // Load users from file using central DatabaseFileService
  static Future<List<User>> _loadUsersFromFile() async {
    return DatabaseFileService.loadJsonArray<User>(
      _usersFileName,
      (json) => User.fromJson(json),
    );
  }

  // Load roles from file using central DatabaseFileService
  static Future<List<Role>> _loadRolesFromFile() async {
    return DatabaseFileService.loadJsonArray<Role>(
      _rolesFileName,
      (json) => Role.fromJson(json),
    );
  }

  // Load permissions from file using central DatabaseFileService
  static Future<List<Permission>> _loadPermissionsFromFile() async {
    return DatabaseFileService.loadJsonArray<Permission>(
      _permissionsFileName,
      (json) => Permission.fromJson(json),
    );
  }

  // Save users to file using central DatabaseFileService
  static Future<void> _saveUsersToFile() async {
    await DatabaseFileService.saveJsonArray<User>(
      _usersFileName,
      _users,
      (user) => user.toJson(),
    );
  }

  // Save roles to file using central DatabaseFileService
  static Future<void> _saveRolesToFile() async {
    await DatabaseFileService.saveJsonArray<Role>(
      _rolesFileName,
      _roles,
      (role) => role.toJson(),
    );
  }

  // Save permissions to file using central DatabaseFileService
  static Future<void> _savePermissionsToFile() async {
    await DatabaseFileService.saveJsonArray<Permission>(
      _permissionsFileName,
      _permissions,
      (permission) => permission.toJson(),
    );
  }

  // Initialize with default data or load from files
  static Future<void> initialize() async {
    if (_initialized) return;

    // Try to load from files first
    final loadedUsers = await _loadUsersFromFile();
    final loadedRoles = await _loadRolesFromFile();
    final loadedPermissions = await _loadPermissionsFromFile();

    if (loadedUsers.isNotEmpty ||
        loadedRoles.isNotEmpty ||
        loadedPermissions.isNotEmpty) {
      // Use loaded data
      _users = loadedUsers;
      _roles = loadedRoles;
      _permissions = loadedPermissions;
    } else {
      // Initialize with default data
      final defaultPermissions = [
        Permission(
          id: 'perm_dashboard',
          name: 'View Dashboard',
          route: '/dashboard',
          description: 'Access to dashboard',
          createdAt: DateTime.now(),
        ),
        Permission(
          id: 'perm_sales_pos',
          name: 'POS Billing',
          route: '/sales/pos',
          description: 'Access to POS billing',
          createdAt: DateTime.now(),
        ),
        Permission(
          id: 'perm_sales_invoice',
          name: 'Sales Invoice',
          route: '/sales/invoice',
          description: 'Access to sales invoice',
          createdAt: DateTime.now(),
        ),
        Permission(
          id: 'perm_users',
          name: 'Manage Users',
          route: '/users/list',
          description: 'Access to user management',
          createdAt: DateTime.now(),
        ),
        Permission(
          id: 'perm_roles',
          name: 'Manage Roles',
          route: '/users/roles',
          description: 'Access to role management',
          createdAt: DateTime.now(),
        ),
        Permission(
          id: 'perm_permissions',
          name: 'Manage Permissions',
          route: '/users/permissions',
          description: 'Access to permission management',
          createdAt: DateTime.now(),
        ),
        Permission(
          id: 'perm_inventory',
          name: 'Manage Inventory',
          route: '/inventory/products',
          description: 'Access to inventory',
          createdAt: DateTime.now(),
        ),
        Permission(
          id: 'perm_accounts',
          name: 'Manage Accounts',
          route: '/accounts/list',
          description: 'Access to accounts',
          createdAt: DateTime.now(),
        ),
      ];

      _permissions = defaultPermissions;

      // Initialize default admin role with all permissions
      final adminRole = Role(
        id: 'role_admin',
        name: 'Administrator',
        description: 'Full system access',
        permissionIds: defaultPermissions.map((p) => p.id).toList(),
        createdAt: DateTime.now(),
      );

      _roles = [adminRole];

      // Initialize default admin user
      final adminUser = User(
        id: 'user_admin',
        username: 'admin',
        email: 'admin@pos.com',
        password: 'admin123', // In production, this should be hashed
        fullName: 'System Administrator',
        roleId: adminRole.id,
        createdAt: DateTime.now(),
      );

      _users = [adminUser];

      // Save default data to files
      await _saveUsersToFile();
      await _saveRolesToFile();
      await _savePermissionsToFile();
    }

    // Load permissions from settings
    await loadPermissionsFromSettings();

    // Initialize/migrate role-based per-route permissions
    final routes = await _loadSidebarRoutes();
    if (routes.isNotEmpty) {
      final idx = _roles.indexWhere((r) => r.id == 'role_admin');
      if (idx != -1) {
        final admin = _roles[idx];
        if (admin.routePermissions.isEmpty) {
          // First-time: set all permissions for admin role
          _roles[idx] = admin.copyWith(
            routePermissions: _buildFullRoutePermissionsForAdmin(routes),
            updatedAt: DateTime.now(),
          );
          await _saveRolesToFile();
        }
      }

      // Migration: if settings routePermissions exists but roles lack it, apply
      // those settings as booleans on each role.
      for (var i = 0; i < _roles.length; i++) {
        final role = _roles[i];
        if (role.routePermissions.isNotEmpty) continue;
        final rp = <String, Map<String, bool>>{};
        for (final route in routes) {
          final set = _routePermissions[route]?[role.id];
          if (set == null) continue;
          rp[route] = {
            for (final a in _actionTypes) a: set.contains(a),
          };
        }
        if (rp.isNotEmpty) {
          _roles[i] = role.copyWith(
            routePermissions: rp,
            updatedAt: DateTime.now(),
          );
        }
      }

      // Ensure all roles have all sidebar routes and all known keys (new permissions).
      for (var i = 0; i < _roles.length; i++) {
        final role = _roles[i];
        if (role.routePermissions.isEmpty) continue;
        bool changed = false;
        final next = <String, Map<String, bool>>{};

        for (final route in routes) {
          final isAdmin = role.id == 'role_admin';
          final existing = role.routePermissions[route];
          final m = existing != null
              ? Map<String, bool>.from(existing)
              : <String, bool>{};

          // If route didn't exist for this role, add it with defaults.
          if (existing == null) {
            changed = true;
            for (final a in _actionTypes) {
              if (a == 'pdf' || a == 'download') {
                m[a] = isAdmin ? routeSupportsPdfDownload(route) : false;
              } else if (a == 'view_categories') {
                m[a] = isAdmin ? routeSupportsViewCategories(route) : false;
              } else if (a == 'view_accounts') {
                m[a] = isAdmin ? routeSupportsViewAccounts(route) : false;
              } else {
                m[a] = isAdmin; // admin true, others false
              }
            }
          }

          // Ensure all keys exist
          for (final a in _actionTypes) {
            if (m.containsKey(a)) continue;
            changed = true;
            if (a == 'pdf' || a == 'download') {
              m[a] = isAdmin ? routeSupportsPdfDownload(route) : false;
            } else if (a == 'view_categories') {
              m[a] = isAdmin ? routeSupportsViewCategories(route) : false;
            } else if (a == 'view_accounts') {
              m[a] = isAdmin ? routeSupportsViewAccounts(route) : false;
            } else {
              m[a] = false;
            }
          }

          next[route] = m;
        }

        if (changed) {
          // Keep any routes that aren't in sidebar as-is
          role.routePermissions.forEach((k, v) {
            if (!next.containsKey(k)) next[k] = v;
          });
          _roles[i] = role.copyWith(
            routePermissions: next,
            updatedAt: DateTime.now(),
          );
        }
      }
      await _saveRolesToFile();
    }

    _initialized = true;
  }

  // Synchronous initialize for backward compatibility (loads from memory if already initialized)
  static void initializeSync() {
    // This is a no-op if already initialized, otherwise data won't be available
    // Callers should use initialize() instead
  }

  static bool isInitialized() {
    return _initialized;
  }

  // Refresh data from files (reloads from files even if already initialized)
  static Future<void> refreshFromFiles() async {
    final loadedUsers = await _loadUsersFromFile();
    final loadedRoles = await _loadRolesFromFile();
    final loadedPermissions = await _loadPermissionsFromFile();

    _users = loadedUsers;
    _roles = loadedRoles;
    _permissions = loadedPermissions;

    // Reload route permissions from settings
    await loadPermissionsFromSettings();

    // Ensure initialized flag is set
    if (!_initialized) {
      _initialized = true;
    }
  }

  static void clearData() {
    _users.clear();
    _roles.clear();
    _permissions.clear();
    _routePermissions.clear();
    _initialized = false;
  }

  // User CRUD
  static List<User> getUsers() {
    if (!_initialized) {
      initializeSync();
    }
    return List.unmodifiable(_users);
  }

  static User? getUserById(String id) {
    if (!_initialized) {
      initializeSync();
    }
    try {
      return _users.firstWhere((u) => u.id == id);
    } catch (e) {
      return null;
    }
  }

  static User? getUserByUsername(String username) {
    if (!_initialized) {
      initializeSync();
    }
    try {
      return _users.firstWhere((u) => u.username == username);
    } catch (e) {
      return null;
    }
  }

  static Future<User> createUser(User user, {String? userId}) async {
    await initialize();
    _users.add(user);
    await _saveUsersToFile();

    // Log activity
    if (userId != null) {
      final currentUser = getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Users & Access Control',
        action: 'Created',
        entityType: 'User',
        entityId: user.id,
        entityName: user.fullName ?? user.username,
        details: 'Created user: ${user.username}',
      );
    }

    return user;
  }

  static Future<User> updateUser(User user, {String? userId}) async {
    await initialize();
    final index = _users.indexWhere((u) => u.id == user.id);
    if (index != -1) {
      final oldUser = _users[index];
      _users[index] = user.copyWith(updatedAt: DateTime.now());
      await _saveUsersToFile();

      // Log activity
      if (userId != null) {
        final currentUser = getUserById(userId);
        final changes = <String, dynamic>{};
        if (oldUser.username != user.username) {
          changes['username'] = '${oldUser.username} → ${user.username}';
        }
        if (oldUser.email != user.email) {
          changes['email'] = '${oldUser.email} → ${user.email}';
        }
        if (oldUser.fullName != user.fullName) {
          changes['fullName'] =
              '${oldUser.fullName ?? 'N/A'} → ${user.fullName ?? 'N/A'}';
        }
        if (oldUser.roleId != user.roleId) {
          changes['roleId'] =
              '${oldUser.roleId ?? 'N/A'} → ${user.roleId ?? 'N/A'}';
        }
        if (oldUser.isActive != user.isActive) {
          changes['isActive'] = '${oldUser.isActive} → ${user.isActive}';
        }

        await ActivityLogService.log(
          userId: userId,
          userName: currentUser?.fullName ?? currentUser?.username,
          module: 'Users & Access Control',
          action: 'Updated',
          entityType: 'User',
          entityId: user.id,
          entityName: user.fullName ?? user.username,
          details: 'Updated user: ${user.username}',
          changes: changes.isNotEmpty ? changes : null,
        );
      }

      return _users[index];
    }
    throw Exception('User not found');
  }

  static Future<void> deleteUser(String id, {String? userId}) async {
    await initialize();
    final user = getUserById(id);
    _users.removeWhere((u) => u.id == id);
    await _saveUsersToFile();

    // Log activity
    if (userId != null && user != null) {
      final currentUser = getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Users & Access Control',
        action: 'Deleted',
        entityType: 'User',
        entityId: id,
        entityName: user.fullName ?? user.username,
        details: 'Deleted user: ${user.username}',
      );
    }
  }

  // Role CRUD
  static List<Role> getRoles() {
    if (!_initialized) {
      initializeSync();
    }
    return List.unmodifiable(_roles);
  }

  static Role? getRoleById(String id) {
    if (!_initialized) {
      initializeSync();
    }
    try {
      return _roles.firstWhere((r) => r.id == id);
    } catch (e) {
      return null;
    }
  }

  static Future<Role> createRole(Role role, {String? userId}) async {
    await initialize();
    _roles.add(role);
    await _saveRolesToFile();

    // Log activity
    if (userId != null) {
      final currentUser = getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Users & Access Control',
        action: 'Created',
        entityType: 'Role',
        entityId: role.id,
        entityName: role.name,
        details: 'Created role: ${role.name}',
      );
    }

    return role;
  }

  static Future<Role> updateRole(Role role, {String? userId}) async {
    await initialize();
    final index = _roles.indexWhere((r) => r.id == role.id);
    if (index != -1) {
      final oldRole = _roles[index];
      _roles[index] = role.copyWith(updatedAt: DateTime.now());
      await _saveRolesToFile();

      // Log activity
      if (userId != null) {
        final currentUser = getUserById(userId);
        final changes = <String, dynamic>{};
        if (oldRole.name != role.name) {
          changes['name'] = '${oldRole.name} → ${role.name}';
        }
        if (oldRole.description != role.description) {
          changes['description'] =
              '${oldRole.description ?? 'N/A'} → ${role.description ?? 'N/A'}';
        }

        await ActivityLogService.log(
          userId: userId,
          userName: currentUser?.fullName ?? currentUser?.username,
          module: 'Users & Access Control',
          action: 'Updated',
          entityType: 'Role',
          entityId: role.id,
          entityName: role.name,
          details: 'Updated role: ${role.name}',
          changes: changes.isNotEmpty ? changes : null,
        );
      }

      return _roles[index];
    }
    throw Exception('Role not found');
  }

  static Future<void> deleteRole(String id, {String? userId}) async {
    await initialize();
    final role = getRoleById(id);
    _roles.removeWhere((r) => r.id == id);
    // Also remove from route permissions
    _routePermissions.forEach((route, rolePermissions) {
      rolePermissions.remove(id);
    });
    await _saveRolesToFile();
    await savePermissionsToSettings();

    // Log activity
    if (userId != null && role != null) {
      final currentUser = getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Users & Access Control',
        action: 'Deleted',
        entityType: 'Role',
        entityId: id,
        entityName: role.name,
        details: 'Deleted role: ${role.name}',
      );
    }
  }

  // Permission CRUD
  static List<Permission> getPermissions() {
    if (!_initialized) {
      initializeSync();
    }
    return List.unmodifiable(_permissions);
  }

  static Permission? getPermissionById(String id) {
    if (!_initialized) {
      initializeSync();
    }
    try {
      return _permissions.firstWhere((p) => p.id == id);
    } catch (e) {
      return null;
    }
  }

  static Permission? getPermissionByRoute(String route) {
    if (!_initialized) {
      initializeSync();
    }
    try {
      return _permissions.firstWhere((p) => p.route == route);
    } catch (e) {
      return null;
    }
  }

  static Future<Permission> createPermission(Permission permission,
      {String? userId}) async {
    await initialize();
    _permissions.add(permission);
    await _savePermissionsToFile();

    // Log activity
    if (userId != null) {
      final currentUser = getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Users & Access Control',
        action: 'Created',
        entityType: 'Permission',
        entityId: permission.id,
        entityName: permission.name,
        details: 'Created permission: ${permission.name}',
      );
    }

    return permission;
  }

  static Future<Permission> updatePermission(Permission permission,
      {String? userId}) async {
    await initialize();
    final index = _permissions.indexWhere((p) => p.id == permission.id);
    if (index != -1) {
      final oldPermission = _permissions[index];
      _permissions[index] = permission.copyWith(updatedAt: DateTime.now());
      await _savePermissionsToFile();

      // Log activity
      if (userId != null) {
        final currentUser = getUserById(userId);
        final changes = <String, dynamic>{};
        if (oldPermission.name != permission.name) {
          changes['name'] = '${oldPermission.name} → ${permission.name}';
        }
        if (oldPermission.route != permission.route) {
          changes['route'] = '${oldPermission.route} → ${permission.route}';
        }

        await ActivityLogService.log(
          userId: userId,
          userName: currentUser?.fullName ?? currentUser?.username,
          module: 'Users & Access Control',
          action: 'Updated',
          entityType: 'Permission',
          entityId: permission.id,
          entityName: permission.name,
          details: 'Updated permission: ${permission.name}',
          changes: changes.isNotEmpty ? changes : null,
        );
      }

      return _permissions[index];
    }
    throw Exception('Permission not found');
  }

  static Future<void> deletePermission(String id, {String? userId}) async {
    await initialize();
    final permission = getPermissionById(id);
    _permissions.removeWhere((p) => p.id == id);
    await _savePermissionsToFile();

    // Log activity
    if (userId != null && permission != null) {
      final currentUser = getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Users & Access Control',
        action: 'Deleted',
        entityType: 'Permission',
        entityId: id,
        entityName: permission.name,
        details: 'Deleted permission: ${permission.name}',
      );
    }
  }

  // Route Permissions Management (for permissions matrix)
  // permissionTypes: 'view', 'add', 'edit', 'delete', 'pdf', 'download'
  static Map<String, Set<String>> getRoutePermissions(String route) {
    if (!_initialized) {
      initializeSync();
    }
    return Map.from(_routePermissions[route] ?? {});
  }

  static Set<String> getRoutePermissionsForRole(String route, String roleId) {
    if (!_initialized) {
      initializeSync();
    }
    final role = getRoleById(roleId);
    final rp = role?.routePermissions[route];
    if (rp != null && rp.isNotEmpty) {
      return rp.entries.where((e) => e.value == true).map((e) => e.key).toSet();
    }
    return Set.from(_routePermissions[route]?[roleId] ?? {});
  }

  static void setRoutePermissionsForRole(
      String route, String roleId, Set<String> permissionTypes) {
    if (!_initialized) {
      initializeSync();
    }
    _routePermissions.putIfAbsent(route, () => {});
    _routePermissions[route]![roleId] = permissionTypes;

    final idx = _roles.indexWhere((r) => r.id == roleId);
    if (idx != -1) {
      final role = _roles[idx];
      final current =
          Map<String, Map<String, bool>>.from(role.routePermissions);
      current.putIfAbsent(route, () => {});
      current[route] = {
        for (final a in _actionTypes) a: permissionTypes.contains(a),
      };
      _roles[idx] = role.copyWith(
        routePermissions: current,
        updatedAt: DateTime.now(),
      );
    }
  }

  static void updateRoutePermissionsForRole(
      String route, String roleId, Set<String> permissionTypes) {
    if (!_initialized) {
      initializeSync();
    }
    setRoutePermissionsForRole(route, roleId, permissionTypes);
  }

  static void clearRoutePermissions(String route) {
    if (!_initialized) {
      initializeSync();
    }
    _routePermissions.remove(route);
  }

  // Get all routes that have permissions configured
  static Set<String> getAllConfiguredRoutes() {
    if (!_initialized) {
      initializeSync();
    }
    return _routePermissions.keys.toSet();
  }

  // Get roles that have permissions for a route
  static List<String> getRolesWithPermissionsForRoute(String route) {
    if (!_initialized) {
      initializeSync();
    }
    return (_routePermissions[route]?.keys.toList() ?? []);
  }

  // Permission checking
  static bool _hasLegacyRoutePermission(User user, String route) {
    if (!_initialized) {
      initializeSync();
    }

    // Admin always has access
    if (user.roleId != null) {
      final role = getRoleById(user.roleId!);
      if (role?.name == 'Administrator') {
        return true;
      }
    }

    // Check user's role permissions
    if (user.roleId != null) {
      final role = getRoleById(user.roleId!);
      if (role != null) {
        final permission = getPermissionByRoute(route);
        if (permission != null) {
          return role.permissionIds.contains(permission.id);
        }
      }
    }

    return false;
  }

  static bool hasPermission(User user, String route) {
    // Unified behavior: use routePermissions matrix if present, otherwise
    // fall back to legacy permissionIds-based routing.
    if (!_initialized) {
      initializeSync();
    }

    // Admin always has access
    if (user.roleId != null) {
      final role = getRoleById(user.roleId!);
      if (role?.name == 'Administrator') {
        return true;
      }
    }

    final routeMap = _routePermissions[route];
    if (routeMap != null &&
        user.roleId != null &&
        routeMap.containsKey(user.roleId!)) {
      return routeMap[user.roleId!]!.contains('view');
    }

    return _hasLegacyRoutePermission(user, route);
  }

  static List<Permission> getUserPermissions(User user) {
    if (!_initialized) {
      initializeSync();
    }
    if (user.roleId != null) {
      final role = getRoleById(user.roleId!);
      if (role != null) {
        return _permissions
            .where((p) => role.permissionIds.contains(p.id))
            .toList();
      }
    }
    return [];
  }

  static bool hasRoutePermissionType(User? user, String route, String type) {
    if (user == null) return false;
    if (!_initialized) {
      initializeSync();
    }

    // print('role: ${user.roleId}');

    if (user.roleId == null) return false;

    // Preferred: role-based boolean flags stored in roles.json
    final role = getRoleById(user.roleId!);
    final roleRoute = role?.routePermissions[route];
    if (roleRoute != null && roleRoute.isNotEmpty) {
      // If route is configured in role, missing keys should be treated as false
      // (prevents accidental access via fallbacks).
      return roleRoute[type] == true;
    }

    // If the route is explicitly configured in the matrix for this role,
    // obey it strictly.
    final routeMap = _routePermissions[route];
    if (routeMap != null && routeMap.containsKey(user.roleId!)) {
      return routeMap[user.roleId!]!.contains(type);
    }

    // Fallback behavior:
    // - For 'view' only, keep backwards compatibility with legacy route permission
    // - For action permissions (add/edit/delete/pdf/download/etc.), default to false
    if (type == 'view') {
      return _hasLegacyRoutePermission(user, route);
    }
    return false;
  }

  static bool routeSupportsPdfDownload(String route) {
    // PDF/Download actions are applicable to Sales & Billing list screens and Transaction screens.
    return route.startsWith('/sales/') ||
        route.startsWith('/accounts/transactions/');
  }

  static bool routeSupportsViewCategories(String route) {
    // Only Account Groups list has "View Categories" action
    return route.split('?').first == '/accounts/groups';
  }

  static bool routeSupportsViewAccounts(String route) {
    // Account Groups and Account Categories lists have "View Accounts" action
    final base = route.split('?').first;
    return base == '/accounts/groups' || base == '/accounts/categories';
  }

  // Load permissions from settings (async)
  static Future<void> loadPermissionsFromSettings() async {
    try {
      final settings = await SettingsService.loadSettings();
      _routePermissions.clear();

      // Convert from Map<String, Map<String, List<String>>> to Map<String, Map<String, Set<String>>>
      settings.routePermissions.forEach((route, rolePerms) {
        final roleMap = <String, Set<String>>{};
        rolePerms.forEach((roleId, permList) {
          roleMap[roleId] = Set.from(permList);
        });
        _routePermissions[route] = roleMap;
      });
    } catch (e) {
      // Ignore errors, use default empty permissions
    }
  }

  // Save permissions to settings (async)
  static Future<void> savePermissionsToSettings() async {
    try {
      final settings = await SettingsService.loadSettings();

      // Convert from Map<String, Map<String, Set<String>>> to Map<String, Map<String, List<String>>>
      final permissionsMap = <String, Map<String, List<String>>>{};
      _routePermissions.forEach((route, rolePerms) {
        final roleMap = <String, List<String>>{};
        rolePerms.forEach((roleId, permSet) {
          roleMap[roleId] = permSet.toList();
        });
        permissionsMap[route] = roleMap;
      });

      final updatedSettings =
          settings.copyWith(routePermissions: permissionsMap);
      await SettingsService.saveSettings(updatedSettings);
    } catch (e) {
      // Log error but don't throw
    }
  }

  // Update route permissions and save to settings
  static Future<void> updateRoutePermissionsForRoleAndSave(
      String route, String roleId, Set<String> permissionTypes,
      {String? userId}) async {
    await initialize();
    final oldPermissions = getRoutePermissionsForRole(route, roleId);
    updateRoutePermissionsForRole(route, roleId, permissionTypes);
    await _saveRolesToFile();
    await savePermissionsToSettings(); // keep legacy settings in sync

    // Log activity
    if (userId != null) {
      final currentUser = getUserById(userId);
      final role = getRoleById(roleId);
      final permission = getPermissionByRoute(route);
      final changes = <String, dynamic>{};
      changes['oldPermissions'] =
          oldPermissions.isEmpty ? 'None' : oldPermissions.join(', ');
      changes['newPermissions'] =
          permissionTypes.isEmpty ? 'None' : permissionTypes.join(', ');

      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Users & Access Control',
        action: 'Updated',
        entityType: 'Permission',
        entityId: permission?.id ?? route,
        entityName: permission?.name ?? route,
        details:
            'Updated permissions for route "$route" (Role: ${role?.name ?? roleId})',
        changes: changes,
      );
    }
  }

  // Clear route permissions and save to settings
  static Future<void> clearRoutePermissionsAndSave(String route,
      {String? userId}) async {
    await initialize();
    final permission = getPermissionByRoute(route);
    clearRoutePermissions(route);
    await savePermissionsToSettings();

    // Also clear from roles (role-based flags)
    for (var i = 0; i < _roles.length; i++) {
      final role = _roles[i];
      if (role.routePermissions.containsKey(route)) {
        final next = Map<String, Map<String, bool>>.from(role.routePermissions);
        next.remove(route);
        _roles[i] = role.copyWith(
          routePermissions: next,
          updatedAt: DateTime.now(),
        );
      }
    }
    await _saveRolesToFile();

    // Log activity
    if (userId != null) {
      final currentUser = getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Users & Access Control',
        action: 'Cleared',
        entityType: 'Permission',
        entityId: permission?.id ?? route,
        entityName: permission?.name ?? route,
        details: 'Cleared all permissions for route "$route"',
      );
    }
  }
}
