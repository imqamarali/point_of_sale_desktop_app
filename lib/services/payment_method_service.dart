import '../models/payment_method.dart';
import 'activity_log_service.dart';
import 'user_management_service.dart';
import '../server/database_file_service.dart';

class PaymentMethodService {
  static List<PaymentMethod> _paymentMethods = [];
  static bool _initialized = false;
  static const String _paymentMethodsFileName = 'payment_methods.json';

  // Load from file using DatabaseFileService
  static Future<List<PaymentMethod>> _loadPaymentMethodsFromFile() async {
    return await DatabaseFileService.loadJsonArray<PaymentMethod>(
      _paymentMethodsFileName,
      (json) => PaymentMethod.fromJson(json),
    );
  }

  // Save to file using DatabaseFileService
  static Future<void> _savePaymentMethodsToFile() async {
    try {
      await DatabaseFileService.saveJsonArray<PaymentMethod>(
        _paymentMethodsFileName,
        _paymentMethods,
        (method) => method.toJson(),
      );
    } catch (e) {
      throw Exception('Failed to save payment methods: $e');
    }
  }

  // Initialize
  static Future<void> initialize() async {
    if (_initialized) return;

    final loadedMethods = await _loadPaymentMethodsFromFile();
    if (loadedMethods.isNotEmpty) {
      _paymentMethods = loadedMethods;
    } else {
      // Initialize with default payment methods
      _paymentMethods = [
        PaymentMethod(
          id: 'pm_${DateTime.now().millisecondsSinceEpoch}',
          name: 'Cash',
          type: 'Cash',
          status: 'Active',
          isDefault: true,
          description: 'Cash payment',
          createdAt: DateTime.now(),
        ),
        PaymentMethod(
          id: 'pm_${DateTime.now().millisecondsSinceEpoch + 1}',
          name: 'Credit Card',
          type: 'Card',
          status: 'Active',
          isDefault: false,
          description: 'Credit card payment',
          createdAt: DateTime.now(),
        ),
        PaymentMethod(
          id: 'pm_${DateTime.now().millisecondsSinceEpoch + 2}',
          name: 'Bank Transfer',
          type: 'Bank',
          status: 'Active',
          isDefault: false,
          description: 'Bank transfer payment',
          createdAt: DateTime.now(),
        ),
        PaymentMethod(
          id: 'pm_${DateTime.now().millisecondsSinceEpoch + 3}',
          name: 'Mobile Payment',
          type: 'Mobile Payment',
          status: 'Active',
          isDefault: false,
          description: 'Mobile payment (e.g., PayPal, Venmo)',
          createdAt: DateTime.now(),
        ),
        PaymentMethod(
          id: 'pm_${DateTime.now().millisecondsSinceEpoch + 4}',
          name: 'Check',
          type: 'Check',
          status: 'Active',
          isDefault: false,
          description: 'Check payment',
          createdAt: DateTime.now(),
        ),
      ];
      await _savePaymentMethodsToFile();
    }

    _initialized = true;
  }

  static void initializeSync() {
    // This is a no-op if already initialized
  }

  // CRUD Operations
  static List<PaymentMethod> getPaymentMethods() {
    if (!_initialized) initializeSync();
    return List.unmodifiable(_paymentMethods);
  }

  static PaymentMethod? getPaymentMethodById(String id) {
    if (!_initialized) initializeSync();
    try {
      return _paymentMethods.firstWhere((method) => method.id == id);
    } catch (e) {
      return null;
    }
  }

  static PaymentMethod? getDefaultPaymentMethod() {
    if (!_initialized) initializeSync();
    try {
      return _paymentMethods.firstWhere((method) => method.isDefault);
    } catch (e) {
      return _paymentMethods.isNotEmpty ? _paymentMethods.first : null;
    }
  }

  static Future<PaymentMethod> createPaymentMethod(PaymentMethod method,
      {String? userId}) async {
    if (!_initialized) await initialize();

    // If this is set as default, unset all other defaults
    if (method.isDefault) {
      for (var i = 0; i < _paymentMethods.length; i++) {
        if (_paymentMethods[i].isDefault) {
          _paymentMethods[i] = _paymentMethods[i].copyWith(isDefault: false);
        }
      }
    }

    _paymentMethods.add(method);
    await _savePaymentMethodsToFile();

    // Log activity
    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Settings',
        action: 'Created',
        entityType: 'Payment Method',
        entityId: method.id,
        entityName: method.name,
        details: 'Created payment method: ${method.name}',
      );
    }

    return method;
  }

  static Future<PaymentMethod> updatePaymentMethod(PaymentMethod method,
      {String? userId}) async {
    if (!_initialized) await initialize();

    // If this is set as default, unset all other defaults
    if (method.isDefault) {
      for (var i = 0; i < _paymentMethods.length; i++) {
        if (_paymentMethods[i].id != method.id &&
            _paymentMethods[i].isDefault) {
          _paymentMethods[i] = _paymentMethods[i].copyWith(isDefault: false);
        }
      }
    }

    final index = _paymentMethods.indexWhere((m) => m.id == method.id);
    if (index != -1) {
      _paymentMethods[index] = method;
      await _savePaymentMethodsToFile();

      // Log activity
      if (userId != null) {
        final currentUser = UserManagementService.getUserById(userId);
        await ActivityLogService.log(
          userId: userId,
          userName: currentUser?.fullName ?? currentUser?.username,
          module: 'Settings',
          action: 'Updated',
          entityType: 'Payment Method',
          entityId: method.id,
          entityName: method.name,
          details: 'Updated payment method: ${method.name}',
        );
      }

      return _paymentMethods[index];
    }
    throw Exception('Payment Method not found');
  }

  static Future<void> deletePaymentMethod(String id, {String? userId}) async {
    if (!_initialized) await initialize();

    final method = getPaymentMethodById(id);
    if (method == null) throw Exception('Payment Method not found');

    _paymentMethods.removeWhere((m) => m.id == id);
    await _savePaymentMethodsToFile();

    // Log activity
    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Settings',
        action: 'Deleted',
        entityType: 'Payment Method',
        entityId: id,
        entityName: method.name,
        details: 'Deleted payment method: ${method.name}',
      );
    }
  }
}
