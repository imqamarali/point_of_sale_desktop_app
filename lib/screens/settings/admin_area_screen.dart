import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/settings_provider.dart';
import '../../server/database_file_service.dart';
import '../../widgets/custom_dialog.dart';
import '../../utils/app_paths.dart';

class AdminAreaScreen extends StatefulWidget {
  const AdminAreaScreen({super.key});

  /// Static method to show database configuration dialog from anywhere
  static Future<void> showDatabaseConfigurationDialog(
    BuildContext context,
  ) async {
    final settingsProvider =
        Provider.of<SettingsProvider>(context, listen: false);
    final currentSettings = settingsProvider.settings;

    // Call the implementation with null settingsProvider (will be fetched inside)
    await _AdminAreaScreenState._showDatabaseConfigurationImpl(
      context,
      currentSettings,
      null, // Will be fetched from Provider inside
      null, // No callback for global access
    );
  }

  @override
  State<AdminAreaScreen> createState() => _AdminAreaScreenState();
}

class _AdminAreaScreenState extends State<AdminAreaScreen> {
  List<Map<String, dynamic>> _databaseFiles = [];
  bool _isLoading = true;
  String _databasePath = '';

  @override
  void initState() {
    super.initState();
    _loadDatabaseInfo();
  }

  Future<void> _loadDatabaseInfo() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Check if using local or API source
      final settingsProvider =
          Provider.of<SettingsProvider>(context, listen: false);
      final settings = settingsProvider.settings;

      if (settings.databaseSourceType == 'api') {
        // For API source, fetch files from API
        final apiBaseUrl = settings.databaseApiBaseUrl ?? '';
        final appId = settings.appId;
        _databasePath =
            apiBaseUrl.isNotEmpty ? '$apiBaseUrl/$appId' : 'API not configured';

        if (apiBaseUrl.isEmpty || appId.isEmpty) {
          if (mounted) {
            setState(() {
              _databaseFiles = [];
              _isLoading = false;
            });
          }
          return;
        }

        // List of known database files to check
        final knownFiles = [
          'users.json',
          'roles.json',
          'permissions.json',
          'settings.json',
          'company_profile.json',
          'activity_logs.json',
          'products.json',
          'categories.json',
          'warehouses.json',
          'stock_adjustments.json',
          'stock_transfers.json',
          'pos_billings.json',
          'sales_invoices.json',
          'sales_returns.json',
          'receipts.json',
          'account_groups.json',
          'account_categories.json',
          'accounts.json',
          'chart_of_accounts.json',
          'accounting_transactions.json',
          'payment_entries.json',
          'customers.json',
          'customer_groups.json',
          'loyalty_programs.json',
          'customer_ledger.json',
          'taxes.json',
          'payment_methods.json',
        ];

        final List<Map<String, dynamic>> fileInfoList = [];

        // Fetch each file from API to get its info
        for (final fileName in knownFiles) {
          try {
            final fileUrl = '$apiBaseUrl/$appId/$fileName';
            final uri = Uri.parse(fileUrl);

            final client = HttpClient();
            final request = await client.getUrl(uri).timeout(
                  const Duration(seconds: 5),
                );

            if (settings.databaseApiKey != null &&
                settings.databaseApiKey!.isNotEmpty) {
              request.headers.add('X-API-Key', settings.databaseApiKey!);
            }
            request.headers.add('Content-Type', 'application/json');

            final response = await request.close().timeout(
                  const Duration(seconds: 5),
                );

            if (response.statusCode == 200) {
              // Read response body
              final responseBody =
                  await response.transform(utf8.decoder).join();
              final fileSize = utf8.encode(responseBody).length;

              // Parse JSON to count records
              int recordCount = 0;
              try {
                if (responseBody.trim().isNotEmpty) {
                  final jsonData = json.decode(responseBody);
                  if (jsonData is List) {
                    recordCount = jsonData.length;
                  } else if (jsonData is Map) {
                    recordCount = 1; // Single object counts as 1 record
                  }
                }
              } catch (e) {
                // If JSON is invalid, record count stays 0
                recordCount = 0;
              }

              fileInfoList.add({
                'fileName': fileName,
                'filePath': fileUrl,
                'fileSize': fileSize,
                'recordCount': recordCount,
              });
            }
          } catch (e) {
            // Skip files that can't be accessed or don't exist
            continue;
          }
        }

        // Sort files by name first, then by record count
        fileInfoList.sort((a, b) {
          final nameCompare =
              (a['fileName'] as String).compareTo(b['fileName'] as String);
          if (nameCompare != 0) return nameCompare;
          // If names are equal, sort by record count (descending)
          final recordA = a['recordCount'] as int;
          final recordB = b['recordCount'] as int;
          return recordB.compareTo(recordA);
        });

        if (mounted) {
          setState(() {
            _databaseFiles = fileInfoList;
            _isLoading = false;
          });
        }
        return;
      }

