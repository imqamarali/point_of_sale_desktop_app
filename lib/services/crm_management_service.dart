import 'package:flutter/foundation.dart';
import '../models/customer.dart';
import '../models/customer_group.dart';
import '../models/loyalty_program.dart';
import '../models/customer_ledger_entry.dart';
import '../models/pos_billing.dart';
import '../models/sales_invoice.dart';
import 'activity_log_service.dart';
import 'user_management_service.dart';
import 'sales_management_service.dart';
import 'account_management_service.dart';
import '../server/database_file_service.dart';

class CrmManagementService {
  // In-memory storage
  static List<Customer> _customers = [];
  static List<CustomerGroup> _customerGroups = [];
  static List<LoyaltyProgram> _loyaltyPrograms = [];
  static List<CustomerLedgerEntry> _ledgerEntries = [];

  static bool _initialized = false;
  static const String _customersFileName = 'customers.json';
  static const String _customerGroupsFileName = 'customer_groups.json';
  static const String _loyaltyProgramsFileName = 'loyalty_programs.json';
  static const String _customerLedgerFileName = 'customer_ledger.json';

  // Load from files using central DatabaseFileService
  static Future<List<Customer>> _loadCustomersFromFile() async {
    return DatabaseFileService.loadJsonArray<Customer>(
      _customersFileName,
      (json) => Customer.fromJson(json),
    );
  }

  static Future<List<CustomerGroup>> _loadCustomerGroupsFromFile() async {
    return DatabaseFileService.loadJsonArray<CustomerGroup>(
      _customerGroupsFileName,
      (json) => CustomerGroup.fromJson(json),
    );
  }

  static Future<List<LoyaltyProgram>> _loadLoyaltyProgramsFromFile() async {
    return DatabaseFileService.loadJsonArray<LoyaltyProgram>(
      _loyaltyProgramsFileName,
      (json) => LoyaltyProgram.fromJson(json),
    );
  }

  static Future<List<CustomerLedgerEntry>> _loadLedgerEntriesFromFile() async {
    return DatabaseFileService.loadJsonArray<CustomerLedgerEntry>(
      _customerLedgerFileName,
      (json) => CustomerLedgerEntry.fromJson(json),
    );
  }

  // Save to files using central DatabaseFileService
  static Future<void> _saveCustomersToFile() async {
    await DatabaseFileService.saveJsonArray<Customer>(
      _customersFileName,
      _customers,
      (customer) => customer.toJson(),
    );
  }

  static Future<void> _saveCustomerGroupsToFile() async {
    await DatabaseFileService.saveJsonArray<CustomerGroup>(
      _customerGroupsFileName,
      _customerGroups,
      (group) => group.toJson(),
    );
  }

  static Future<void> _saveLoyaltyProgramsToFile() async {
    await DatabaseFileService.saveJsonArray<LoyaltyProgram>(
      _loyaltyProgramsFileName,
      _loyaltyPrograms,
      (program) => program.toJson(),
    );
  }

  static Future<void> _saveLedgerEntriesToFile() async {
    await DatabaseFileService.saveJsonArray<CustomerLedgerEntry>(
      _customerLedgerFileName,
      _ledgerEntries,
      (entry) => entry.toJson(),
    );
  }

