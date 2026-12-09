import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

class SidebarMenuItem {
  final String title;
  final String icon;
  final String route;
  final String? description;
  final List<SidebarMenuItem> children;

  SidebarMenuItem({
    required this.title,
    required this.icon,
    required this.route,
    this.description,
    this.children = const [],
  });

  factory SidebarMenuItem.fromJson(Map<String, dynamic> json) {
    return SidebarMenuItem(
      title: json['title'] ?? '',
      icon: json['icon'] ?? '',
      route: json['route'] ?? '',
      description: json['description'],
      children: (json['children'] as List<dynamic>?)
              ?.map((child) =>
                  SidebarMenuItem.fromJson(child as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'icon': icon,
      'route': route,
      'description': description,
      'children': children.map((child) => child.toJson()).toList(),
    };
  }
}

class SidebarMenuData {
  final List<SidebarMenuItem> sidebarMenu;

  SidebarMenuData({required this.sidebarMenu});

  factory SidebarMenuData.fromJson(Map<String, dynamic> json) {
    return SidebarMenuData(
      sidebarMenu: (json['sidebarMenu'] as List<dynamic>?)
              ?.map((item) =>
                  SidebarMenuItem.fromJson(item as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }

  static Future<SidebarMenuData> loadFromAsset(String assetPath) async {
    final String jsonString = await rootBundle.loadString(assetPath);
    final Map<String, dynamic> jsonData = json.decode(jsonString);
    return SidebarMenuData.fromJson(jsonData);
  }
}

// Helper function to get icon from string name
IconData getIconFromString(String iconName) {
  switch (iconName.toLowerCase()) {
    case 'dashboard':
      return Icons.dashboard_outlined;
    case 'point_of_sale':
    case 'pos':
      return Icons.point_of_sale;
    case 'people':
      return Icons.people_outline;
    case 'groups':
      return Icons.groups_outlined;
    case 'inventory':
      return Icons.inventory_2_outlined;
    case 'account_balance':
      return Icons.account_balance_outlined;
    case 'settings':
      return Icons.settings_outlined;
    case 'products':
      return Icons.inventory_outlined;
    case 'categories':
      return Icons.category_outlined;
    case 'warehouses':
      return Icons.warehouse_outlined;
    case 'customers':
      return Icons.person_outline;
    case 'loyalty':
      return Icons.loyalty_outlined;
    case 'receipts':
      return Icons.receipt_outlined;
    case 'invoice':
      return Icons.description_outlined;
    case 'users':
      return Icons.person_outline;
    case 'roles':
      return Icons.admin_panel_settings_outlined;
    case 'permissions':
      return Icons.security_outlined;
    case 'logs':
      return Icons.history_outlined;
    case 'company':
      return Icons.business_outlined;
    case 'taxes':
      return Icons.receipt_long_outlined;
    case 'payments':
      return Icons.payment_outlined;
    case 'backup':
      return Icons.backup_outlined;
    default:
      return Icons.folder_outlined;
  }
}
