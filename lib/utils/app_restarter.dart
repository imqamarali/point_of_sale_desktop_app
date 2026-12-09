import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../server/database_file_service.dart';
import '../services/user_management_service.dart';

/// Wraps the app so it can be torn down and rebuilt from scratch
/// (used on platforms where the process cannot relaunch itself).
class RestartScope extends StatefulWidget {
  final Widget child;
  const RestartScope({super.key, required this.child});

  static void restart(BuildContext context) =>
      context.findAncestorStateOfType<_RestartScopeState>()?._restart();

  @override
  State<RestartScope> createState() => _RestartScopeState();
}

class _RestartScopeState extends State<RestartScope> {
  Key _key = UniqueKey();

  void _restart() => setState(() => _key = UniqueKey());

  @override
  Widget build(BuildContext context) =>
      KeyedSubtree(key: _key, child: widget.child);
}

class AppRestarter {
  AppRestarter._();

  static bool get _isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  /// Closes the app and starts it again.
  ///
  /// Desktop: launches a new copy of the executable, then exits this one.
  /// Mobile/web: clears cached data and rebuilds the whole widget tree.
  static Future<void> restart(BuildContext context) async {
    if (_isDesktop) {
      try {
        await Process.start(
          Platform.resolvedExecutable,
          const [],
          workingDirectory: Directory.current.path,
          mode: ProcessStartMode.detached,
        );
        exit(0);
      } catch (e) {
        debugPrint('Restart via relaunch failed, doing in-app restart: $e');
      }
    }

    DatabaseFileService.clearCache();
    UserManagementService.clearData();
    if (context.mounted) RestartScope.restart(context);
  }
}
