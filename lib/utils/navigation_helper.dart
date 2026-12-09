import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/navigation_provider.dart';
import '../providers/loading_provider.dart';
import '../providers/connectivity_provider.dart';
import 'dart:async';

class NavigationHelper {
  // Navigate with loading indicator
  static void navigateWithLoading(
    BuildContext context,
    String route, {
    String? loadingMessage,
  }) {
    final loadingProvider =
        Provider.of<LoadingProvider>(context, listen: false);
    final navProvider = Provider.of<NavigationProvider>(context, listen: false);
    final connectivityProvider =
        Provider.of<ConnectivityProvider>(context, listen: false);

    // Show loading
    loadingProvider.showLoading(loadingMessage ?? 'Loading...');

    // Check connectivity
    if (!connectivityProvider.isConnected) {
      Future.delayed(const Duration(milliseconds: 300), () {
        loadingProvider.hideLoading();
      });
      navProvider.setCurrentRoute(route);
      return;
    }

    // Simulate loading delay (will be replaced with actual API calls)
    Future.delayed(const Duration(milliseconds: 400), () {
      loadingProvider.hideLoading();
      navProvider.setCurrentRoute(route);
    });
  }
}