      // Local mode: read files directly from database directory
      // On web, can't access file system - show message
      if (kIsWeb) {
        if (mounted) {
          setState(() {
            _databaseFiles = [];
            _databasePath =
                'Web Platform - Local file system access not available. Use API mode.';
            _isLoading = false;
          });
        }
        return;
      }

      String databasePath;
      if (settings.databaseLocalPath != null &&
          settings.databaseLocalPath!.isNotEmpty) {
        databasePath = settings.databaseLocalPath!;
      } else {
        // Use default path: lib/database relative to current directory
        final currentDir = AppPaths.root;
        databasePath = '${currentDir.path}/lib/database';
      }

      _databasePath = databasePath;

      try {
        final databaseDir = Directory(databasePath);
        if (!await databaseDir.exists()) {
          if (mounted) {
            setState(() {
              _databaseFiles = [];
              _isLoading = false;
            });
          }
          return;
        }

        // List all JSON files in the directory
        final List<FileSystemEntity> entities = databaseDir.listSync();
        final List<Map<String, dynamic>> fileInfoList = [];

        for (final entity in entities) {
          if (entity is File && entity.path.endsWith('.json')) {
            try {
              final fileName = entity.path.split(Platform.pathSeparator).last;
              final fileSize = await entity.length();
              final contents = await entity.readAsString();

              // Parse JSON to count records
              int recordCount = 0;
              try {
                if (contents.trim().isNotEmpty) {
                  final jsonData = json.decode(contents);
                  if (jsonData is List) {
                    recordCount = jsonData.length;
                  } else if (jsonData is Map) {
                    recordCount = 1; // Single object counts as 1 record
                  }
                }
              } catch (e) {
                // If JSON is invalid, record count stays 0
                recordCount = 0;
              }

              fileInfoList.add({
                'fileName': fileName,
                'filePath': entity.path,
                'fileSize': fileSize,
                'recordCount': recordCount,
              });
            } catch (e) {
              // Skip files that can't be read
              continue;
            }
          }
        }

        // Sort files by name first, then by record count
        fileInfoList.sort((a, b) {
          final nameCompare =
              (a['fileName'] as String).compareTo(b['fileName'] as String);
          if (nameCompare != 0) return nameCompare;
          // If names are equal, sort by record count (descending)
          final recordA = a['recordCount'] as int;
          final recordB = b['recordCount'] as int;
          return recordB.compareTo(recordA);
        });

        if (mounted) {
          setState(() {
            _databaseFiles = fileInfoList;
            _isLoading = false;
          });
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            _databaseFiles = [];
            _databasePath = 'Error: $e';
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    } else if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(2)} KB';
    } else {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
    }
  }

  String _getFileDisplayName(String fileName) {
    // Convert snake_case or kebab-case to Title Case
    return fileName
        .replaceAll('.json', '')
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .split(' ')
        .map((word) => word.isEmpty
            ? ''
            : word[0].toUpperCase() + word.substring(1).toLowerCase())
        .join(' ');
  }

  IconData _getFileIcon(String fileName) {
    if (fileName.contains('user') || fileName.contains('role')) {
      return Icons.people;
    } else if (fileName.contains('product') || fileName.contains('inventory')) {
      return Icons.inventory;
    } else if (fileName.contains('sale') || fileName.contains('billing')) {
      return Icons.receipt;
    } else if (fileName.contains('account')) {
      return Icons.account_balance;
    } else if (fileName.contains('customer') || fileName.contains('crm')) {
      return Icons.contacts;
    } else if (fileName.contains('activity') || fileName.contains('log')) {
      return Icons.history;
    } else if (fileName.contains('setting') || fileName.contains('config')) {
      return Icons.settings;
    } else {
      return Icons.storage;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      color: theme.scaffoldBackgroundColor,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 1200;
              final isMedium = constraints.maxWidth >= 800;

              if (isWide) {
                // Wide screen: All in one row
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title
                    Row(
                      children: [
                        Icon(Icons.admin_panel_settings,
                            size: 28, color: theme.primaryColor),
                        const SizedBox(width: 12),
                        Text(
                          'Admin Area',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: theme.textTheme.headlineMedium?.color,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    // Summary Stats
                    Flexible(
                      flex: 2,
                      child: Row(
                        children: [
                          Expanded(
                            child: _buildStatCard(
                              theme,
                              '${_databaseFiles.length} Files',
                              Icons.insert_drive_file,
                              Colors.blue,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildStatCard(
                              theme,
                              '${_databaseFiles.fold<int>(0, (sum, file) => sum + (file['recordCount'] as int))} Records',
                              Icons.list_alt,
                              Colors.green,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildStatCard(
                              theme,
                              _formatBytes(_databaseFiles.fold<int>(
                                  0,
                                  (sum, file) =>
                                      sum + (file['fileSize'] as int))),
                              Icons.storage,
                              Colors.orange,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    IconButton(
                      onPressed: _showDatabaseConfiguration,
                      icon: const Icon(Icons.settings),
                      tooltip: 'Database Configuration',
                    ),
                    IconButton(
                      onPressed: _loadDatabaseInfo,
                      icon: const Icon(Icons.refresh),
                      tooltip: 'Refresh',
                    ),
                  ],
                );
              } else if (isMedium) {
                // Medium screen: Title and refresh on top, stats below
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.admin_panel_settings,
                                size: 28, color: theme.primaryColor),
                            const SizedBox(width: 12),
                            Text(
                              'Admin Area',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: theme.textTheme.headlineMedium?.color,
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          onPressed: _showDatabaseConfiguration,
                          icon: const Icon(Icons.settings),
                          tooltip: 'Database Configuration',
                        ),
                        IconButton(
                          onPressed: _loadDatabaseInfo,
                          icon: const Icon(Icons.refresh),
                          tooltip: 'Refresh',
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _buildStatCard(
                            theme,
                            '${_databaseFiles.length} Files',
                            Icons.insert_drive_file,
                            Colors.blue,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildStatCard(
                            theme,
                            '${_databaseFiles.fold<int>(0, (sum, file) => sum + (file['recordCount'] as int))} Records',
                            Icons.list_alt,
                            Colors.green,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildStatCard(
                            theme,
                            _formatBytes(_databaseFiles.fold<int>(
                                0,
                                (sum, file) =>
                                    sum + (file['fileSize'] as int))),
                            Icons.storage,
                            Colors.orange,
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              } else {
                // Small screen: Stacked layout
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.admin_panel_settings,
                                size: 24, color: theme.primaryColor),
                            const SizedBox(width: 8),
                            Text(
                              'Admin Area',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w600,
                                color: theme.textTheme.headlineMedium?.color,
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          onPressed: _showDatabaseConfiguration,
                          icon: const Icon(Icons.settings, size: 20),
                          tooltip: 'Database Configuration',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                        IconButton(
                          onPressed: _loadDatabaseInfo,
                          icon: const Icon(Icons.refresh, size: 20),
                          tooltip: 'Refresh',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        SizedBox(
                          width: (constraints.maxWidth - 16) / 3,
                          child: _buildStatCard(
                            theme,
                            '${_databaseFiles.length} Files',
                            Icons.insert_drive_file,
                            Colors.blue,
                          ),
                        ),
                        SizedBox(
                          width: (constraints.maxWidth - 16) / 3,
                          child: _buildStatCard(
                            theme,
                            '${_databaseFiles.fold<int>(0, (sum, file) => sum + (file['recordCount'] as int))} Records',
                            Icons.list_alt,
                            Colors.green,
                          ),
                        ),
                        SizedBox(
                          width: (constraints.maxWidth - 16) / 3,
                          child: _buildStatCard(
                            theme,
                            _formatBytes(_databaseFiles.fold<int>(
                                0,
                                (sum, file) =>
                                    sum + (file['fileSize'] as int))),
                            Icons.storage,
                            Colors.orange,
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              }
            },
          ),

          const SizedBox(height: 12),

          // Database Path Info
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(2),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Row(
              children: [
                Icon(Icons.cloud, color: theme.primaryColor, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _databasePath.isEmpty ? 'Not found' : _databasePath,
                        style: TextStyle(
                          fontSize: 11,
                          color: theme.textTheme.bodyMedium?.color,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Files List
          Expanded(
            child: _isLoading
                ? Center(
                    child: CircularProgressIndicator(
                      valueColor:
                          AlwaysStoppedAnimation<Color>(theme.primaryColor),
                    ),
                  )
                : _databaseFiles.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.folder_open,
                                size: 64, color: theme.dividerColor),
                            const SizedBox(height: 10),
                            Text(
                              'No database files found',
                              style: TextStyle(
                                fontSize: 16,
                                color: theme.textTheme.bodyMedium?.color,
                              ),
                            ),
                          ],
                        ),
                      )
                    : Container(
                        decoration: BoxDecoration(
                          color: theme.cardColor,
                          border: Border.all(color: theme.dividerColor),
                        ),
                        child: Column(
                          children: [
                            // Table Header
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color:
                                    theme.primaryColor.withValues(alpha: 0.1),
                                border: Border(
                                  bottom: BorderSide(
                                      color: theme.dividerColor, width: 1),
                                ),
                              ),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 40,
                                    child: Text(
                                      'Icon',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color:
                                            theme.textTheme.titleMedium?.color,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      'Title',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color:
                                            theme.textTheme.titleMedium?.color,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      'File Name',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color:
                                            theme.textTheme.titleMedium?.color,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      'Records',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color:
                                            theme.textTheme.titleMedium?.color,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      'Size',
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color:
                                            theme.textTheme.titleMedium?.color,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 120,
                                    child: Text(
                                      'Actions',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color:
                                            theme.textTheme.titleMedium?.color,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Table Body
                            Expanded(
                              child: ListView.separated(
                                itemCount: _databaseFiles.length,
                                separatorBuilder: (context, index) => Divider(
                                  height: 1,
                                  color: theme.dividerColor,
                                ),
                                itemBuilder: (context, index) {
                                  final fileInfo = _databaseFiles[index];
                                  final fileName =
                                      fileInfo['fileName'] as String;
                                  final recordCount =
                                      fileInfo['recordCount'] as int;
                                  final fileSize = fileInfo['fileSize'] as int;

                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 5),
                                    color: index % 2 == 0
                                        ? theme.cardColor
                                        : theme.cardColor
                                            .withValues(alpha: 0.5),
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 40,
                                          child: Icon(
                                            _getFileIcon(fileName),
                                            size: 15,
                                            color: theme.primaryColor,
                                          ),
                                        ),
                                        Expanded(
                                          flex: 3,
                                          child: Text(
                                            _getFileDisplayName(fileName),
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                              color: theme
                                                  .textTheme.bodyLarge?.color,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 3,
                                          child: Text(
                                            fileName,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: theme
                                                  .textTheme.bodySmall?.color,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 2,
                                          child: Center(
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 4),
                                              decoration: BoxDecoration(
                                                color: recordCount > 0
                                                    ? Colors.green
                                                        .withValues(alpha: 0.1)
                                                    : Colors.grey
                                                        .withValues(alpha: 0.1),
                                                borderRadius:
                                                    BorderRadius.circular(2),
                                                border: Border.all(
                                                  color: recordCount > 0
                                                      ? Colors.green.withValues(
                                                          alpha: 0.3)
                                                      : Colors.grey.withValues(
                                                          alpha: 0.3),
                                                  width: 1,
                                                ),
                                              ),
                                              child: Text(
                                                recordCount.toString(),
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: recordCount > 0
                                                      ? Colors.green.shade700
                                                      : Colors.grey.shade600,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 2,
                                          child: Text(
                                            _formatBytes(fileSize),
                                            textAlign: TextAlign.right,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                              color: theme
                                                  .textTheme.bodyMedium?.color,
                                              fontFamily: 'monospace',
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 120,
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              IconButton(
                                                icon: const Icon(
                                                    Icons.visibility,
                                                    size: 18),
                                                tooltip: 'View/Edit',
                                                onPressed: () =>
                                                    _viewFile(fileInfo),
                                                color: theme.primaryColor,
                                                padding: EdgeInsets.zero,
                                                constraints:
                                                    const BoxConstraints(),
                                              ),
                                              const SizedBox(width: 8),
                                              IconButton(
                                                icon: const Icon(
                                                    Icons.delete_outline,
                                                    size: 18),
                                                tooltip: 'Truncate',
                                                onPressed: () =>
                                                    _truncateFile(fileInfo),
                                                color: Colors.red,
                                                padding: EdgeInsets.zero,
                                                constraints:
                                                    const BoxConstraints(),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Future<void> _truncateFile(Map<String, dynamic> fileInfo) async {
    final fileName = fileInfo['fileName'] as String;
    final recordCount = fileInfo['recordCount'] as int;

    // Show confirmation dialog
    final confirm = await ConfirmationDialog.show(
      context: context,
      title: 'Truncate File',
      message: 'Are you sure you want to truncate "$fileName"?\n\n'
          'This will clear all $recordCount records from the file.\n\n'
          'This action CANNOT be undone!',
      confirmText: 'Yes, Truncate',
      cancelText: 'Cancel',
      isDanger: true,
      icon: Icons.warning_amber_rounded,
    );

    if (confirm != true || !mounted) return;

    try {
      final settingsProvider =
          Provider.of<SettingsProvider>(context, listen: false);
      final settings = settingsProvider.settings;

      if (settings.databaseSourceType == 'api') {
        // API mode: Save empty array/object to API
        final apiBaseUrl = settings.databaseApiBaseUrl ?? '';
        final appId = settings.appId;

        if (apiBaseUrl.isEmpty || appId.isEmpty) {
          if (mounted) {
            ErrorDialog.show(
              context: context,
              title: 'Error',
              message: 'API not configured',
            );
          }
          return;
        }

        // Determine if file should be array or object based on known patterns
        final isArrayFile = !fileName.contains('settings') &&
            !fileName.contains('company_profile') &&
            !fileName.contains('system_configuration');

        if (isArrayFile) {
          await DatabaseFileService.saveJsonArray<Map<String, dynamic>>(
            fileName,
            [],
            (item) => item,
          );
        } else {
          await DatabaseFileService.saveJsonObject<Map<String, dynamic>>(
            fileName,
            {},
            (item) => item,
          );
        }
      } else {
        // Local mode: Write empty array/object to file
        if (kIsWeb) {
          if (mounted) {
            ErrorDialog.show(
              context: context,
              title: 'Error',
              message: 'Cannot truncate files on web platform',
            );
          }
          return;
        }

        String databasePath;
        if (settings.databaseLocalPath != null &&
            settings.databaseLocalPath!.isNotEmpty) {
          databasePath = settings.databaseLocalPath!;
        } else {
          final currentDir = AppPaths.root;
          databasePath = '${currentDir.path}/lib/database';
        }

        final file = File('$databasePath/$fileName');

        // Determine if file should be array or object
        final isArrayFile = !fileName.contains('settings') &&
            !fileName.contains('company_profile') &&
            !fileName.contains('system_configuration');

        if (isArrayFile) {
          await file.writeAsString('[]');
        } else {
          await file.writeAsString('{}');
        }
      }

      // Refresh the file list
      await _loadDatabaseInfo();

      if (mounted) {
        SuccessDialog.show(
          context: context,
          title: 'Success',
          message: 'File "$fileName" has been truncated successfully.',
        );
      }
    } catch (e) {
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Error',
          message: 'Failed to truncate file: $e',
        );
      }
    }
  }

  Future<void> _viewFile(Map<String, dynamic> fileInfo) async {
    final fileName = fileInfo['fileName'] as String;
    final filePath = fileInfo['filePath'] as String;

    try {
      final settingsProvider =
          Provider.of<SettingsProvider>(context, listen: false);
      final settings = settingsProvider.settings;

      String jsonContent;
      bool isArray = false;

      if (settings.databaseSourceType == 'api') {
        // API mode: Fetch from API
        final apiBaseUrl = settings.databaseApiBaseUrl ?? '';
        final appId = settings.appId;

        if (apiBaseUrl.isEmpty || appId.isEmpty) {
          if (mounted) {
            ErrorDialog.show(
              context: context,
              title: 'Error',
              message: 'API not configured',
            );
          }
          return;
        }

        // Try to load as array first
        try {
          final arrayData =
              await DatabaseFileService.loadJsonArray<Map<String, dynamic>>(
            fileName,
            (json) => json,
          );
          jsonContent = const JsonEncoder.withIndent('  ').convert(arrayData);
          isArray = true;
        } catch (e) {
          // Try as object
          try {
            final objectData =
                await DatabaseFileService.loadJsonObject<Map<String, dynamic>>(
              fileName,
              (json) => json,
            );
            if (objectData != null) {
              jsonContent =
                  const JsonEncoder.withIndent('  ').convert(objectData);
              isArray = false;
            } else {
              jsonContent = '[]';
              isArray = true;
            }
          } catch (e2) {
            jsonContent = '[]';
            isArray = true;
          }
        }
      } else {
        // Local mode: Read from file
        if (kIsWeb) {
          if (mounted) {
            ErrorDialog.show(
              context: context,
              title: 'Error',
              message: 'Cannot view files on web platform',
            );
          }
          return;
        }

        final file = File(filePath);
        if (!await file.exists()) {
          if (mounted) {
            ErrorDialog.show(
              context: context,
              title: 'Error',
              message: 'File not found',
            );
          }
          return;
        }

        final content = await file.readAsString();
        if (content.trim().isEmpty) {
          jsonContent = '[]';
          isArray = true;
        } else {
          // Parse to determine if array or object
          final jsonData = json.decode(content);
          isArray = jsonData is List;
          jsonContent = const JsonEncoder.withIndent('  ').convert(jsonData);
        }
      }

      // Show JSON editor dialog
      await _showJsonEditor(fileName, jsonContent, isArray);
    } catch (e) {
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Error',
          message: 'Failed to load file: $e',
        );
      }
    }
  }

  Future<void> _showJsonEditor(
      String fileName, String initialContent, bool isArray) async {
    final jsonController = TextEditingController(text: initialContent);
    bool hasError = false;
    String? errorMessage;

    await CustomDialog.show(
      context: context,
      title: 'View/Edit: $fileName',
      icon: Icons.code,
      width: 900,
      barrierDismissible: false,
      actions: [
        const CustomDialogAction(
          label: 'Cancel',
          returnValue: false,
        ),
        const CustomDialogAction(
          label: 'Save',
          isPrimary: true,
          returnValue: true,
        ),
      ],
      content: StatefulBuilder(
        builder: (context, setState) {
          return Container(
            constraints: const BoxConstraints(maxHeight: 600),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Error message
                if (hasError)
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(2),
                      border: Border.all(color: Colors.red),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error, color: Colors.red, size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            errorMessage ?? 'Invalid JSON',
                            style: const TextStyle(
                              color: Colors.red,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                // JSON Editor
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.grey.shade900,
                      borderRadius: BorderRadius.circular(2),
                      border: Border.all(color: Colors.grey.shade700),
                    ),
                    child: TextField(
                      controller: jsonController,
                      maxLines: null,
                      expands: true,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        color: Colors.white,
                      ),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.all(12),
                        hintText: 'Enter valid JSON...',
                        hintStyle: TextStyle(color: Colors.grey),
                      ),
                      onChanged: (value) {
                        // Validate JSON on change
                        try {
                          json.decode(value);
                          if (hasError) {
                            setState(() {
                              hasError = false;
                              errorMessage = null;
                            });
                          }
                        } catch (e) {
                          if (!hasError) {
                            setState(() {
                              hasError = true;
                              errorMessage = 'Invalid JSON: ${e.toString()}';
                            });
                          }
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Info
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color:
                        Theme.of(context).primaryColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline,
                          size: 16, color: Theme.of(context).primaryColor),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Edit the JSON content above. Make sure it is valid JSON format.',
                          style: TextStyle(
                            fontSize: 11,
                            color: Theme.of(context).textTheme.bodySmall?.color,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ).then((result) async {
      if (result == true) {
        // Validate JSON before saving
        try {
          final jsonData = json.decode(jsonController.text);
          final formattedJson =
              const JsonEncoder.withIndent('  ').convert(jsonData);

          // Save the updated JSON
          final settingsProvider =
              Provider.of<SettingsProvider>(context, listen: false);
          final settings = settingsProvider.settings;

          if (settings.databaseSourceType == 'api') {
            // API mode: Save to API
            if (jsonData is List) {
              await DatabaseFileService.saveJsonArray<Map<String, dynamic>>(
                fileName,
                jsonData.cast<Map<String, dynamic>>(),
                (item) => item,
              );
            } else if (jsonData is Map) {
              await DatabaseFileService.saveJsonObject<Map<String, dynamic>>(
                fileName,
                jsonData.cast<String, dynamic>(),
                (item) => item,
              );
            }
          } else {
            // Local mode: Save to file
            if (kIsWeb) {
              if (mounted) {
                ErrorDialog.show(
                  context: context,
                  title: 'Error',
                  message: 'Cannot save files on web platform',
                );
              }
              return;
            }

            String databasePath;
            if (settings.databaseLocalPath != null &&
                settings.databaseLocalPath!.isNotEmpty) {
              databasePath = settings.databaseLocalPath!;
            } else {
              final currentDir = AppPaths.root;
              databasePath = '${currentDir.path}/lib/database';
            }

            final file = File('$databasePath/$fileName');
            await file.writeAsString(formattedJson);
          }

          // Refresh the file list
          await _loadDatabaseInfo();

          if (mounted) {
            SuccessDialog.show(
              context: context,
              title: 'Success',
              message: 'File "$fileName" has been updated successfully.',
            );
          }
        } catch (e) {
          if (mounted) {
            ErrorDialog.show(
              context: context,
              title: 'Error',
              message:
                  'Invalid JSON format: $e\n\nPlease fix the JSON and try again.',
            );
          }
        }
      }

      jsonController.dispose();
    });
  }

  Widget _buildStatCard(
      ThemeData theme, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(2),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: theme.textTheme.headlineMedium?.color,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showDatabaseConfiguration() async {
    final settingsProvider =
        Provider.of<SettingsProvider>(context, listen: false);
    final currentSettings = settingsProvider.settings;
    await _showDatabaseConfigurationImpl(
      context,
      currentSettings,
      settingsProvider,
      _loadDatabaseInfo, // Pass callback for reloading database info
    );
  }

  /// Implementation of database configuration dialog (shared between instance and static methods)
  static Future<void> _showDatabaseConfigurationImpl(
    BuildContext context,
    dynamic currentSettings,
    SettingsProvider? settingsProvider,
    Future<void> Function()? onSaveCallback,
  ) async {
    // Get settingsProvider if not provided (for static access)
    final provider = settingsProvider ??
        Provider.of<SettingsProvider>(context, listen: false);

    // Controllers for form fields
    final sourceTypeController = TextEditingController(
      text: currentSettings.databaseSourceType,
    );
    final apiBaseUrlController = TextEditingController(
      text: currentSettings.databaseApiBaseUrl ?? '',
    );
    final apiKeyController = TextEditingController(
      text: currentSettings.databaseApiKey ?? '',
    );
    final localPathController = TextEditingController(
      text: currentSettings.databaseLocalPath ?? '',
    );
    final appIdController = TextEditingController(
      text: currentSettings.appId,
    );

    final selectedSourceTypeNotifier =
        ValueNotifier<String>(currentSettings.databaseSourceType);
    final connectionTestStatusNotifier =
        ValueNotifier<Map<String, dynamic>?>(null);
    final isTestingConnectionNotifier = ValueNotifier<bool>(false);

    // Function to test connection
    Future<void> testConnectionAction() async {
      final appId = appIdController.text.trim();
      final apiBaseUrl = apiBaseUrlController.text.trim();
      final apiKey = apiKeyController.text.trim().isEmpty
          ? null
          : apiKeyController.text.trim();

      if (appId.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('App ID cannot be empty'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 2),
          ),
        );
        return;
      }

      if (apiBaseUrl.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('API Base URL cannot be empty'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 2),
          ),
        );
        return;
      }

      isTestingConnectionNotifier.value = true;
      connectionTestStatusNotifier.value = null;

      try {
        final result = await DatabaseFileService.testConnection(
          apiBaseUrl: apiBaseUrl,
          appId: appId,
          apiKey: apiKey,
        );

        connectionTestStatusNotifier.value = result;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message']),
            backgroundColor:
                result['success'] == true ? Colors.green : Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      } catch (e) {
        connectionTestStatusNotifier.value = {
          'success': false,
          'message': 'Connection test failed: $e',
        };
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Connection test failed: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      } finally {
        isTestingConnectionNotifier.value = false;
      }
    }

    await CustomDialog.show(
      context: context,
      title: 'Database Configuration',
      icon: Icons.settings,
      width: 600,
      barrierDismissible: false,
      useRootNavigator:
          true, // Use root navigator to ensure dialog appears above everything
      actions: [
        const CustomDialogAction(
          label: 'Cancel',
          returnValue: false,
        ),
        const CustomDialogAction(
          label: 'Save',
          isPrimary: true,
          returnValue: true,
        ),
      ],
      content: StatefulBuilder(
        builder: (context, setState) {
          return ValueListenableBuilder<String>(
            valueListenable: selectedSourceTypeNotifier,
            builder: (context, currentType, _) {
              return SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // App ID (Permanent Unique ID)
                      Text(
                        'App ID',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).textTheme.titleMedium?.color,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .primaryColor
                              .withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(2),
                          border: Border.all(
                            color: Theme.of(context)
                                .primaryColor
                                .withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.fingerprint,
                              size: 18,
                              color: Theme.of(context).primaryColor,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: appIdController,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.w600,
                                  color: Theme.of(context).primaryColor,
                                ),
                                decoration: const InputDecoration(
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding: EdgeInsets.zero,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'This unique ID is used as the folder name for your project on the server.',
                        style: TextStyle(
                          fontSize: 11,
                          color: Theme.of(context).textTheme.bodySmall?.color,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Database Source Type
                      Text(
                        'Database Source Type',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).textTheme.titleMedium?.color,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'local',
                            label: Text('Local Files'),
                            icon: Icon(Icons.folder, size: 16),
                          ),
                          ButtonSegment(
                            value: 'api',
                            label: Text('API Endpoint'),
                            icon: Icon(Icons.cloud, size: 16),
                          ),
                        ],
                        selected: {currentType},
                        onSelectionChanged: (Set<String> newSelection) {
                          selectedSourceTypeNotifier.value = newSelection.first;
                        },
                      ),
                      const SizedBox(height: 12),

                      // Local Path (shown when source is 'local')
                      if (currentType == 'local') ...[
                        Text(
                          'Local Database Path',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color:
                                Theme.of(context).textTheme.titleMedium?.color,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: localPathController,
                          decoration: InputDecoration(
                            hintText: 'Leave empty for default: lib/database',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(2),
                            ),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                          ),
                          style: const TextStyle(fontSize: 13),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Default: lib/database (relative to project root)',
                          style: TextStyle(
                            fontSize: 11,
                            color: Theme.of(context).textTheme.bodySmall?.color,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],

                      // API Configuration (shown when source is 'api')
                      if (currentType == 'api') ...[
                        Text(
                          'API Base URL',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color:
                                Theme.of(context).textTheme.titleMedium?.color,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: apiBaseUrlController,
                          decoration: InputDecoration(
                            hintText: 'https://api.example.com',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(2),
                            ),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            prefixIcon: const Icon(Icons.link, size: 18),
                          ),
                          style: const TextStyle(fontSize: 13),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'API Key (Optional)',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color:
                                Theme.of(context).textTheme.titleMedium?.color,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: apiKeyController,
                          obscureText: true,
                          decoration: InputDecoration(
                            hintText: 'Enter API key for authentication',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(2),
                            ),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            prefixIcon: const Icon(Icons.key, size: 18),
                          ),
                          style: const TextStyle(fontSize: 13),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'API endpoints will be: {baseUrl}/{appId}/{filename}',
                          style: TextStyle(
                            fontSize: 11,
                            color: Theme.of(context).textTheme.bodySmall?.color,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                        const SizedBox(height: 10),
                        // Test Connection Button
                        ValueListenableBuilder<bool>(
                          valueListenable: isTestingConnectionNotifier,
                          builder: (context, isTesting, _) {
                            return SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed:
                                    isTesting ? null : testConnectionAction,
                                icon: isTesting
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                                  Colors.white),
                                        ),
                                      )
                                    : const Icon(Icons.wifi_protected_setup,
                                        size: 18),
                                label: Text(isTesting
                                    ? 'Testing Connection...'
                                    : 'Test Connection'),
                                style: ElevatedButton.styleFrom(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                        // Connection Test Status
                        ValueListenableBuilder<Map<String, dynamic>?>(
                          valueListenable: connectionTestStatusNotifier,
                          builder: (context, testResult, _) {
                            if (testResult == null) {
                              return const SizedBox.shrink();
                            }
                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: (testResult['success'] == true
                                        ? Colors.green
                                        : Colors.red)
                                    .withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(2),
                                border: Border.all(
                                  color: (testResult['success'] == true
                                      ? Colors.green
                                      : Colors.red),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    testResult['success'] == true
                                        ? Icons.check_circle
                                        : Icons.error,
                                    size: 20,
                                    color: testResult['success'] == true
                                        ? Colors.green
                                        : Colors.red,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      testResult['message'],
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.color,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                      ],

                      // Info Box
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .primaryColor
                              .withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(2),
                          border: Border.all(
                            color: Theme.of(context)
                                .primaryColor
                                .withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 20,
                              color: Theme.of(context).primaryColor,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                currentType == 'local'
                                    ? 'Changes will apply immediately. All services will use the configured local path for database files.'
                                    : 'Changes will apply immediately. All services will fetch data from the configured API endpoints. Make sure your API server is running and accessible.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.color,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    ).then((result) async {
      // Handle test connection action separately
      if (result == 'test') {
        // Test connection was already handled in the action
        return;
      }

      // Only save if result is true (local) or 'save' (API after successful test)
      if (result == true || result == 'save') {
        // Save configuration
        try {
          // Validate appId is not empty
          final newAppId = appIdController.text.trim();
          if (newAppId.isEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('App ID cannot be empty'),
                backgroundColor: Colors.red,
                duration: Duration(seconds: 2),
              ),
            );
            return;
          }

          final updatedSettings = currentSettings.copyWith(
            databaseSourceType: selectedSourceTypeNotifier.value,
            databaseApiBaseUrl: apiBaseUrlController.text.trim().isEmpty
                ? null
                : apiBaseUrlController.text.trim(),
            databaseApiKey: apiKeyController.text.trim().isEmpty
                ? null
                : apiKeyController.text.trim(),
            databaseLocalPath: localPathController.text.trim().isEmpty
                ? null
                : localPathController.text.trim(),
            appId: newAppId,
          );

          await provider.updateSettings(updatedSettings);

          // Clear cache to apply new settings immediately
          DatabaseFileService.clearCache();

          // Reload database info if callback provided (AdminAreaScreen only)
          if (onSaveCallback != null) {
            await onSaveCallback();
          }

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Database configuration saved successfully!'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 2),
            ),
          );
        } catch (e) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to save configuration: $e'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }

      // Dispose controllers and notifier
      sourceTypeController.dispose();
      apiBaseUrlController.dispose();
      apiKeyController.dispose();
      localPathController.dispose();
      appIdController.dispose();
      selectedSourceTypeNotifier.dispose();
    });
  }
}