  // Initialize
  static Future<void> initialize() async {
    if (_initialized) return;

    // Try to load from files first
    final loadedCustomers = await _loadCustomersFromFile();
    final loadedGroups = await _loadCustomerGroupsFromFile();
    final loadedPrograms = await _loadLoyaltyProgramsFromFile();
    final loadedLedger = await _loadLedgerEntriesFromFile();

    if (loadedCustomers.isNotEmpty ||
        loadedGroups.isNotEmpty ||
        loadedPrograms.isNotEmpty ||
        loadedLedger.isNotEmpty) {
      // Use loaded data
      _customers = loadedCustomers;
      _customerGroups = loadedGroups;
      _loyaltyPrograms = loadedPrograms;
      _ledgerEntries = loadedLedger;
    } else {
      // Initialize with default Pakistani data
      final now = DateTime.now();

      // Customer Groups
      final defaultGroups = [
        CustomerGroup(
          id: 'grp_vip',
          name: 'VIP Customers',
          description: 'Premium customers with high purchase volume',
          discountPercent: 15.0,
          isActive: true,
          createdAt: now,
        ),
        CustomerGroup(
          id: 'grp_regular',
          name: 'Regular Customers',
          description: 'Standard customers with regular purchases',
          discountPercent: 5.0,
          isActive: true,
          createdAt: now,
        ),
        CustomerGroup(
          id: 'grp_wholesale',
          name: 'Wholesale',
          description: 'Bulk purchase customers and businesses',
          discountPercent: 20.0,
          isActive: true,
          createdAt: now,
        ),
      ];

      // Loyalty Programs
      final defaultPrograms = [
        LoyaltyProgram(
          id: 'loyalty_points',
          name: 'Points System',
          description: 'Earn points on every purchase and redeem for discounts',
          pointsPerDollar: 1.0,
          redeemRate: 100.0,
          isActive: true,
          createdAt: now,
        ),
        LoyaltyProgram(
          id: 'loyalty_tier',
          name: 'Tier Based',
          description: 'Tier-based rewards with increasing benefits',
          pointsPerDollar: 2.0,
          redeemRate: 50.0,
          isActive: true,
          createdAt: now,
        ),
      ];

      // Pakistani Customers
      final defaultCustomers = [
        Customer(
          id: 'cust_001',
          name: 'Ahmed Khan',
          email: 'ahmed.khan@email.com',
          phone: '+923001234567',
          address: 'House 45, Block 7, Gulshan-e-Iqbal',
          city: 'Karachi',
          state: 'Sindh',
          zipCode: '75300',
          country: 'Pakistan',
          customerGroupId: 'grp_vip',
          loyaltyProgramId: 'loyalty_points',
          totalPurchases: 125000.0,
          loyaltyPoints: 12500,
          lastPurchaseDate: now.subtract(const Duration(days: 5)),
          isActive: true,
          notes: 'Regular customer, prefers cash on delivery',
          createdAt: now.subtract(const Duration(days: 180)),
        ),
        Customer(
          id: 'cust_002',
          name: 'Fatima Ali',
          email: 'fatima.ali@gmail.com',
          phone: '+923211234567',
          address: 'Shop 12, Main Boulevard, DHA Phase 5',
          city: 'Lahore',
          state: 'Punjab',
          zipCode: '54000',
          country: 'Pakistan',
          customerGroupId: 'grp_regular',
          loyaltyProgramId: 'loyalty_tier',
          totalPurchases: 45000.0,
          loyaltyPoints: 9000,
          lastPurchaseDate: now.subtract(const Duration(days: 12)),
          isActive: true,
          createdAt: now.subtract(const Duration(days: 120)),
        ),
        Customer(
          id: 'cust_003',
          name: 'Muhammad Hassan',
          email: 'm.hassan@yahoo.com',
          phone: '+923331234567',
          address: 'Office 304, Blue Area, Jinnah Avenue',
          city: 'Islamabad',
          state: 'Islamabad Capital Territory',
          zipCode: '44000',
          country: 'Pakistan',
          customerGroupId: 'grp_wholesale',
          loyaltyProgramId: 'loyalty_points',
          totalPurchases: 250000.0,
          loyaltyPoints: 25000,
          lastPurchaseDate: now.subtract(const Duration(days: 2)),
          isActive: true,
          notes: 'Business customer, bulk orders monthly',
          createdAt: now.subtract(const Duration(days: 365)),
        ),
        Customer(
          id: 'cust_004',
          name: 'Ayesha Malik',
          email: 'ayesha.malik@hotmail.com',
          phone: '+923441234567',
          address: 'Flat 3B, Building 25, Clifton Block 2',
          city: 'Karachi',
          state: 'Sindh',
          zipCode: '75600',
          country: 'Pakistan',
          customerGroupId: 'grp_regular',
          loyaltyProgramId: 'loyalty_points',
          totalPurchases: 32000.0,
          loyaltyPoints: 3200,
          lastPurchaseDate: now.subtract(const Duration(days: 8)),
          isActive: true,
          createdAt: now.subtract(const Duration(days: 90)),
        ),
        Customer(
          id: 'cust_005',
          name: 'Hassan Raza',
          email: 'hassan.raza@email.com',
          phone: '+923551234567',
          address: 'Shop 8, Faisalabad Market, Main Road',
          city: 'Faisalabad',
          state: 'Punjab',
          zipCode: '38000',
          country: 'Pakistan',
          customerGroupId: 'grp_wholesale',
          loyaltyProgramId: 'loyalty_tier',
          totalPurchases: 180000.0,
          loyaltyPoints: 36000,
          lastPurchaseDate: now.subtract(const Duration(days: 15)),
          isActive: true,
          notes: 'Wholesale dealer, requires invoice',
          createdAt: now.subtract(const Duration(days: 240)),
        ),
        Customer(
          id: 'cust_006',
          name: 'Sana Ahmed',
          email: 'sana.ahmed@gmail.com',
          phone: '+923661234567',
          address: 'House 78, Street 5, Model Town',
          city: 'Lahore',
          state: 'Punjab',
          zipCode: '54700',
          country: 'Pakistan',
          customerGroupId: 'grp_regular',
          loyaltyProgramId: 'loyalty_points',
          totalPurchases: 28000.0,
          loyaltyPoints: 2800,
          lastPurchaseDate: now.subtract(const Duration(days: 20)),
          isActive: true,
          createdAt: now.subtract(const Duration(days: 60)),
        ),
        Customer(
          id: 'cust_007',
          name: 'Bilal Sheikh',
          email: 'bilal.sheikh@email.com',
          phone: '+923771234567',
          address: 'Office 15, I.I. Chundrigar Road',
          city: 'Karachi',
          state: 'Sindh',
          zipCode: '74000',
          country: 'Pakistan',
          customerGroupId: 'grp_vip',
          loyaltyProgramId: 'loyalty_tier',
          totalPurchases: 95000.0,
          loyaltyPoints: 19000,
          lastPurchaseDate: now.subtract(const Duration(days: 3)),
          isActive: true,
          notes: 'Corporate client, payment via bank transfer',
          createdAt: now.subtract(const Duration(days: 150)),
        ),
        Customer(
          id: 'cust_008',
          name: 'Zainab Fatima',
          email: 'zainab.fatima@yahoo.com',
          phone: '+923881234567',
          address: 'House 23, Sector F-7/2',
          city: 'Islamabad',
          state: 'Islamabad Capital Territory',
          zipCode: '44220',
          country: 'Pakistan',
          customerGroupId: 'grp_regular',
          loyaltyProgramId: 'loyalty_points',
          totalPurchases: 38000.0,
          loyaltyPoints: 3800,
          lastPurchaseDate: now.subtract(const Duration(days: 10)),
          isActive: true,
          createdAt: now.subtract(const Duration(days: 100)),
        ),
        Customer(
          id: 'cust_009',
          name: 'Usman Ali',
          email: 'usman.ali@gmail.com',
          phone: '+923991234567',
          address: 'Shop 45, Saddar Bazaar',
          city: 'Rawalpindi',
          state: 'Punjab',
          zipCode: '46000',
          country: 'Pakistan',
          customerGroupId: 'grp_wholesale',
          loyaltyProgramId: 'loyalty_points',
          totalPurchases: 145000.0,
          loyaltyPoints: 14500,
          lastPurchaseDate: now.subtract(const Duration(days: 7)),
          isActive: true,
          notes: 'Retailer, orders weekly',
          createdAt: now.subtract(const Duration(days: 200)),
        ),
        Customer(
          id: 'cust_010',
          name: 'Maryam Khan',
          email: 'maryam.khan@hotmail.com',
          phone: '+923001234568',
          address: 'Flat 12, Building 8, DHA Phase 6',
          city: 'Karachi',
          state: 'Sindh',
          zipCode: '75500',
          country: 'Pakistan',
          customerGroupId: 'grp_regular',
          loyaltyProgramId: 'loyalty_tier',
          totalPurchases: 22000.0,
          loyaltyPoints: 4400,
          lastPurchaseDate: now.subtract(const Duration(days: 18)),
          isActive: true,
          createdAt: now.subtract(const Duration(days: 75)),
        ),
      ];

      // Ledger Entries for sample customers
      final defaultLedgerEntries = [
        // Ahmed Khan (cust_001) - VIP Customer
        CustomerLedgerEntry(
          id: 'ledger_001',
          customerId: 'cust_001',
          date: now.subtract(const Duration(days: 5)),
          type: 'Sale',
          debit: 15000.0,
          credit: 0.0,
          balance: 15000.0,
          reference: 'SALE-2024-001',
          description: 'Purchase of electronics and accessories',
          createdAt: now.subtract(const Duration(days: 5)),
        ),
        CustomerLedgerEntry(
          id: 'ledger_002',
          customerId: 'cust_001',
          date: now.subtract(const Duration(days: 4)),
          type: 'Payment',
          debit: 0.0,
          credit: 15000.0,
          balance: 0.0,
          reference: 'PAY-2024-001',
          description: 'Payment received via bank transfer',
          createdAt: now.subtract(const Duration(days: 4)),
        ),
        CustomerLedgerEntry(
          id: 'ledger_003',
          customerId: 'cust_001',
          date: now.subtract(const Duration(days: 30)),
          type: 'Sale',
          debit: 25000.0,
          credit: 0.0,
          balance: 25000.0,
          reference: 'SALE-2024-002',
          description: 'Bulk order - office supplies',
          createdAt: now.subtract(const Duration(days: 30)),
        ),
        CustomerLedgerEntry(
          id: 'ledger_004',
          customerId: 'cust_001',
          date: now.subtract(const Duration(days: 28)),
          type: 'Payment',
          debit: 0.0,
          credit: 25000.0,
          balance: 0.0,
          reference: 'PAY-2024-002',
          description: 'Payment received',
          createdAt: now.subtract(const Duration(days: 28)),
        ),

        // Fatima Ali (cust_002)
        CustomerLedgerEntry(
          id: 'ledger_005',
          customerId: 'cust_002',
          date: now.subtract(const Duration(days: 12)),
          type: 'Sale',
          debit: 8500.0,
          credit: 0.0,
          balance: 8500.0,
          reference: 'SALE-2024-003',
          description: 'Home appliances purchase',
          createdAt: now.subtract(const Duration(days: 12)),
        ),
        CustomerLedgerEntry(
          id: 'ledger_006',
          customerId: 'cust_002',
          date: now.subtract(const Duration(days: 10)),
          type: 'Payment',
          debit: 0.0,
          credit: 8500.0,
          balance: 0.0,
          reference: 'PAY-2024-003',
          description: 'Cash payment',
          createdAt: now.subtract(const Duration(days: 10)),
        ),

        // Muhammad Hassan (cust_003) - Wholesale
        CustomerLedgerEntry(
          id: 'ledger_007',
          customerId: 'cust_003',
          date: now.subtract(const Duration(days: 2)),
          type: 'Sale',
          debit: 45000.0,
          credit: 0.0,
          balance: 45000.0,
          reference: 'SALE-2024-004',
          description: 'Wholesale order - inventory items',
          createdAt: now.subtract(const Duration(days: 2)),
        ),
        CustomerLedgerEntry(
          id: 'ledger_008',
          customerId: 'cust_003',
          date: now.subtract(const Duration(days: 1)),
          type: 'Payment',
          debit: 0.0,
          credit: 30000.0,
          balance: 15000.0,
          reference: 'PAY-2024-004',
          description: 'Partial payment received',
          createdAt: now.subtract(const Duration(days: 1)),
        ),
        CustomerLedgerEntry(
          id: 'ledger_009',
          customerId: 'cust_003',
          date: now.subtract(const Duration(days: 45)),
          type: 'Sale',
          debit: 60000.0,
          credit: 0.0,
          balance: 60000.0,
          reference: 'SALE-2024-005',
          description: 'Monthly bulk order',
          createdAt: now.subtract(const Duration(days: 45)),
        ),
        CustomerLedgerEntry(
          id: 'ledger_010',
          customerId: 'cust_003',
          date: now.subtract(const Duration(days: 40)),
          type: 'Payment',
          debit: 0.0,
          credit: 60000.0,
          balance: 0.0,
          reference: 'PAY-2024-005',
          description: 'Full payment received',
          createdAt: now.subtract(const Duration(days: 40)),
        ),

        // Ayesha Malik (cust_004)
        CustomerLedgerEntry(
          id: 'ledger_011',
          customerId: 'cust_004',
          date: now.subtract(const Duration(days: 8)),
          type: 'Sale',
          debit: 12000.0,
          credit: 0.0,
          balance: 12000.0,
          reference: 'SALE-2024-006',
          description: 'Fashion and clothing items',
          createdAt: now.subtract(const Duration(days: 8)),
        ),
        CustomerLedgerEntry(
          id: 'ledger_012',
          customerId: 'cust_004',
          date: now.subtract(const Duration(days: 7)),
          type: 'Payment',
          debit: 0.0,
          credit: 12000.0,
          balance: 0.0,
          reference: 'PAY-2024-006',
          description: 'Card payment',
          createdAt: now.subtract(const Duration(days: 7)),
        ),

        // Hassan Raza (cust_005) - Wholesale
        CustomerLedgerEntry(
          id: 'ledger_013',
          customerId: 'cust_005',
          date: now.subtract(const Duration(days: 15)),
          type: 'Sale',
          debit: 35000.0,
          credit: 0.0,
          balance: 35000.0,
          reference: 'SALE-2024-007',
          description: 'Wholesale purchase - electronics',
          createdAt: now.subtract(const Duration(days: 15)),
        ),
        CustomerLedgerEntry(
          id: 'ledger_014',
          customerId: 'cust_005',
          date: now.subtract(const Duration(days: 12)),
          type: 'Payment',
          debit: 0.0,
          credit: 35000.0,
          balance: 0.0,
          reference: 'PAY-2024-007',
          description: 'Bank transfer payment',
          createdAt: now.subtract(const Duration(days: 12)),
        ),
      ];

      _customerGroups = defaultGroups;
      _loyaltyPrograms = defaultPrograms;
      _customers = defaultCustomers;
      _ledgerEntries = defaultLedgerEntries;

      // Save default data to files
      await _saveCustomerGroupsToFile();
      await _saveLoyaltyProgramsToFile();
      await _saveCustomersToFile();
      await _saveLedgerEntriesToFile();
    }

    _initialized = true;
  }

