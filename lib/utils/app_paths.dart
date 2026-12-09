import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:flutter/services.dart' show AssetManifest, rootBundle;
import 'package:path_provider/path_provider.dart';

/// Resolves the writable root folder used for local data
/// (`lib/database`, `lib/backups`, `assets/images/company`).
///
/// * During development on desktop (`flutter run` from the project folder)
///   the project folder itself is used, so `lib/database/*.json` is edited
///   in place exactly as before.
/// * On mobile, and for installed/release desktop builds where the working
///   directory is not the project, the app's private support directory is
///   used instead. On first launch it is seeded with the JSON files that are
///   bundled as assets under `lib/database/`.
class AppPaths {
  AppPaths._();

  static const String databaseAssetPrefix = 'lib/database/';

  static Directory? _root;

  /// Root directory. Falls back to [Directory.current] if [init] has not run
  /// (e.g. in unit tests).
  static Directory get root => _root ?? Directory.current;

  static String get rootPath => root.path;

  static Directory get databaseDir => Directory('$rootPath/lib/database');

  static Directory get backupsDir => Directory('$rootPath/lib/backups');

  static Directory get companyImagesDir =>
      Directory('$rootPath/assets/images/company');

  /// Overrides the root folder (used by tests).
  static void setRootForTesting(Directory? dir) => _root = dir;

  /// Must be called once in `main()` after
  /// `WidgetsFlutterBinding.ensureInitialized()`.
  static Future<void> init() async {
    if (kIsWeb) return;

    final isDesktop =
        Platform.isWindows || Platform.isLinux || Platform.isMacOS;
    final projectDb = Directory('${Directory.current.path}/lib/database');

    if (isDesktop && await projectDb.exists()) {
      _root = Directory.current;
      return;
    }

    try {
      _root = await getApplicationSupportDirectory();
    } catch (e) {
      debugPrint('AppPaths: falling back to current directory ($e)');
      _root = Directory.current;
      return;
    }

    await seedDatabaseFromAssets();
  }

  /// Copies bundled `lib/database/*.json` assets into the writable database
  /// folder, without overwriting files that already exist.
  static Future<void> seedDatabaseFromAssets() async {
    try {
      final dbDir = databaseDir;
      if (!await dbDir.exists()) {
        await dbDir.create(recursive: true);
      }

      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final assets = manifest.listAssets().where(
          (a) => a.startsWith(databaseAssetPrefix) && a.endsWith('.json'));

      for (final asset in assets) {
        final name = asset.substring(databaseAssetPrefix.length);
        if (name.contains('/')) continue;
        final target = File('${dbDir.path}/$name');
        if (await target.exists()) continue;
        final contents = await rootBundle.loadString(asset);
        await target.writeAsString(contents);
      }
    } catch (e) {
      debugPrint('AppPaths: failed to seed database ($e)');
    }
  }
}
