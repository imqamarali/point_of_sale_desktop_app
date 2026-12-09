import 'package:flutter/material.dart';
import '../services/account_management_service.dart';
import '../services/sales_management_service.dart';

class NotificationProvider extends ChangeNotifier {
  int _unapprovedCount = 0;
  bool _isLoading = false;

  int get unapprovedCount => _unapprovedCount;
  bool get isLoading => _isLoading;

  /// Refresh the unapproved count from the database
  Future<void> refreshCount() async {
    _isLoading = true;
    notifyListeners();

    try {
      await AccountManagementService.initialize();
      await SalesManagementService.initialize();

      final transactions = AccountManagementService.getTransactions();
      final unapproved =
          transactions.where((t) => t.approvalStatus == 'Pending').length;

      _unapprovedCount = unapproved;
    } catch (e) {
      // Handle error silently
      print('Error refreshing notification count: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Force refresh the count immediately (useful after creating/approving transactions)
  Future<void> forceRefresh() async {
    await refreshCount();
  }
}
