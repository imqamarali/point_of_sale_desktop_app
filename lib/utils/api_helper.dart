import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/loading_provider.dart';
import '../providers/connectivity_provider.dart';
import 'dart:async';

class ApiHelper {
  // Wrapper for API calls that shows loading and connection speed
  static Future<T> callWithLoading<T>({
    required BuildContext context,
    required Future<T> Function() apiCall,
    String? loadingMessage,
    bool showLoading = true,
  }) async {
    final loadingProvider =
        Provider.of<LoadingProvider>(context, listen: false);
    final connectivityProvider =
        Provider.of<ConnectivityProvider>(context, listen: false);

    if (showLoading) {
      loadingProvider.showLoading(loadingMessage ?? 'Loading...');
    }

    try {
      // Check connectivity first
      if (!connectivityProvider.isConnected) {
        if (showLoading) {
          loadingProvider.hideLoading();
        }
        throw Exception('No internet connection');
      }

      final startTime = DateTime.now();
      final result = await apiCall();
      final duration = DateTime.now().difference(startTime);

      // Calculate approximate speed (simplified)
      // In real implementation, you'd measure actual data transfer
      if (showLoading && duration.inMilliseconds > 100) {
        // Show speed indicator if there's a delay
        await Future.delayed(const Duration(milliseconds: 300));
      }

      if (showLoading) {
        loadingProvider.hideLoading();
      }

      return result;
    } catch (e) {
      if (showLoading) {
        loadingProvider.hideLoading();
      }
      rethrow;
    }
  }

  // Simulate API delay
  static Future<void> simulateDelay() async {
    await Future.delayed(const Duration(milliseconds: 500));
  }
}