  static void initializeSync() {
    // This is a no-op if already initialized
  }

  // Refresh data from files (reloads from files even if already initialized)
  static Future<void> refreshFromFiles() async {
    final loadedCustomers = await _loadCustomersFromFile();
    final loadedGroups = await _loadCustomerGroupsFromFile();
    final loadedPrograms = await _loadLoyaltyProgramsFromFile();
    final loadedLedger = await _loadLedgerEntriesFromFile();

    _customers = loadedCustomers;
    _customerGroups = loadedGroups;
    _loyaltyPrograms = loadedPrograms;
    _ledgerEntries = loadedLedger;

    // Ensure initialized flag is set
    if (!_initialized) {
      _initialized = true;
    }
  }

  static void clearData() {
    _customers.clear();
    _customerGroups.clear();
    _loyaltyPrograms.clear();
    _ledgerEntries.clear();
    _initialized = false;
  }

  // Customer CRUD
  static List<Customer> getCustomers() {
    if (!_initialized) {
      initializeSync();
    }
    return List.unmodifiable(_customers);
  }

  static Customer? getCustomerById(String id) {
    if (!_initialized) {
      initializeSync();
    }
    try {
      return _customers.firstWhere((c) => c.id == id);
    } catch (e) {
      return null;
    }
  }

