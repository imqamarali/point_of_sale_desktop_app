import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:point_of_sale/providers/navigation_provider.dart';
import 'package:point_of_sale/providers/session_provider.dart';
import 'package:point_of_sale/screens/dashboard_content.dart';
import 'package:point_of_sale/server/database_file_service.dart';
import 'package:point_of_sale/utils/app_paths.dart';

Future<Directory> makeSandbox() async {
  final root = await Directory.systemTemp.createTemp('pos_dash_');
  final db = Directory('${root.path}/lib/database')
    ..createSync(recursive: true);
  for (final f in Directory('lib/database').listSync().whereType<File>()) {
    f.copySync('${db.path}/${f.uri.pathSegments.last}');
  }
  return root;
}

void main() {
  late Directory sandbox;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    sandbox = await makeSandbox();
    AppPaths.setRootForTesting(sandbox);
    DatabaseFileService.clearCache();
  });

  tearDown(() async {
    AppPaths.setRootForTesting(null);
    DatabaseFileService.clearCache();
    await sandbox.delete(recursive: true);
  });

  for (final size in const [
    Size(1600, 1000),
    Size(1000, 900),
    Size(800, 1000),
    Size(390, 844)
  ]) {
    testWidgets('dashboard renders without overflow at ${size.width}px',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final nav = NavigationProvider();
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SessionProvider()),
          ChangeNotifierProvider.value(value: nav),
        ],
        child: const MaterialApp(home: Scaffold(body: DashboardContent())),
      ));

      // Let real file I/O finish, then settle frames.
      for (var i = 0;
          i < 60 && find.text('Sales vs Returns').evaluate().isEmpty;
          i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('SALES'), findsOneWidget);
      expect(find.text('STOCK VALUE'), findsOneWidget);
      expect(find.text('Action queues'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Period selector switches to "Today" (hourly chart caption).
      await tester.tap(find.text('This Month'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Today').last);
      await tester.pumpAndSettle();
      expect(find.text('hour by hour'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Products tile navigates to the products screen.
      await tester.ensureVisible(find.text('Products').first);
      await tester.tap(find.text('Products').first);
      await tester.pump();
      expect(nav.currentRoute, '/inventory/products');
    });
  }
}
