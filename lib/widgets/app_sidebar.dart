import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../models/sidebar_menu_item.dart';
import '../models/user.dart';
import '../providers/navigation_provider.dart';
import '../providers/session_provider.dart';
import '../services/user_management_service.dart';
import '../services/account_management_service.dart';
import '../services/sales_management_service.dart';
import '../services/settings_service.dart';
import '../utils/navigation_helper.dart';
import '../theme/ace.dart';

class AppSidebar extends StatefulWidget {
  final bool isCollapsed;

  const AppSidebar({super.key, this.isCollapsed = false});

  @override
  State<AppSidebar> createState() => _AppSidebarState();
}

class _AppSidebarState extends State<AppSidebar> {
  SidebarMenuData? _menuData;
  final Map<String, bool> _expandedItems =
      {}; // Key format: "parentRoute|itemTitle"
  int _lastResetCounter = 0;

  @override
  void initState() {
    super.initState();
    _initializeServices();
  }

  Future<void> _initializeServices() async {
    // Initialize UserManagementService to ensure permissions are loaded
    await UserManagementService.initialize();
    await _loadMenuData();
  }

  Future<void> _loadMenuData() async {
    try {
      final String jsonString = await rootBundle
          .loadString('packages/point_of_sale/lib/data/sider_meni.json');
      final Map<String, dynamic> jsonData = json.decode(jsonString);
      setState(() {
        _menuData = SidebarMenuData.fromJson(jsonData);
      });
    } catch (e) {
      // Fallback: try direct path
      try {
        final String jsonString =
            await rootBundle.loadString('lib/data/sider_meni.json');
        final Map<String, dynamic> jsonData = json.decode(jsonString);
        setState(() {
          _menuData = SidebarMenuData.fromJson(jsonData);
        });
      } catch (e2) {
        debugPrint('Error loading menu data: $e2');
      }
    }
  }

  Future<void> _refreshAll() async {
    // Reload menu data
    await _loadMenuData();
    // Re-initialize all services
    await UserManagementService.initialize();
    await AccountManagementService.initialize();
    await SalesManagementService.initialize();
    await SettingsService.initializeSystemConfiguration();
  }

  void _toggleExpand(String key, {bool isParentItem = false}) {
    setState(() {
      // If this is a parent item (level 0), close all other parent items first
      if (isParentItem) {
        final currentIsExpanded = _expandedItems[key] ?? false;

        // Get all parent item keys from the menu
        final parentKeys = _menuData?.sidebarMenu
                .where((item) => item.children.isNotEmpty)
                .map((item) => item.route.isNotEmpty ? item.route : item.title)
                .toList() ??
            [];

        // Close all other parent items (only if we're expanding, not collapsing)
        if (!currentIsExpanded) {
          for (final parentKey in parentKeys) {
            if (parentKey != key) {
              _expandedItems[parentKey] = false;
              // Also close all children of this parent
              final parentItem = _menuData?.sidebarMenu.firstWhere(
                (item) =>
                    (item.route.isNotEmpty ? item.route : item.title) ==
                    parentKey,
                orElse: () => SidebarMenuItem(
                  title: '',
                  icon: '',
                  route: '',
                  children: [],
                ),
              );
              if (parentItem != null && parentItem.children.isNotEmpty) {
                for (final child in parentItem.children) {
                  final childKey = '$parentKey|${child.title}';
                  _expandedItems[childKey] = false;
                  // Recursively close nested children
                  _closeChildrenRecursively(child, parentKey);
                }
              }
            }
          }
        }
      }

      // Toggle the current item
      _expandedItems[key] = !(_expandedItems[key] ?? false);
    });
  }

  void _closeChildrenRecursively(SidebarMenuItem item, String parentKey) {
    final itemKey = '$parentKey|${item.title}';
    _expandedItems[itemKey] = false;
    for (final child in item.children) {
      _closeChildrenRecursively(child, itemKey);
    }
  }

