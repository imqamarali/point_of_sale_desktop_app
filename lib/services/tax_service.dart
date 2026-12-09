import '../models/tax.dart';
import 'activity_log_service.dart';
import 'user_management_service.dart';
import '../server/database_file_service.dart';

class TaxService {
  static List<Tax> _taxes = [];
  static bool _initialized = false;
  static const String _taxesFileName = 'taxes.json';

  // Load from file using DatabaseFileService
  static Future<List<Tax>> _loadTaxesFromFile() async {
    return await DatabaseFileService.loadJsonArray<Tax>(
      _taxesFileName,
      (json) => Tax.fromJson(json),
    );
  }

  // Save to file using DatabaseFileService
  static Future<void> _saveTaxesToFile() async {
    try {
      await DatabaseFileService.saveJsonArray<Tax>(
        _taxesFileName,
        _taxes,
        (tax) => tax.toJson(),
      );
    } catch (e) {
      throw Exception('Failed to save taxes: $e');
    }
  }

  // Initialize
  static Future<void> initialize() async {
    if (_initialized) return;

    final loadedTaxes = await _loadTaxesFromFile();
    if (loadedTaxes.isNotEmpty) {
      _taxes = loadedTaxes;
    } else {
      // Initialize with default taxes
      _taxes = [
        Tax(
          id: 'tax_${DateTime.now().millisecondsSinceEpoch}',
          name: 'Sales Tax',
          rate: 10.0,
          type: 'Percentage',
          status: 'Active',
          description: 'Standard sales tax',
          createdAt: DateTime.now(),
        ),
        Tax(
          id: 'tax_${DateTime.now().millisecondsSinceEpoch + 1}',
          name: 'VAT',
          rate: 15.0,
          type: 'Percentage',
          status: 'Active',
          description: 'Value Added Tax',
          createdAt: DateTime.now(),
        ),
      ];
      await _saveTaxesToFile();
    }

    _initialized = true;
  }

  static void initializeSync() {
    // This is a no-op if already initialized
  }

  // CRUD Operations
  static List<Tax> getTaxes() {
    if (!_initialized) initializeSync();
    return List.unmodifiable(_taxes);
  }

  static Tax? getTaxById(String id) {
    if (!_initialized) initializeSync();
    try {
      return _taxes.firstWhere((tax) => tax.id == id);
    } catch (e) {
      return null;
    }
  }

  static Future<Tax> createTax(Tax tax, {String? userId}) async {
    if (!_initialized) await initialize();

    _taxes.add(tax);
    await _saveTaxesToFile();

    // Log activity
    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Settings',
        action: 'Created',
        entityType: 'Tax',
        entityId: tax.id,
        entityName: tax.name,
        details: 'Created tax: ${tax.name} (${tax.rate}%)',
      );
    }

    return tax;
  }

  static Future<Tax> updateTax(Tax tax, {String? userId}) async {
    if (!_initialized) await initialize();

    final index = _taxes.indexWhere((t) => t.id == tax.id);
    if (index != -1) {
      _taxes[index] = tax;
      await _saveTaxesToFile();

      // Log activity
      if (userId != null) {
        final currentUser = UserManagementService.getUserById(userId);
        await ActivityLogService.log(
          userId: userId,
          userName: currentUser?.fullName ?? currentUser?.username,
          module: 'Settings',
          action: 'Updated',
          entityType: 'Tax',
          entityId: tax.id,
          entityName: tax.name,
          details: 'Updated tax: ${tax.name} (${tax.rate}%)',
        );
      }

      return _taxes[index];
    }
    throw Exception('Tax not found');
  }

  static Future<void> deleteTax(String id, {String? userId}) async {
    if (!_initialized) await initialize();

    final tax = getTaxById(id);
    if (tax == null) throw Exception('Tax not found');

    _taxes.removeWhere((t) => t.id == id);
    await _saveTaxesToFile();

    // Log activity
    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Settings',
        action: 'Deleted',
        entityType: 'Tax',
        entityId: id,
        entityName: tax.name,
        details: 'Deleted tax: ${tax.name}',
      );
    }
  }
}
