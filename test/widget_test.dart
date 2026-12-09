import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:point_of_sale/models/account.dart';
import 'package:point_of_sale/models/account_category.dart';
import 'package:point_of_sale/models/account_group.dart';
import 'package:point_of_sale/models/activity_log.dart';
import 'package:point_of_sale/models/app_settings.dart';
import 'package:point_of_sale/models/category.dart';
import 'package:point_of_sale/models/company_profile.dart';
import 'package:point_of_sale/models/customer.dart';
import 'package:point_of_sale/models/customer_group.dart';
import 'package:point_of_sale/models/customer_ledger_entry.dart';
import 'package:point_of_sale/models/loyalty_program.dart';
import 'package:point_of_sale/models/payment_method.dart';
import 'package:point_of_sale/models/permission.dart';
import 'package:point_of_sale/models/pos_billing.dart';
import 'package:point_of_sale/models/product.dart';
import 'package:point_of_sale/models/receipt.dart';
import 'package:point_of_sale/models/role.dart';
import 'package:point_of_sale/models/sales_invoice.dart';
import 'package:point_of_sale/models/sales_return.dart';
import 'package:point_of_sale/models/stock_adjustment.dart';
import 'package:point_of_sale/models/stock_transfer.dart';
import 'package:point_of_sale/models/system_configuration.dart';
import 'package:point_of_sale/models/tax.dart';
import 'package:point_of_sale/models/user.dart';
import 'package:point_of_sale/models/warehouse.dart';
import 'package:point_of_sale/providers/auth_provider.dart';
import 'package:point_of_sale/providers/session_provider.dart';
import 'package:point_of_sale/server/database_file_service.dart';
import 'package:point_of_sale/services/user_management_service.dart';
import 'package:point_of_sale/utils/app_paths.dart';

/// Every array file in lib/database and the model that must parse it.
final Map<String, dynamic Function(Map<String, dynamic>)> arrayFiles = {
  'accounts.json': Account.fromJson,
  'account_categories.json': AccountCategory.fromJson,
  'account_groups.json': AccountGroup.fromJson,
  'activity_logs.json': ActivityLog.fromJson,
  'categories.json': Category.fromJson,
  'customers.json': Customer.fromJson,
  'customer_groups.json': CustomerGroup.fromJson,
  'customer_ledger.json': CustomerLedgerEntry.fromJson,
  'loyalty_programs.json': LoyaltyProgram.fromJson,
  'payment_methods.json': PaymentMethod.fromJson,
  'permissions.json': Permission.fromJson,
  'pos_billings.json': PosBilling.fromJson,
  'products.json': Product.fromJson,
  'receipts.json': Receipt.fromJson,
  'roles.json': Role.fromJson,
  'sales_invoices.json': SalesInvoice.fromJson,
  'sales_returns.json': SalesReturn.fromJson,
  'stock_adjustments.json': StockAdjustment.fromJson,
  'stock_transfers.json': StockTransfer.fromJson,
  'system_configuration.json': SystemConfiguration.fromJson,
  'taxes.json': Tax.fromJson,
  'users.json': User.fromJson,
  'warehouses.json': Warehouse.fromJson,
};

final Map<String, dynamic Function(Map<String, dynamic>)> objectFiles = {
  'company_profile.json': CompanyProfile.fromJson,
  'settings.json': AppSettings.fromJson,
};

final sourceDb = Directory('lib/database');

