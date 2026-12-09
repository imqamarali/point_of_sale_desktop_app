import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/backup_service.dart';
import '../../services/activity_log_service.dart';
import '../../widgets/custom_dialog.dart';
import '../../providers/session_provider.dart';
import 'package:point_of_sale/theme/ace.dart';

class BackupRestoreScreen extends StatefulWidget {
  const BackupRestoreScreen({super.key});

  @override
  State<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends State<BackupRestoreScreen> {
  List<Map<String, dynamic>> _backups = [];
  bool _isLoading = false;
  bool _isCreatingBackup = false;

  @override
  void initState() {
    super.initState();
    _loadBackups();
  }

  Future<void> _loadBackups() async {
    setState(() {
      _isLoading = true;
    });
    try {
      final backups = await BackupService.listBackups();
      if (mounted) {
        setState(() {
          _backups = backups;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _createBackup() async {
    setState(() {
      _isCreatingBackup = true;
    });
    try {
      final sessionProvider =
          Provider.of<SessionProvider>(context, listen: false);
      final currentUser = sessionProvider.currentUser;

      final backupMetadata = await BackupService.createBackup();
      if (mounted) {
        await _loadBackups();

        // Log activity
        if (currentUser != null) {
          await ActivityLogService.log(
            userId: currentUser.id,
            userName: currentUser.fullName ?? currentUser.username,
            module: 'Settings',
            action: 'Created',
            entityType: 'Backup',
            entityId: backupMetadata['id']?.toString(),
            entityName: backupMetadata['name']?.toString(),
            details:
                'Created backup: ${backupMetadata['name']} (${backupMetadata['size']})',
          );
        }

        SuccessDialog.show(
          context: context,
          title: 'Success',
          message: 'Backup created successfully.',
        );
      }
    } catch (e) {
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Error',
          message: 'Failed to create backup: $e',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isCreatingBackup = false;
        });
      }
    }
  }

  Future<void> _restoreBackup(String backupId, String backupName) async {
    final confirm = await ConfirmationDialog.show(
      context: context,
      title: 'Restore Backup',
      message:
          'Are you sure you want to restore "$backupName"? This will replace all current data.',
      confirmText: 'Restore',
      cancelText: 'Cancel',
      isDanger: true,
      icon: Icons.restore,
    );

    if (confirm != true) return;

    setState(() {
      _isLoading = true;
    });
    try {
      final sessionProvider =
          Provider.of<SessionProvider>(context, listen: false);
      final currentUser = sessionProvider.currentUser;

      await BackupService.restoreBackup(backupId);
      if (mounted) {
        await _loadBackups();

        // Log activity
        if (currentUser != null) {
          await ActivityLogService.log(
            userId: currentUser.id,
            userName: currentUser.fullName ?? currentUser.username,
            module: 'Settings',
            action: 'Restored',
            entityType: 'Backup',
            entityId: backupId,
            entityName: backupName,
            details: 'Restored backup: $backupName',
          );
        }

        SuccessDialog.show(
          context: context,
          title: 'Success',
          message:
              'Backup restored successfully. Please restart the application.',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ErrorDialog.show(
          context: context,
          title: 'Error',
          message: 'Failed to restore backup: $e',
        );
      }
    }
  }

  Future<void> _deleteBackup(String backupId, String backupName) async {
    final confirm = await ConfirmationDialog.show(
      context: context,
      title: 'Delete Backup',
      message: 'Are you sure you want to delete "$backupName"?',
      confirmText: 'Delete',
      cancelText: 'Cancel',
      isDanger: true,
      icon: Icons.delete_outline,
    );

    if (confirm != true) return;

    setState(() {
      _isLoading = true;
    });
    try {
      final sessionProvider =
          Provider.of<SessionProvider>(context, listen: false);
      final currentUser = sessionProvider.currentUser;

      await BackupService.deleteBackup(backupId);
      if (mounted) {
        await _loadBackups();

        // Log activity
        if (currentUser != null) {
          await ActivityLogService.log(
            userId: currentUser.id,
            userName: currentUser.fullName ?? currentUser.username,
            module: 'Settings',
            action: 'Deleted',
            entityType: 'Backup',
            entityId: backupId,
            entityName: backupName,
            details: 'Deleted backup: $backupName',
          );
        }

        SuccessDialog.show(
          context: context,
          title: 'Success',
          message: 'Backup deleted successfully.',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ErrorDialog.show(
          context: context,
          title: 'Error',
          message: 'Failed to delete backup: $e',
        );
      }
    }
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      return '${date.day}/${date.month}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return dateString;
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Backup & Restore',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w400,
                  color: Ace.title,
                ),
              ),
              ElevatedButton.icon(
                onPressed: _isCreatingBackup ? null : _createBackup,
                icon: _isCreatingBackup
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.backup, size: 18),
                label:
                    Text(_isCreatingBackup ? 'Creating...' : 'Create Backup'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.primaryColor,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Data Table
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _backups.isEmpty
                    ? Center(
                        child: Text(
                          'No backups found',
                          style: TextStyle(
                              color: theme.textTheme.bodyMedium?.color),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          return Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              border: Border.all(color: theme.dividerColor),
                              borderRadius: BorderRadius.circular(2),
                            ),
                            margin: const EdgeInsets.only(bottom: 24),
                            child: SingleChildScrollView(
                              scrollDirection: Axis.vertical,
                              child: SizedBox(
                                width: constraints.maxWidth,
                                child: DataTable(
                                  border: Ace.tableBorder(context),
                                  columnSpacing: 12,
                                  horizontalMargin: 16,
                                  headingRowHeight: 40,
                                  dataRowMinHeight: 40,
                                  columns: const [
                                    DataColumn(
                                      label: Text(
                                        'Name',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    DataColumn(
                                      label: Text(
                                        'Date',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    DataColumn(
                                      label: Text(
                                        'Size',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    DataColumn(
                                      label: Text(
                                        'Status',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    DataColumn(
                                      label: Text(
                                        'Actions',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ],
                                  rows: _backups.map((backup) {
                                    return DataRow(
                                      cells: [
                                        DataCell(
                                          Text(
                                            backup['name']?.toString() ?? '-',
                                            style:
                                                const TextStyle(fontSize: 12),
                                          ),
                                        ),
                                        DataCell(
                                          Text(
                                            _formatDate(
                                                backup['date']?.toString() ??
                                                    ''),
                                            style:
                                                const TextStyle(fontSize: 12),
                                          ),
                                        ),
                                        DataCell(
                                          Text(
                                            backup['size']?.toString() ?? '-',
                                            style:
                                                const TextStyle(fontSize: 12),
                                          ),
                                        ),
                                        DataCell(
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.green.shade50,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                              border: Border.all(
                                                color: Colors.green.shade300,
                                              ),
                                            ),
                                            child: Text(
                                              backup['status']?.toString() ??
                                                  'Unknown',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: Colors.green.shade700,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                        ),
                                        DataCell(
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              IconButton(
                                                icon: Icon(
                                                  Icons.restore,
                                                  size: 18,
                                                  color: theme.primaryColor,
                                                ),
                                                onPressed: () => _restoreBackup(
                                                  backup['id'].toString(),
                                                  backup['name'].toString(),
                                                ),
                                                tooltip: 'Restore',
                                              ),
                                              IconButton(
                                                icon: const Icon(
                                                  Icons.delete,
                                                  size: 18,
                                                  color: Colors.red,
                                                ),
                                                onPressed: () => _deleteBackup(
                                                  backup['id'].toString(),
                                                  backup['name'].toString(),
                                                ),
                                                tooltip: 'Delete',
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    );
                                  }).toList(),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
