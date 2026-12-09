import 'package:flutter/material.dart';

class NavigationProvider extends ChangeNotifier {
  String _currentRoute = '/dashboard';
  bool _isSidebarExpanded = true;
  int _resetCounter = 0; // Counter to signal sidebar reset
  int _permissionsCounter = 0;

  String get currentRoute => _currentRoute;
  bool get isSidebarExpanded => _isSidebarExpanded;
  int get resetCounter => _resetCounter;
  int get permissionsCounter => _permissionsCounter;

  void setCurrentRoute(String route) {
    _currentRoute = route;
    notifyListeners();
  }

  void bumpPermissions() {
    _permissionsCounter++;
    notifyListeners();
  }

  void toggleSidebar() {
    _isSidebarExpanded = !_isSidebarExpanded;
    notifyListeners();
  }

  void setSidebarExpanded(bool expanded) {
    _isSidebarExpanded = expanded;
    notifyListeners();
  }

  // Reset to dashboard and signal sidebar to clear expanded items
  void resetToDashboard() {
    _currentRoute = '/dashboard';
    _resetCounter++;
    notifyListeners();
  }
}