/// Copies lib/database into a temp root so tests never modify real data.
Future<Directory> makeSandbox() async {
  final root = await Directory.systemTemp.createTemp('pos_test_');
  final db = Directory('${root.path}/lib/database')
    ..createSync(recursive: true);
  for (final f in sourceDb.listSync().whereType<File>()) {
    f.copySync('${db.path}/${f.uri.pathSegments.last}');
  }
  return root;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Database JSON files', () {
    for (final entry in arrayFiles.entries) {
      test('${entry.key} parses into models and round-trips', () {
        final file = File('${sourceDb.path}/${entry.key}');
        expect(file.existsSync(), isTrue, reason: '${entry.key} missing');
        final raw = file.readAsStringSync();
        if (raw.trim().isEmpty) return;
        final list = jsonDecode(raw) as List;
        for (final item in list) {
          final model = entry.value(item as Map<String, dynamic>);
          // toJson must produce something that parses back again.
          final back = jsonDecode(jsonEncode((model as dynamic).toJson()));
          expect(
              () => entry.value(back as Map<String, dynamic>), returnsNormally);
        }
      });
    }

    for (final entry in objectFiles.entries) {
      test('${entry.key} parses into its model', () {
        final file = File('${sourceDb.path}/${entry.key}');
        expect(file.existsSync(), isTrue);
        final map = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        expect(() => entry.value(map), returnsNormally);
      });
    }

    test('every user references an existing role', () {
      final users =
          (jsonDecode(File('${sourceDb.path}/users.json').readAsStringSync())
                  as List)
              .map((e) => User.fromJson(e))
              .toList();
      final roleIds =
          (jsonDecode(File('${sourceDb.path}/roles.json').readAsStringSync())
                  as List)
              .map((e) => Role.fromJson(e).id)
              .toSet();
      expect(users, isNotEmpty);
      for (final u in users) {
        expect(roleIds, contains(u.roleId), reason: 'user ${u.username}');
      }
    });
  });

  group('Login and session (sandboxed data)', () {
    late Directory sandbox;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      sandbox = await makeSandbox();
      AppPaths.setRootForTesting(sandbox);
      DatabaseFileService.clearCache();
      UserManagementService.clearData();
    });

    tearDown(() async {
      AppPaths.setRootForTesting(null);
      DatabaseFileService.clearCache();
      UserManagementService.clearData();
      await sandbox.delete(recursive: true);
    });

    Future<AuthProvider> makeAuth() async {
      final session = SessionProvider();
      final auth = AuthProvider()..setSessionProvider(session);
      // Let the constructor's async session load complete.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return auth;
    }

    test('active user from users.json can log in and log out', () async {
      final users =
          (jsonDecode(File('${sourceDb.path}/users.json').readAsStringSync())
                  as List)
              .map((e) => User.fromJson(e))
              .where((u) => u.isActive)
              .toList();
      expect(users, isNotEmpty);
      final user = users.first;

      final auth = await makeAuth();
      expect(await auth.login(user.username, user.password), isTrue);
      expect(auth.isAuthenticated, isTrue);
      expect(auth.username, user.username);

      await auth.logout();
      expect(auth.isAuthenticated, isFalse);
    });

    test('wrong password, unknown user and empty input are rejected', () async {
      final auth = await makeAuth();
      expect(await auth.login('admin', 'definitely-wrong'), isFalse);
      expect(await auth.login('no_such_user', 'x'), isFalse);
      expect(await auth.login('', ''), isFalse);
      expect(auth.isAuthenticated, isFalse);
    });

    test('data saves go to the sandbox, not the project folder', () async {
      final before = File('${sourceDb.path}/users.json').readAsStringSync();
      await DatabaseFileService.saveJsonArray<Map<String, dynamic>>(
          'users.json', [], (m) => m);
      expect(File('${sandbox.path}/lib/database/users.json').readAsStringSync(),
          '[]');
      expect(File('${sourceDb.path}/users.json').readAsStringSync(), before);
    });
  });

  group('AppPaths seeding (mobile / installed builds)', () {
    test('copies bundled database assets into an empty data folder', () async {
      final root = await Directory.systemTemp.createTemp('pos_seed_');
      AppPaths.setRootForTesting(root);
      try {
        await AppPaths.seedDatabaseFromAssets();
        for (final name in [...arrayFiles.keys, ...objectFiles.keys]) {
          expect(
              File('${AppPaths.databaseDir.path}/$name').existsSync(), isTrue,
              reason: '$name not seeded');
        }

        // Existing files must not be overwritten on later launches.
        final users = File('${AppPaths.databaseDir.path}/users.json');
        users.writeAsStringSync('[]');
        await AppPaths.seedDatabaseFromAssets();
        expect(users.readAsStringSync(), '[]');
      } finally {
        AppPaths.setRootForTesting(null);
        await root.delete(recursive: true);
      }
    });
  });
}