  // Filter menu items based on user permissions
  List<SidebarMenuItem> _filterMenuItemsByPermission(
      List<SidebarMenuItem> items, User? user) {
    if (user == null) return [];

    // Ensure UserManagementService is initialized before checking permissions
    if (!UserManagementService.isInitialized()) {
      // Try to initialize synchronously (will use cached data if available)
      UserManagementService.initializeSync();
    }

    return items.where((item) {
      // If item has a route, check permission for that route
      if (item.route.isNotEmpty) {
        final hasPermission = UserManagementService.hasRoutePermissionType(
          user,
          item.route,
          'view',
        );
        if (!hasPermission) {
          // If this item doesn't have permission, check if any children do
          if (item.children.isNotEmpty) {
            final filteredChildren =
                _filterMenuItemsByPermission(item.children, user);
            // Only show parent if it has accessible children
            return filteredChildren.isNotEmpty;
          }
          return false;
        }
      }

      // If item has children, filter them first
      if (item.children.isNotEmpty) {
        final filteredChildren =
            _filterMenuItemsByPermission(item.children, user);

        // If parent has a route, user MUST have permission for parent route to see it
        if (item.route.isNotEmpty) {
          final hasParentPermission =
              UserManagementService.hasRoutePermissionType(
            user,
            item.route,
            'view',
          );
          // Only show parent if user has permission for parent route AND has accessible children
          return hasParentPermission && filteredChildren.isNotEmpty;
        }

        // If parent has no route (just a folder), show it if it has accessible children
        return filteredChildren.isNotEmpty;
      }

      // Items without children and without routes should not appear (shouldn't happen)
      // Items without children but with routes: already checked above
      return true;
    }).map((item) {
      // Create a copy with filtered children
      if (item.children.isNotEmpty) {
        final filteredChildren =
            _filterMenuItemsByPermission(item.children, user);
        return SidebarMenuItem(
          title: item.title,
          icon: item.icon,
          route: item.route,
          description: item.description,
          children: filteredChildren,
        );
      }
      return item;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sidebarWidth = widget.isCollapsed ? 60.0 : 260.0; // Reduced width

    return Consumer2<NavigationProvider, SessionProvider>(
      builder: (context, navProvider, sessionProvider, child) {
        final currentUser = sessionProvider.currentUser;
        // Check if reset counter changed (refresh was clicked)
        if (navProvider.resetCounter != _lastResetCounter) {
          _lastResetCounter = navProvider.resetCounter;
          // Clear all expanded items
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() {
                _expandedItems.clear();
              });
            }
          });
        }

        return Container(
          width: sidebarWidth,
          decoration: BoxDecoration(
            color: Ace.sidebarBg(context),
            border: Border(
              right: BorderSide(color: Ace.border(context), width: 1),
            ),
          ),
          child: Column(
            children: [
              // Logo/Header - ChatGPT style
              // Container(
              //   padding: EdgeInsets.all(widget.isCollapsed ? 12.0 : 16.0),
              //   child: widget.isCollapsed
              //       ? _buildPOSIcon(
              //           size: 40,
              //           theme: theme,
              //         )
              //       : Row(
              //           crossAxisAlignment: CrossAxisAlignment.center,
              //           children: [
              //             _buildPOSIcon(
              //               size: 40,
              //               theme: theme,
              //             ),
              //             const SizedBox(width: 8),
              //             Text(
              //               'POS System',
              //               style: TextStyle(
              //                 fontSize: 16,
              //                 fontWeight: FontWeight.w600,
              //                 color: theme.textTheme.titleLarge?.color,
              //                 letterSpacing: -0.2,
              //               ),
              //             ),
              //           ],
              //         ),
              // ),

              // New Sale Button (exact ChatGPT style)
              if (!widget.isCollapsed &&
                  UserManagementService.hasRoutePermissionType(
                    currentUser,
                    '/sales/pos',
                    'add',
                  ))
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        NavigationHelper.navigateWithLoading(
                            context, '/sales/pos');
                      },
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text(
                        'New Sale',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Ace.green,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(0),
                          side: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                ),

              // Search field (exact ChatGPT style)
              if (!widget.isCollapsed)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  child: SizedBox(
                    height: 32,
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: 'Search...',
                        hintStyle: TextStyle(
                          color: theme.textTheme.bodyMedium?.color
                              ?.withValues(alpha: 0.6),
                          fontSize: 13,
                        ),
                        prefixIcon: Icon(
                          Icons.search,
                          size: 16,
                          color: theme.textTheme.bodyMedium?.color
                              ?.withValues(alpha: 0.6),
                        ),
                        filled: true,
                        fillColor: Ace.panelBg(context),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 8),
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
                          borderSide: BorderSide(color: theme.primaryColor),
                        ),
                      ),
                      style: TextStyle(
                        fontSize: 13,
                        color: theme.textTheme.bodyLarge?.color,
                      ),
                    ),
                  ),
                ),

              const SizedBox(height: 6),
              Divider(height: 1, color: theme.dividerColor),

              // Menu Items from JSON
              Expanded(
                child: _menuData == null
                    ? const Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : currentUser == null
                        ? Center(
                            child: Text(
                              'Please log in',
                              style: TextStyle(
                                  color: theme.textTheme.bodyMedium?.color),
                            ),
                          )
                        : SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: _filterMenuItemsByPermission(
                                      _menuData!.sidebarMenu, currentUser)
                                  .map((item) {
                                final itemKey = item.route.isNotEmpty
                                    ? item.route
                                    : item.title;
                                return _MenuItemWidget(
                                  item: item,
                                  isCollapsed: widget.isCollapsed,
                                  expandedItems: _expandedItems,
                                  onToggleExpand: (key) =>
                                      _toggleExpand(key, isParentItem: true),
                                  onToggleExpandChild: (key) =>
                                      _toggleExpand(key, isParentItem: false),
                                  level: 0,
                                  itemKey: itemKey,
                                  isParentItem: true,
                                  onRefreshAll: _refreshAll,
                                );
                              }).toList(),
                            ),
                          ),
              ),

              // User Profile Section: the logged-in user and their role
              Builder(builder: (context) {
                final displayName =
                    (currentUser?.fullName?.trim().isNotEmpty ?? false)
                        ? currentUser!.fullName!.trim()
                        : (currentUser?.username ?? 'Guest');
                final parts = displayName
                    .split(RegExp(r'\s+'))
                    .where((p) => p.isNotEmpty)
                    .toList();
                final initials = parts.isEmpty
                    ? '?'
                    : (parts.length == 1
                            ? parts.first
                                .substring(0, parts.first.length >= 2 ? 2 : 1)
                            : '${parts.first[0]}${parts.last[0]}')
                        .toUpperCase();
                final roleId = currentUser?.roleId;
                final roleName = currentUser == null
                    ? ''
                    : ((roleId == null
                            ? null
                            : UserManagementService.getRoleById(roleId)
                                ?.name) ??
                        currentUser.username);

                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(color: theme.dividerColor, width: 1),
                    ),
                  ),
                  child: widget.isCollapsed
                      ? Tooltip(
                          message: displayName,
                          child: CircleAvatar(
                            radius: 16,
                            backgroundColor: theme.primaryColor,
                            child: Text(
                              initials,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        )
                      : Row(
                          children: [
                            CircleAvatar(
                              radius: 16,
                              backgroundColor: theme.primaryColor,
                              child: Text(
                                initials,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: theme.textTheme.bodyLarge?.color,
                                    ),
                                  ),
                                  if (roleName.isNotEmpty)
                                    Text(
                                      roleName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color:
                                            theme.textTheme.bodyMedium?.color,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPOSIcon({
    required double size,
    required ThemeData theme,
  }) {
    final isDark = theme.brightness == Brightness.dark;
    return SizedBox(
      width: size,
      height: size,
      child: SvgPicture.asset(
        'assets/images/logo_simple.svg',
        fit: BoxFit.contain,
        colorFilter: isDark
            ? const ColorFilter.mode(Colors.white, BlendMode.srcIn)
            : null,
      ),
    );
  }
}

class _MenuItemWidget extends StatelessWidget {
  final SidebarMenuItem item;
  final bool isCollapsed;
  final Map<String, bool> expandedItems;
  final Function(String) onToggleExpand;
  final Function(String)? onToggleExpandChild;
  final int level;
  final String itemKey;
  final bool isParentItem;
  final VoidCallback? onRefreshAll;

  const _MenuItemWidget({
    required this.item,
    required this.isCollapsed,
    required this.expandedItems,
    required this.onToggleExpand,
    this.onToggleExpandChild,
    this.level = 0,
    required this.itemKey,
    this.isParentItem = false,
    this.onRefreshAll,
  });

  Widget _buildItemIcon(SidebarMenuItem item, BuildContext context) {
    final theme = Theme.of(context);
    // If no icon specified or icon is 'folder', show a small circle
    if (item.icon.isEmpty || item.icon == 'folder' || item.icon == 'default') {
      return Container(
        width: 6,
        height: 6,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: theme.textTheme.bodyLarge?.color,
          shape: BoxShape.circle,
        ),
      );
    }
    // Use appropriate icon with smaller size
    return Icon(
      getIconFromString(item.icon),
      size: 14,
      color: theme.textTheme.bodyLarge?.color,
    );
  }

  bool _isRouteActive(
      String currentRoute, String itemRoute, List<SidebarMenuItem> children) {
    // Only check if item has a route and it matches exactly
    if (itemRoute.isNotEmpty && currentRoute == itemRoute) {
      return true;
    }

    // Check if any child route matches (only if item route is empty or doesn't match)
    for (var child in children) {
      // Only check child routes that are not empty
      if (child.route.isNotEmpty) {
        if (currentRoute == child.route ||
            currentRoute.startsWith('${child.route}/')) {
          return true;
        }
      }
      // Check nested children recursively
      if (_isRouteActive(currentRoute, child.route, child.children)) {
        return true;
      }
    }

    return false;
  }

  // Check if this exact item is selected
  bool _isExactRouteSelected(String currentRoute, String itemRoute) {
    return currentRoute == itemRoute;
  }

  // Check if any child is selected
  bool _hasActiveChild(String currentRoute, List<SidebarMenuItem> children) {
    for (var child in children) {
      // Only check child routes that are not empty
      if (child.route.isNotEmpty) {
        if (currentRoute == child.route ||
            currentRoute.startsWith('${child.route}/')) {
          return true;
        }
      }
      // Check nested children recursively
      if (_hasActiveChild(currentRoute, child.children)) {
        return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final navProvider = Provider.of<NavigationProvider>(context);
    final hasChildren = item.children.isNotEmpty;
    final isExpanded = expandedItems[itemKey] ?? false;
    final currentRoute = navProvider.currentRoute;

    // Check if this exact item is selected (only if it has a route)
    final isSelected = item.route.isNotEmpty &&
        _isExactRouteSelected(currentRoute, item.route);
    // Check if any child is selected
    final hasSelectedChild = _hasActiveChild(currentRoute, item.children);
    // Show border only if this item is selected OR (has selected child AND this is a parent)
    // But only if the item has a route OR has children with routes
    final shouldShowBorder = isSelected || (hasSelectedChild && hasChildren);
    // For background color, use the same logic - only active if route matches or child matches
    final isActive = _isRouteActive(currentRoute, item.route, item.children);

    if (isCollapsed) {
      // If item has children, show popup menu on hover
      if (hasChildren) {
        return _CollapsedMenuItemWithHover(
          item: item,
          itemKey: itemKey,
          theme: theme,
          isActive: isActive,
          onPressed: () {
            final sessionProvider =
                Provider.of<SessionProvider>(context, listen: false);
            final currentUser = sessionProvider.currentUser;

            // Handle special routes
            if (item.route == '/dashboard/close-all-menus') {
              // Close all sidebar menus
              final navProvider =
                  Provider.of<NavigationProvider>(context, listen: false);
              navProvider.resetToDashboard();
              return;
            } else if (item.route == '/dashboard/refresh-all') {
              // Refresh all and redirect to dashboard
              final navProvider =
                  Provider.of<NavigationProvider>(context, listen: false);
              navProvider.resetToDashboard();
              // Trigger a full refresh
              if (onRefreshAll != null) {
                onRefreshAll!();
              }
              return;
            }

            // If item has a route, check permissions before navigating
            if (item.route.isNotEmpty) {
              // Check if user has 'view' permission for this route
              if (currentUser != null &&
                  UserManagementService.hasRoutePermissionType(
                    currentUser,
                    item.route,
                    'view',
                  )) {
                NavigationHelper.navigateWithLoading(context, item.route);
                // If it also has children, expand them after navigation
                if (hasChildren) {
                  // Use a small delay to ensure navigation happens first
                  Future.delayed(const Duration(milliseconds: 100), () {
                    if (!isExpanded) {
                      onToggleExpand(itemKey);
                    }
                  });
                }
              } else {
                // No permission - show message or do nothing
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content:
                        Text('You do not have permission to access this page'),
                    duration: Duration(seconds: 2),
                  ),
                );
              }
            } else if (hasChildren) {
              // If no route but has children, only expand/collapse
              onToggleExpand(itemKey);
            }
          },
        );
      } else {
        // No children - regular icon button
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: IconButton(
            icon: item.icon.isEmpty ||
                    item.icon == 'folder' ||
                    item.icon == 'default'
                ? Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: theme.textTheme.bodyLarge?.color,
                      shape: BoxShape.circle,
                    ),
                  )
                : Icon(
                    getIconFromString(item.icon),
                    size: 18,
                    color: theme.textTheme.bodyLarge?.color,
                  ),
            onPressed: () {
              final sessionProvider =
                  Provider.of<SessionProvider>(context, listen: false);
              final currentUser = sessionProvider.currentUser;

              // Handle special routes
              if (item.route == '/dashboard/close-all-menus') {
                final navProvider =
                    Provider.of<NavigationProvider>(context, listen: false);
                navProvider.resetToDashboard();
                return;
              } else if (item.route == '/dashboard/refresh-all') {
                final navProvider =
                    Provider.of<NavigationProvider>(context, listen: false);
                navProvider.resetToDashboard();
                if (onRefreshAll != null) {
                  onRefreshAll!();
                }
                return;
              }

              // If item has a route, check permissions before navigating
              if (item.route.isNotEmpty) {
                if (currentUser != null &&
                    UserManagementService.hasRoutePermissionType(
                      currentUser,
                      item.route,
                      'view',
                    )) {
                  NavigationHelper.navigateWithLoading(context, item.route);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                          'You do not have permission to access this page'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                }
              }
            },
          ),
        );
      }
    }

    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            color: (isActive || level > 0)
                ? Ace.panelBg(context)
                : Colors.transparent,
            border: Border(
              top: BorderSide(color: Ace.sidebarItemBorder(context)),
              left: BorderSide(
                  color: shouldShowBorder ? Ace.blue : Colors.transparent,
                  width: 3),
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                final sessionProvider =
                    Provider.of<SessionProvider>(context, listen: false);
                final currentUser = sessionProvider.currentUser;

                // Handle special routes
                if (item.route == '/dashboard/close-all-menus') {
                  // Close all sidebar menus
                  final navProvider =
                      Provider.of<NavigationProvider>(context, listen: false);
                  navProvider.resetToDashboard();
                  return;
                } else if (item.route == '/dashboard/refresh-all') {
                  // Refresh all and redirect to dashboard
                  final navProvider =
                      Provider.of<NavigationProvider>(context, listen: false);
                  navProvider.resetToDashboard();
                  // Trigger a full refresh
                  if (onRefreshAll != null) {
                    onRefreshAll!();
                  }
                  return;
                }

                // If item has a route, check permissions before navigating
                if (item.route.isNotEmpty) {
                  // Check if user has 'view' permission for this route
                  if (currentUser != null &&
                      UserManagementService.hasRoutePermissionType(
                        currentUser,
                        item.route,
                        'view',
                      )) {
                    NavigationHelper.navigateWithLoading(context, item.route);
                    // If it also has children, expand them after navigation
                    if (hasChildren) {
                      // Use a small delay to ensure navigation happens first
                      Future.delayed(const Duration(milliseconds: 100), () {
                        if (!isExpanded) {
                          onToggleExpand(itemKey);
                        }
                      });
                    }
                  } else {
                    // No permission - show message or do nothing
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                            'You do not have permission to access this page'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  }
                } else if (hasChildren) {
                  // If no route but has children, only expand/collapse
                  onToggleExpand(itemKey);
                }
              },
              child: Padding(
                padding: EdgeInsets.symmetric(
                    horizontal: 7 + (level * 8), vertical: 9),
                child: Row(
                  children: [
                    // Icon: use circle for items without specific icons, or appropriate icon
                    _buildItemIcon(item, context),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        item.title,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight:
                              isActive ? FontWeight.w700 : FontWeight.w400,
                          color: isActive
                              ? (Ace.dark(context)
                                  ? const Color(0xFF6FB3E0)
                                  : const Color(0xFF2B7DBC))
                              : Ace.text(context),
                        ),
                      ),
                    ),
                    if (hasChildren)
                      Icon(
                        isExpanded
                            ? Icons.keyboard_arrow_down
                            : Icons.keyboard_arrow_right,
                        size: 16,
                        color: theme.textTheme.bodyMedium?.color,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        // Children items
        if (hasChildren && isExpanded)
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Column(
              children: item.children.asMap().entries.map((entry) {
                final child = entry.value;
                final childKey = '$itemKey|${child.title}';
                // For nested children, use the child toggle function (no accordion behavior)
                return _MenuItemWidget(
                  item: child,
                  isCollapsed: false,
                  expandedItems: expandedItems,
                  onToggleExpand: onToggleExpandChild ?? onToggleExpand,
                  onToggleExpandChild: onToggleExpandChild,
                  level: level + 1,
                  itemKey: childKey,
                  isParentItem: false,
                  onRefreshAll: onRefreshAll,
                );
              }).toList(),
            ),
          ),
      ],
    );
  }
}

