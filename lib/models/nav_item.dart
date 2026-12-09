import 'package:flutter/material.dart';

class NavItem {
  final String title;
  final IconData icon;
  final String route;

  NavItem({required this.title, required this.icon, required this.route});
}

// Predefined navigation items for POS (ChatGPT-style structure)
class NavItems {
  // Main menu items (like Images, Apps in ChatGPT)
  static List<NavItem> mainMenuItems = [
    NavItem(
      title: 'Images',
      icon: Icons.image_outlined,
      route: '/images',
    ),
    NavItem(
      title: 'Apps',
      icon: Icons.apps_outlined,
      route: '/apps',
    ),
  ];

  // Quick Actions section (like GPTs in ChatGPT)
  static List<NavItem> quickActions = [
    NavItem(
      title: 'SQL Expert (QueryGPT)',
      icon: Icons.storage_outlined,
      route: '/sql-expert',
    ),
    NavItem(
      title: 'Create Images For Me',
      icon: Icons.smart_toy_outlined,
      route: '/create-images',
    ),
    NavItem(
      title: 'Explore GPTs',
      icon: Icons.explore_outlined,
      route: '/explore',
    ),
  ];

  // Projects section (like Projects in ChatGPT)
  static List<NavItem> projects = [
    NavItem(
      title: 'New project',
      icon: Icons.folder_outlined,
      route: '/new-project',
    ),
    NavItem(
      title: 'Python',
      icon: Icons.code_outlined,
      route: '/python',
    ),
    NavItem(
      title: 'LMS App',
      icon: Icons.school_outlined,
      route: '/lms-app',
    ),
    NavItem(
      title: 'FlutterApps',
      icon: Icons.phone_android_outlined,
      route: '/flutter-apps',
    ),
    NavItem(
      title: 'HealthCareSystem',
      icon: Icons.local_hospital_outlined,
      route: '/healthcare',
    ),
  ];

  // Recent transactions (like Your chats in ChatGPT)
  static List<NavItem> recentTransactions = [
    NavItem(
      title: 'Flutter Desktop App Creation',
      icon: Icons.chat_bubble_outline,
      route: '/chat/flutter-desktop',
    ),
    NavItem(
      title: 'Attendance Device Integration',
      icon: Icons.chat_bubble_outline,
      route: '/chat/attendance',
    ),
    NavItem(
      title: 'File Upload Restriction Report',
      icon: Icons.chat_bubble_outline,
      route: '/chat/file-upload',
    ),
    NavItem(
      title: 'PHP Yii Filter Fix',
      icon: Icons.chat_bubble_outline,
      route: '/chat/php-yii',
    ),
    NavItem(
      title: 'Optimized PHP Code',
      icon: Icons.chat_bubble_outline,
      route: '/chat/optimized-php',
    ),
    NavItem(
      title: 'PHP Yii Warning Removal',
      icon: Icons.chat_bubble_outline,
      route: '/chat/php-warning',
    ),
  ];
}