  static Future<Customer> createCustomer(Customer customer,
      {String? userId}) async {
    await initialize();
    _customers.add(customer);
    await _saveCustomersToFile();

    // Log activity
    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'CRM',
        action: 'Created',
        entityType: 'Customer',
        entityId: customer.id,
        entityName: customer.name,
        details: 'Created customer: ${customer.name}',
      );
    }

    return customer;
  }

  static Future<Customer> updateCustomer(Customer customer,
      {String? userId}) async {
    await initialize();
    final index = _customers.indexWhere((c) => c.id == customer.id);
    if (index != -1) {
      final oldCustomer = _customers[index];
      _customers[index] = customer.copyWith(updatedAt: DateTime.now());
      await _saveCustomersToFile();

      // Log activity
      if (userId != null) {
        final currentUser = UserManagementService.getUserById(userId);
        final changes = <String, dynamic>{};
        if (oldCustomer.name != customer.name) {
          changes['name'] = '${oldCustomer.name} → ${customer.name}';
        }
        if (oldCustomer.email != customer.email) {
          changes['email'] =
              '${oldCustomer.email ?? 'N/A'} → ${customer.email ?? 'N/A'}';
        }
        if (oldCustomer.phone != customer.phone) {
          changes['phone'] =
              '${oldCustomer.phone ?? 'N/A'} → ${customer.phone ?? 'N/A'}';
        }

        await ActivityLogService.log(
          userId: userId,
          userName: currentUser?.fullName ?? currentUser?.username,
          module: 'CRM',
          action: 'Updated',
          entityType: 'Customer',
          entityId: customer.id,
          entityName: customer.name,
          details: 'Updated customer: ${customer.name}',
          changes: changes.isNotEmpty ? changes : null,
        );
      }

      return _customers[index];
    }
    throw Exception('Customer not found');
  }

  static Future<void> deleteCustomer(String id, {String? userId}) async {
    await initialize();
    final customer = getCustomerById(id);
    if (customer == null) {
      throw Exception('Customer not found');
    }

    // Check if customer has transactions (in a real system, you'd check sales, payments, etc.)
    final hasLedgerEntries = _ledgerEntries.any((e) => e.customerId == id);
    if (hasLedgerEntries) {
      throw Exception(
          'Cannot delete customer with existing transactions. Please archive instead.');
    }

    _customers.removeWhere((c) => c.id == id);
    await _saveCustomersToFile();

    // Log activity
    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'CRM',
        action: 'Deleted',
        entityType: 'Customer',
        entityId: id,
        entityName: customer.name,
        details: 'Deleted customer: ${customer.name}',
      );
    }
  }

  // Customer Group CRUD
  static List<CustomerGroup> getCustomerGroups() {
    if (!_initialized) {
      initializeSync();
    }
    return List.unmodifiable(_customerGroups);
  }

  static CustomerGroup? getCustomerGroupById(String id) {
    if (!_initialized) {
      initializeSync();
    }
    try {
      return _customerGroups.firstWhere((g) => g.id == id);
    } catch (e) {
      return null;
    }
  }

  static Future<CustomerGroup> createCustomerGroup(CustomerGroup group,
      {String? userId}) async {
    await initialize();
    _customerGroups.add(group);
    await _saveCustomerGroupsToFile();

    // Log activity
    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'CRM',
        action: 'Created',
        entityType: 'Customer Group',
        entityId: group.id,
        entityName: group.name,
        details: 'Created customer group: ${group.name}',
      );
    }

    return group;
  }

  static Future<CustomerGroup> updateCustomerGroup(CustomerGroup group,
      {String? userId}) async {
    await initialize();
    final index = _customerGroups.indexWhere((g) => g.id == group.id);
    if (index != -1) {
      _customerGroups[index] = group.copyWith(updatedAt: DateTime.now());
      await _saveCustomerGroupsToFile();

      // Log activity
      if (userId != null) {
        final currentUser = UserManagementService.getUserById(userId);
        await ActivityLogService.log(
          userId: userId,
          userName: currentUser?.fullName ?? currentUser?.username,
          module: 'CRM',
          action: 'Updated',
          entityType: 'Customer Group',
          entityId: group.id,
          entityName: group.name,
          details: 'Updated customer group: ${group.name}',
        );
      }

      return _customerGroups[index];
    }
    throw Exception('Customer group not found');
  }

  static Future<void> deleteCustomerGroup(String id, {String? userId}) async {
    await initialize();
    final group = getCustomerGroupById(id);
    if (group == null) {
      throw Exception('Customer group not found');
    }

    // Check if group has customers
    final hasCustomers = _customers.any((c) => c.customerGroupId == id);
    if (hasCustomers) {
      throw Exception(
          'Cannot delete customer group with assigned customers. Please reassign customers first.');
    }

    _customerGroups.removeWhere((g) => g.id == id);
    await _saveCustomerGroupsToFile();

    // Log activity
    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'CRM',
        action: 'Deleted',
        entityType: 'Customer Group',
        entityId: id,
        entityName: group.name,
        details: 'Deleted customer group: ${group.name}',
      );
    }
  }

  // Loyalty Program CRUD
  static List<LoyaltyProgram> getLoyaltyPrograms() {
    if (!_initialized) {
      initializeSync();
    }
    return List.unmodifiable(_loyaltyPrograms);
  }

  static LoyaltyProgram? getLoyaltyProgramById(String id) {
    if (!_initialized) {
      initializeSync();
    }
    try {
      return _loyaltyPrograms.firstWhere((p) => p.id == id);
    } catch (e) {
      return null;
    }
  }

  static Future<LoyaltyProgram> createLoyaltyProgram(LoyaltyProgram program,
      {String? userId}) async {
    await initialize();
    _loyaltyPrograms.add(program);
    await _saveLoyaltyProgramsToFile();

    // Log activity
    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'CRM',
        action: 'Created',
        entityType: 'Loyalty Program',
        entityId: program.id,
        entityName: program.name,
        details: 'Created loyalty program: ${program.name}',
      );
    }

    return program;
  }

  static Future<LoyaltyProgram> updateLoyaltyProgram(LoyaltyProgram program,
      {String? userId}) async {
    await initialize();
    final index = _loyaltyPrograms.indexWhere((p) => p.id == program.id);
    if (index != -1) {
      _loyaltyPrograms[index] = program.copyWith(updatedAt: DateTime.now());
      await _saveLoyaltyProgramsToFile();

      // Log activity
      if (userId != null) {
        final currentUser = UserManagementService.getUserById(userId);
        await ActivityLogService.log(
          userId: userId,
          userName: currentUser?.fullName ?? currentUser?.username,
          module: 'CRM',
          action: 'Updated',
          entityType: 'Loyalty Program',
          entityId: program.id,
          entityName: program.name,
          details: 'Updated loyalty program: ${program.name}',
        );
      }

      return _loyaltyPrograms[index];
    }
    throw Exception('Loyalty program not found');
  }

  static Future<void> deleteLoyaltyProgram(String id, {String? userId}) async {
    await initialize();
    final program = getLoyaltyProgramById(id);
    if (program == null) {
      throw Exception('Loyalty program not found');
    }

    // Check if program has customers
    final hasCustomers = _customers.any((c) => c.loyaltyProgramId == id);
    if (hasCustomers) {
      throw Exception(
          'Cannot delete loyalty program with assigned customers. Please reassign customers first.');
    }

    _loyaltyPrograms.removeWhere((p) => p.id == id);
    await _saveLoyaltyProgramsToFile();

    // Log activity
    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'CRM',
        action: 'Deleted',
        entityType: 'Loyalty Program',
        entityId: id,
        entityName: program.name,
        details: 'Deleted loyalty program: ${program.name}',
      );
    }
  }

  // Customer Ledger
  static List<CustomerLedgerEntry> getCustomerLedger(String customerId) {
    if (!_initialized) {
      initializeSync();
    }
    return _ledgerEntries.where((e) => e.customerId == customerId).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  // Sync ledger entries from sales for a customer (call this before getCustomerLedger)
  static Future<void> syncLedgerFromSales(
      String customerName, String customerId) async {
    try {
      await SalesManagementService.initialize();

      // Get all POS billings for this customer
      final posBillings = SalesManagementService.getPosBillings();
      for (final billing in posBillings) {
        if (billing.customerName != null &&
            billing.customerName!.toLowerCase() == customerName.toLowerCase()) {
          // Check if ledger entry already exists for this sale
          final existingEntry = _ledgerEntries.firstWhere(
            (e) =>
                e.customerId == customerId &&
                e.reference == billing.saleNumber &&
                e.type == 'Sale',
            orElse: () => CustomerLedgerEntry(
              id: '',
              customerId: '',
              date: DateTime.now(),
              type: '',
              balance: 0.0,
              createdAt: DateTime.now(),
            ),
          );

          if (existingEntry.id.isEmpty) {
            // Calculate balance: sum of all previous entries up to this date
            final previousEntries = _ledgerEntries
                .where((e) =>
                    e.customerId == customerId &&
                    e.date.isBefore(billing.createdAt))
                .toList();
            previousEntries.sort((a, b) => a.date.compareTo(b.date));
            double previousBalance = 0.0;
            for (final entry in previousEntries) {
              previousBalance = entry.balance;
            }
            final newBalance = previousBalance + billing.totalAmount;

            final ledgerEntry = CustomerLedgerEntry(
              id: 'cle_${billing.id}_${billing.createdAt.millisecondsSinceEpoch}',
              customerId: customerId,
              date: billing.createdAt,
              type: 'Sale',
              debit: billing.totalAmount,
              credit: 0.0,
              balance: newBalance,
              reference: billing.saleNumber,
              description: 'POS Sale - ${billing.saleNumber}',
              createdAt: billing.createdAt,
            );

            _ledgerEntries.add(ledgerEntry);
            // Recalculate balances for all subsequent entries
            _recalculateBalances(customerId);
          }
        }
      }

      // Get all sales invoices for this customer (excluding auto-generated from POS)
      final salesInvoices = SalesManagementService.getSalesInvoices();
      for (final invoice in salesInvoices) {
        // Skip invoices that were auto-generated from POS billings
        if (invoice.id.endsWith('_inv')) continue;

        if (invoice.customerName != null &&
            invoice.customerName!.toLowerCase() == customerName.toLowerCase()) {
          // Check if ledger entry already exists for this invoice
          final existingEntry = _ledgerEntries.firstWhere(
            (e) =>
                e.customerId == customerId &&
                e.reference == invoice.invoiceNumber &&
                e.type == 'Sale',
            orElse: () => CustomerLedgerEntry(
              id: '',
              customerId: '',
              date: DateTime.now(),
              type: '',
              balance: 0.0,
              createdAt: DateTime.now(),
            ),
          );

          if (existingEntry.id.isEmpty) {
            // Calculate balance: sum of all previous entries up to this date
            final previousEntries = _ledgerEntries
                .where((e) =>
                    e.customerId == customerId &&
                    e.date.isBefore(invoice.invoiceDate))
                .toList();
            previousEntries.sort((a, b) => a.date.compareTo(b.date));
            double previousBalance = 0.0;
            for (final entry in previousEntries) {
              previousBalance = entry.balance;
            }
            final newBalance = previousBalance + invoice.totalAmount;

            final ledgerEntry = CustomerLedgerEntry(
              id: 'cle_${invoice.id}_${invoice.invoiceDate.millisecondsSinceEpoch}',
              customerId: customerId,
              date: invoice.invoiceDate,
              type: 'Sale',
              debit: invoice.totalAmount,
              credit: 0.0,
              balance: newBalance,
              reference: invoice.invoiceNumber,
              description: 'Sales Invoice - ${invoice.invoiceNumber}',
              createdAt: invoice.invoiceDate,
            );

            _ledgerEntries.add(ledgerEntry);
            // Recalculate balances for all subsequent entries
            _recalculateBalances(customerId);
          }
        }
      }

      // Get all receipts (payments) for this customer
      final receipts = SalesManagementService.getReceipts();
      for (final receipt in receipts) {
        if ((receipt.customerId != null && receipt.customerId == customerId) ||
            (receipt.customerName != null &&
                receipt.customerName!.toLowerCase() ==
                    customerName.toLowerCase())) {
          // Only process completed receipts
          if (receipt.status.toLowerCase() != 'completed') continue;

          // Check if ledger entry already exists for this receipt
          final existingEntry = _ledgerEntries.firstWhere(
            (e) =>
                e.customerId == customerId &&
                e.reference == receipt.receiptNumber &&
                e.type == 'Payment',
            orElse: () => CustomerLedgerEntry(
              id: '',
              customerId: '',
              date: DateTime.now(),
              type: '',
              balance: 0.0,
              createdAt: DateTime.now(),
            ),
          );

          if (existingEntry.id.isEmpty) {
            // Calculate balance: sum of all previous entries up to this date
            final previousEntries = _ledgerEntries
                .where((e) =>
                    e.customerId == customerId &&
                    e.date.isBefore(receipt.paymentDate))
                .toList();
            previousEntries.sort((a, b) => a.date.compareTo(b.date));
            double previousBalance = 0.0;
            for (final entry in previousEntries) {
              previousBalance = entry.balance;
            }
            final newBalance =
                previousBalance - receipt.amount; // Credit reduces balance

            final ledgerEntry = CustomerLedgerEntry(
              id: 'cle_${receipt.id}_${receipt.paymentDate.millisecondsSinceEpoch}',
              customerId: customerId,
              date: receipt.paymentDate,
              type: 'Payment',
              debit: 0.0,
              credit: receipt.amount,
              balance: newBalance,
              reference: receipt.receiptNumber,
              description:
                  'Payment Receipt - ${receipt.receiptNumber} (${receipt.paymentMethod})',
              createdAt: receipt.paymentDate,
            );

            _ledgerEntries.add(ledgerEntry);
            // Recalculate balances for all subsequent entries
            _recalculateBalances(customerId);
          }
        }
      }

      // Get all sales returns for this customer
      final salesReturns = SalesManagementService.getSalesReturns();
      for (final salesReturn in salesReturns) {
        if ((salesReturn.customerId != null &&
                salesReturn.customerId == customerId) ||
            (salesReturn.customerName != null &&
                salesReturn.customerName!.toLowerCase() ==
                    customerName.toLowerCase())) {
          // Only process completed/approved returns
          if (salesReturn.status.toLowerCase() != 'completed' &&
              salesReturn.status.toLowerCase() != 'approved') {
            continue;
          }

          // Check if ledger entry already exists for this return
          final existingEntry = _ledgerEntries.firstWhere(
            (e) =>
                e.customerId == customerId &&
                e.reference == salesReturn.returnNumber &&
                e.type == 'Return',
            orElse: () => CustomerLedgerEntry(
              id: '',
              customerId: '',
              date: DateTime.now(),
              type: '',
              balance: 0.0,
              createdAt: DateTime.now(),
            ),
          );

          if (existingEntry.id.isEmpty) {
            // Calculate balance: sum of all previous entries up to this date
            final previousEntries = _ledgerEntries
                .where((e) =>
                    e.customerId == customerId &&
                    e.date.isBefore(salesReturn.createdAt))
                .toList();
            previousEntries.sort((a, b) => a.date.compareTo(b.date));
            double previousBalance = 0.0;
            for (final entry in previousEntries) {
              previousBalance = entry.balance;
            }
            final newBalance = previousBalance -
                salesReturn.totalAmount; // Credit reduces balance

            final ledgerEntry = CustomerLedgerEntry(
              id: 'cle_${salesReturn.id}_${salesReturn.createdAt.millisecondsSinceEpoch}',
              customerId: customerId,
              date: salesReturn.createdAt,
              type: 'Return',
              debit: 0.0,
              credit: salesReturn.totalAmount,
              balance: newBalance,
              reference: salesReturn.returnNumber,
              description:
                  'Sales Return - ${salesReturn.returnNumber} (${salesReturn.reason})',
              createdAt: salesReturn.createdAt,
            );

            _ledgerEntries.add(ledgerEntry);
            // Recalculate balances for all subsequent entries
            _recalculateBalances(customerId);
          }
        }
      }

      // Get payment entries/vouchers related to this customer
      // Check accounting transactions that might reference this customer
      await AccountManagementService.initialize();
      final transactions = AccountManagementService.getTransactions();
      for (final transaction in transactions) {
        // Check if transaction narration or reference contains customer name
        bool isCustomerRelated = false;

        // Check if narration contains customer name
        if (transaction.narration != null &&
            transaction.narration!
                .toLowerCase()
                .contains(customerName.toLowerCase())) {
          isCustomerRelated = true;
        }

        // Check if reference number contains customer name
        if (transaction.referenceNo != null &&
            transaction.referenceNo!
                .toLowerCase()
                .contains(customerName.toLowerCase())) {
          isCustomerRelated = true;
        }

        // Check if transaction references a POS Billing for this customer
        if (!isCustomerRelated &&
            transaction.referenceType == 'PosBilling' &&
            transaction.referenceId != null) {
          final posBilling = posBillings.firstWhere(
            (b) =>
                b.id == transaction.referenceId &&
                b.customerName != null &&
                b.customerName!.toLowerCase() == customerName.toLowerCase(),
            orElse: () => PosBilling(
              id: '',
              saleNumber: '',
              items: [],
              subtotal: 0.0,
              taxAmount: 0.0,
              discountAmount: 0.0,
              totalAmount: 0.0,
              paymentMethod: '',
              status: '',
              createdAt: DateTime.now(),
              createdBy: '',
            ),
          );
          if (posBilling.id.isNotEmpty) {
            isCustomerRelated = true;
          }
        }

        // Check if transaction references a Sales Invoice for this customer
        if (!isCustomerRelated &&
            transaction.referenceType == 'SalesInvoice' &&
            transaction.referenceId != null) {
          final salesInvoice = salesInvoices.firstWhere(
            (inv) =>
                inv.id == transaction.referenceId &&
                inv.customerName != null &&
                inv.customerName!.toLowerCase() == customerName.toLowerCase(),
            orElse: () => SalesInvoice(
              id: '',
              invoiceNumber: '',
              items: [],
              subtotal: 0.0,
              taxAmount: 0.0,
              discountAmount: 0.0,
              shippingAmount: 0.0,
              totalAmount: 0.0,
              invoiceDate: DateTime.now(),
              dueDate: DateTime.now(),
              status: '',
              createdAt: DateTime.now(),
              createdBy: '',
            ),
          );
          if (salesInvoice.id.isNotEmpty) {
            isCustomerRelated = true;
          }
        }

        if (isCustomerRelated) {
          // Get payment entries for this transaction
          final paymentEntries =
              AccountManagementService.getPaymentsByTransactionId(
                  transaction.id);
          for (final paymentEntry in paymentEntries) {
            // Only process credit entries (payments received from customer)
            if (paymentEntry.creditAmount > 0) {
              // Check if ledger entry already exists for this payment entry
              final existingEntry = _ledgerEntries.firstWhere(
                (e) =>
                    e.customerId == customerId &&
                    e.reference == transaction.voucherNo &&
                    e.type == 'Voucher',
                orElse: () => CustomerLedgerEntry(
                  id: '',
                  customerId: '',
                  date: DateTime.now(),
                  type: '',
                  balance: 0.0,
                  createdAt: DateTime.now(),
                ),
              );

              if (existingEntry.id.isEmpty) {
                // Calculate balance: sum of all previous entries up to this date
                final previousEntries = _ledgerEntries
                    .where((e) =>
                        e.customerId == customerId &&
                        e.date.isBefore(transaction.voucherDate))
                    .toList();
                previousEntries.sort((a, b) => a.date.compareTo(b.date));
                double previousBalance = 0.0;
                for (final entry in previousEntries) {
                  previousBalance = entry.balance;
                }
                final newBalance = previousBalance -
                    paymentEntry.creditAmount; // Credit reduces balance

                final ledgerEntry = CustomerLedgerEntry(
                  id: 'cle_${paymentEntry.id}_${transaction.voucherDate.millisecondsSinceEpoch}',
                  customerId: customerId,
                  date: transaction.voucherDate,
                  type: 'Voucher',
                  debit: 0.0,
                  credit: paymentEntry.creditAmount,
                  balance: newBalance,
                  reference: transaction.voucherNo,
                  description: transaction.narration ??
                      'Payment Voucher - ${transaction.voucherNo}',
                  createdAt: transaction.voucherDate,
                );

                _ledgerEntries.add(ledgerEntry);
                // Recalculate balances for all subsequent entries
                _recalculateBalances(customerId);
              }
            }
          }
        }
      }

      // Save updated ledger entries
      await _saveLedgerEntriesToFile();
    } catch (e) {
      // Ignore errors
      if (kDebugMode) {
        print('Error syncing ledger from sales: $e');
      }
    }
  }

  // Recalculate balances for all entries of a customer (after adding new entry)
  static void _recalculateBalances(String customerId) {
    final entries =
        _ledgerEntries.where((e) => e.customerId == customerId).toList();
    entries.sort((a, b) => a.date.compareTo(b.date));

    double runningBalance = 0.0;
    for (var i = 0; i < entries.length; i++) {
      runningBalance = runningBalance + entries[i].debit - entries[i].credit;
      final index = _ledgerEntries.indexWhere((e) => e.id == entries[i].id);
      if (index != -1) {
        _ledgerEntries[index] = entries[i].copyWith(balance: runningBalance);
      }
    }
  }

  static Future<CustomerLedgerEntry> addLedgerEntry(
      CustomerLedgerEntry entry) async {
    await initialize();
    _ledgerEntries.add(entry);
    await _saveLedgerEntriesToFile();
    return entry;
  }

  // Helper methods
  static int getCustomerCountByGroup(String groupId) {
    return _customers.where((c) => c.customerGroupId == groupId).length;
  }

  static int getCustomerCountByLoyaltyProgram(String programId) {
    return _customers.where((c) => c.loyaltyProgramId == programId).length;
  }

  // Calculate customer statistics from sales at runtime
  static Future<Map<String, dynamic>> calculateCustomerStatistics(
      String customerName) async {
    await initialize();

    double totalPurchases = 0.0;
    int totalPoints = 0;
    DateTime? lastPurchaseDate;

    try {
      // Initialize sales service
      await SalesManagementService.initialize();

      // Get all POS billings for this customer
      final posBillings = SalesManagementService.getPosBillings();
      for (final billing in posBillings) {
        if (billing.customerName != null &&
            billing.customerName!.toLowerCase() == customerName.toLowerCase()) {
          totalPurchases += billing.totalAmount;

          if (lastPurchaseDate == null ||
              billing.createdAt.isAfter(lastPurchaseDate)) {
            lastPurchaseDate = billing.createdAt;
          }
        }
      }

      // Get all sales invoices for this customer (excluding auto-generated from POS)
      final salesInvoices = SalesManagementService.getSalesInvoices();
      for (final invoice in salesInvoices) {
        // Skip invoices that were auto-generated from POS billings
        if (invoice.id.endsWith('_inv')) continue;

        if (invoice.customerName != null &&
            invoice.customerName!.toLowerCase() == customerName.toLowerCase()) {
          totalPurchases += invoice.totalAmount;

          if (lastPurchaseDate == null ||
              invoice.invoiceDate.isAfter(lastPurchaseDate)) {
            lastPurchaseDate = invoice.invoiceDate;
          }
        }
      }

      // Calculate loyalty points based on customer's loyalty program
      final customer = _customers.firstWhere(
        (c) => c.name.toLowerCase() == customerName.toLowerCase(),
        orElse: () => Customer(
          id: '',
          name: '',
          createdAt: DateTime.now(),
        ),
      );

      if (customer.id.isNotEmpty && customer.loyaltyProgramId != null) {
        final loyaltyProgram =
            getLoyaltyProgramById(customer.loyaltyProgramId!);
        if (loyaltyProgram != null && loyaltyProgram.isActive) {
          totalPoints =
              (totalPurchases * loyaltyProgram.pointsPerDollar).round();
        }
      }
    } catch (e) {
      // Return zeros if error
    }

    return {
      'totalPurchases': totalPurchases,
      'loyaltyPoints': totalPoints,
      'lastPurchaseDate': lastPurchaseDate,
    };
  }

  // Add ledger entry from sale (totalPurchases and loyaltyPoints are calculated at runtime)
  static Future<void> updateCustomerFromSale({
    required String customerName,
    required double saleAmount,
    required DateTime saleDate,
    String? saleReference,
    String? userId,
  }) async {
    await initialize();

    // Find customer by name (case-insensitive)
    final customer = _customers.firstWhere(
      (c) => c.name.toLowerCase() == customerName.toLowerCase(),
      orElse: () => Customer(
        id: '',
        name: '',
        createdAt: DateTime.now(),
      ),
    );

    if (customer.id.isEmpty) {
      // Customer not found, skip update
      return;
    }

    // Add ledger entry for the sale
    final previousEntries = getCustomerLedger(customer.id);
    final previousBalance =
        previousEntries.isNotEmpty ? previousEntries.first.balance : 0.0;
    final newBalance = previousBalance + saleAmount;

    final ledgerEntry = CustomerLedgerEntry(
      id: 'cle_${DateTime.now().millisecondsSinceEpoch}',
      customerId: customer.id,
      date: saleDate,
      type: 'Sale',
      debit: saleAmount,
      credit: 0.0,
      balance: newBalance,
      reference: saleReference,
      description: 'POS Sale - ${saleReference ?? 'N/A'}',
      createdAt: DateTime.now(),
    );

    await addLedgerEntry(ledgerEntry);

    // Log activity
    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'CRM',
        action: 'Updated',
        entityType: 'Customer Ledger',
        entityId: customer.id,
        entityName: customer.name,
        details:
            'Added sale to customer ledger: ${saleAmount.toStringAsFixed(2)}',
      );
    }
  }
}