// Widget for collapsed menu items with hover popup menu
class _CollapsedMenuItemWithHover extends StatefulWidget {
  final SidebarMenuItem item;
  final String itemKey;
  final ThemeData theme;
  final bool isActive;
  final VoidCallback onPressed;

  const _CollapsedMenuItemWithHover({
    required this.item,
    required this.itemKey,
    required this.theme,
    required this.isActive,
    required this.onPressed,
  });

  @override
  State<_CollapsedMenuItemWithHover> createState() =>
      _CollapsedMenuItemWithHoverState();
}

class _CollapsedMenuItemWithHoverState
    extends State<_CollapsedMenuItemWithHover> {
  OverlayEntry? _overlayEntry;
  bool _isHoveringIcon = false;
  bool _isHoveringPopup = false;
  Timer? _hideTimer;

  void _showPopupMenu() {
    if (_overlayEntry != null) return;

    final RenderBox? renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    final Offset position = renderBox.localToGlobal(Offset.zero);
    final Size size = renderBox.size;

    _overlayEntry = OverlayEntry(
      opaque: false,
      builder: (context) => Positioned(
        left: position.dx + size.width + 4,
        top: position.dy,
        child: MouseRegion(
          onEnter: (_) {
            _cancelHideTimer();
            setState(() {
              _isHoveringPopup = true;
            });
          },
          onExit: (_) {
            setState(() {
              _isHoveringPopup = false;
            });
            _scheduleHideMenu();
          },
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: 220,
              constraints: const BoxConstraints(maxHeight: 400),
              decoration: BoxDecoration(
                color: widget.theme.cardColor,
                border: Border.all(color: Ace.border(context)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 8,
                    offset: const Offset(2, 2),
                  ),
                ],
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Parent item header
                    if (widget.item.title.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom:
                                BorderSide(color: widget.theme.dividerColor),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              widget.item.icon.isEmpty ||
                                      widget.item.icon == 'folder' ||
                                      widget.item.icon == 'default'
                                  ? Icons.folder
                                  : getIconFromString(widget.item.icon),
                              size: 16,
                              color: widget.theme.textTheme.bodyMedium?.color,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                widget.item.title,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color:
                                      widget.theme.textTheme.titleLarge?.color,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    // Children items
                    ...widget.item.children.map((child) {
                      return _buildChildMenuItem(child);
                    }),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    Overlay.of(context).insert(_overlayEntry!);
  }

  void _scheduleHideMenu() {
    _cancelHideTimer();
    _hideTimer = Timer(const Duration(milliseconds: 300), () {
      if (!_isHoveringIcon && !_isHoveringPopup && mounted) {
        _hidePopupMenu();
      }
    });
  }

  void _cancelHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = null;
  }

  Widget _buildChildMenuItem(SidebarMenuItem child) {
    final navProvider = Provider.of<NavigationProvider>(context);
    final currentRoute = navProvider.currentRoute;
    final isSelected = child.route.isNotEmpty && currentRoute == child.route;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          _hidePopupMenu();
          final sessionProvider =
              Provider.of<SessionProvider>(context, listen: false);
          final currentUser = sessionProvider.currentUser;

          if (child.route.isNotEmpty) {
            if (currentUser != null &&
                UserManagementService.hasRoutePermissionType(
                  currentUser,
                  child.route,
                  'view',
                )) {
              NavigationHelper.navigateWithLoading(context, child.route);
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content:
                      Text('You do not have permission to access this page'),
                  duration: Duration(seconds: 2),
                ),
              );
            }
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? widget.theme.primaryColor.withValues(alpha: 0.1)
                : Colors.transparent,
            border: isSelected
                ? Border(
                    left: BorderSide(
                      color: widget.theme.primaryColor,
                      width: 3,
                    ),
                  )
                : null,
          ),
          child: Row(
            children: [
              Icon(
                child.icon.isEmpty ||
                        child.icon == 'folder' ||
                        child.icon == 'default'
                    ? Icons.circle
                    : getIconFromString(child.icon),
                size: 14,
                color: widget.theme.textTheme.bodyMedium?.color,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  child.title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        isSelected ? FontWeight.w600 : FontWeight.normal,
                    color: widget.theme.textTheme.bodyLarge?.color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _hidePopupMenu() {
    _cancelHideTimer();
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  @override
  void dispose() {
    _cancelHideTimer();
    _hidePopupMenu();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) {
        _cancelHideTimer();
        setState(() {
          _isHoveringIcon = true;
        });
        Future.delayed(const Duration(milliseconds: 300), () {
          if (_isHoveringIcon && mounted) {
            _showPopupMenu();
          }
        });
      },
      onExit: (_) {
        setState(() {
          _isHoveringIcon = false;
        });
        _scheduleHideMenu();
      },
      child: Container(
        decoration: BoxDecoration(
          color: widget.isActive ? Ace.panelBg(context) : Colors.transparent,
          border: Border(
            top: BorderSide(color: Ace.sidebarItemBorder(context)),
            left: BorderSide(
                color: widget.isActive ? Ace.blue : Colors.transparent,
                width: 3),
          ),
        ),
        child: IconButton(
          icon: widget.item.icon.isEmpty ||
                  widget.item.icon == 'folder' ||
                  widget.item.icon == 'default'
              ? Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: widget.theme.textTheme.bodyLarge?.color,
                    shape: BoxShape.circle,
                  ),
                )
              : Icon(
                  getIconFromString(widget.item.icon),
                  size: 18,
                  color: widget.theme.textTheme.bodyLarge?.color,
                ),
          onPressed: widget.onPressed,
        ),
      ),
    );
  }
}
