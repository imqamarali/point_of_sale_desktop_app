import 'package:flutter/material.dart';
import '../../models/activity_log.dart';
import '../../services/activity_log_service.dart';
import '../../widgets/custom_dialog.dart';
import 'package:point_of_sale/theme/ace.dart';

class ActivityLogsScreen extends StatefulWidget {
  const ActivityLogsScreen({super.key});

  @override
  State<ActivityLogsScreen> createState() => _ActivityLogsScreenState();
}

class _ActivityLogsScreenState extends State<ActivityLogsScreen> {
  List<ActivityLog> _logs = [];
  bool _isLoading = true;
  String _searchQuery = '';
  String? _selectedModule;
  String? _selectedEntityType;
  final ScrollController _tableVerticalController = ScrollController();
  final ScrollController _tableHorizontalController = ScrollController();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _tableVerticalController.dispose();
    _tableHorizontalController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });

    await ActivityLogService.initialize();
    final allLogs = await ActivityLogService.getAllLogs();

    setState(() {
      _logs = allLogs;
      _isLoading = false;
    });
  }

  List<ActivityLog> get _filteredLogs {
    // Create a mutable copy of the list
    var filtered = List<ActivityLog>.from(_logs);

    // Filter by search query
    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      filtered = filtered.where((log) {
        return (log.userName?.toLowerCase().contains(query) ?? false) ||
            log.action.toLowerCase().contains(query) ||
            log.entityType.toLowerCase().contains(query) ||
            (log.entityName?.toLowerCase().contains(query) ?? false) ||
            (log.details?.toLowerCase().contains(query) ?? false);
      }).toList();
    }

    // Filter by module
    if (_selectedModule != null && _selectedModule!.isNotEmpty) {
      filtered =
          filtered.where((log) => log.module == _selectedModule).toList();
    }

    // Filter by entity type
    if (_selectedEntityType != null && _selectedEntityType!.isNotEmpty) {
      filtered = filtered
          .where((log) => log.entityType == _selectedEntityType)
          .toList();
    }

    // Sort by timestamp (newest first)
    filtered.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    return filtered;
  }

  List<String> get _availableModules {
    return _logs.map((log) => log.module).toSet().toList()..sort();
  }

  List<String> get _availableEntityTypes {
    return _logs.map((log) => log.entityType).toSet().toList()..sort();
  }

  String _formatTimestamp(DateTime timestamp) {
    final now = DateTime.now();
    final difference = now.difference(timestamp);

    if (difference.inDays > 7) {
      return '${timestamp.year}-${timestamp.month.toString().padLeft(2, '0')}-${timestamp.day.toString().padLeft(2, '0')} ${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}';
    } else if (difference.inDays > 0) {
      return '${difference.inDays} day${difference.inDays > 1 ? 's' : ''} ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours} hour${difference.inHours > 1 ? 's' : ''} ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes} minute${difference.inMinutes > 1 ? 's' : ''} ago';
    } else {
      return 'Just now';
    }
  }

  void _showLogDetails(ActivityLog log) {
    showDialog(
      context: context,
      builder: (context) => CustomDialog(
        title: 'Activity Log Details',
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailRow('User', log.userName ?? log.userId),
              _buildDetailRow('Module', log.module),
              _buildDetailRow('Action', log.action),
              _buildDetailRow('Entity Type', log.entityType),
              if (log.entityName != null)
                _buildDetailRow('Entity Name', log.entityName!),
              if (log.entityId != null)
                _buildDetailRow('Entity ID', log.entityId!),
              if (log.details != null) _buildDetailRow('Details', log.details!),
              if (log.changes != null && log.changes!.isNotEmpty) ...[
                const SizedBox(height: 8),
                const Text(
                  'Changes:',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                const SizedBox(height: 4),
                ...log.changes!.entries.map((entry) => Padding(
                      padding: const EdgeInsets.only(left: 16, top: 4),
                      child: Text(
                        '${entry.key}: ${entry.value}',
                        style: const TextStyle(fontSize: 13),
                      ),
                    )),
              ],
              const SizedBox(height: 8),
              _buildDetailRow('Timestamp', _formatTimestamp(log.timestamp)),
              if (log.ipAddress != null)
                _buildDetailRow('IP Address', log.ipAddress!),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dropdownTextStyle = TextStyle(
      fontSize: 14,
      color: theme.textTheme.bodyLarge?.color,
    );
    final dropdownHintStyle = TextStyle(
      fontSize: 14,
      color: theme.textTheme.bodyMedium?.color,
    );

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.cardColor,
              border: Border(
                bottom: BorderSide(color: theme.dividerColor, width: 1),
              ),
            ),
            child: Row(
              children: [
                const Text(
                  'Activity Logs',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w400,
                    color: Ace.title,
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: _loadData,
                  tooltip: 'Refresh',
                ),
              ],
            ),
          ),

          // Filters
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.cardColor,
              border: Border(
                bottom: BorderSide(color: theme.dividerColor, width: 1),
              ),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isNarrow = constraints.maxWidth < 900;
                final searchField = SizedBox(
                  width: isNarrow ? double.infinity : 420,
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: 'Search logs...',
                      prefixIcon: Icon(Icons.search,
                          size: 20, color: theme.textTheme.bodyMedium?.color),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(2),
                        borderSide: BorderSide(color: theme.dividerColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(2),
                        borderSide: BorderSide(color: theme.dividerColor),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(2),
                        borderSide:
                            BorderSide(color: theme.primaryColor, width: 2),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    style: TextStyle(
                      fontSize: 14,
                      color: theme.textTheme.bodyLarge?.color,
                    ),
                    onChanged: (value) {
                      setState(() {
                        _searchQuery = value;
                      });
                    },
                  ),
                );

                Widget buildDropdown({
                  required String label,
                  required String? value,
                  required String hint,
                  required List<String> options,
                  required ValueChanged<String?> onChanged,
                }) {
                  return SizedBox(
                    width: isNarrow ? double.infinity : 220,
                    child: DropdownButtonFormField<String>(
                      initialValue: value,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: label,
                        labelStyle: TextStyle(
                          fontSize: 12,
                          color: theme.textTheme.bodyMedium?.color,
                        ),
                        filled: true,
                        fillColor: theme.scaffoldBackgroundColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(2),
                          borderSide: BorderSide(color: theme.dividerColor),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(2),
                          borderSide: BorderSide(color: theme.dividerColor),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(2),
                          borderSide:
                              BorderSide(color: theme.primaryColor, width: 2),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                      dropdownColor: theme.cardColor,
                      iconEnabledColor: theme.iconTheme.color,
                      hint: Text(hint, style: dropdownHintStyle),
                      style: dropdownTextStyle,
                      items: <DropdownMenuItem<String>>[
                        DropdownMenuItem<String>(
                          value: null,
                          child: Text(hint, style: dropdownTextStyle),
                        ),
                        ...options.map(
                          (opt) => DropdownMenuItem<String>(
                            value: opt,
                            child: Text(opt, style: dropdownTextStyle),
                          ),
                        ),
                      ],
                      onChanged: onChanged,
                    ),
                  );
                }

                final moduleDropdown = buildDropdown(
                  label: 'Module',
                  value: _selectedModule,
                  hint: 'All Modules',
                  options: _availableModules,
                  onChanged: (value) {
                    setState(() {
                      _selectedModule = value;
                    });
                  },
                );

                final entityDropdown = buildDropdown(
                  label: 'Type',
                  value: _selectedEntityType,
                  hint: 'All Types',
                  options: _availableEntityTypes,
                  onChanged: (value) {
                    setState(() {
                      _selectedEntityType = value;
                    });
                  },
                );

                if (isNarrow) {
                  return Column(
                    children: [
                      searchField,
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(child: moduleDropdown),
                          const SizedBox(width: 12),
                          Expanded(child: entityDropdown),
                        ],
                      ),
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: searchField),
                    const SizedBox(width: 12),
                    moduleDropdown,
                    const SizedBox(width: 12),
                    entityDropdown,
                  ],
                );
              },
            ),
          ),

          // Data Table
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(),
                  )
                : _filteredLogs.isEmpty
                    ? Center(
                        child: Text(
                          'No activity logs found',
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
                            margin: const EdgeInsets.all(12),
                            child: Scrollbar(
                              controller: _tableHorizontalController,
                              thumbVisibility: true,
                              child: SingleChildScrollView(
                                controller: _tableHorizontalController,
                                scrollDirection: Axis.horizontal,
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minWidth: constraints.maxWidth,
                                  ),
                                  child: Scrollbar(
                                    controller: _tableVerticalController,
                                    thumbVisibility: true,
                                    child: SingleChildScrollView(
                                      controller: _tableVerticalController,
                                      scrollDirection: Axis.vertical,
                                      child: DataTable(
                                        border: Ace.tableBorder(context),
                                        columnSpacing: 12,
                                        horizontalMargin: 16,
                                        columns: const [
                                          DataColumn(
                                              label: Text('User',
                                                  style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      fontSize: 13))),
                                          DataColumn(
                                              label: Text('Module',
                                                  style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      fontSize: 13))),
                                          DataColumn(
                                              label: Text('Action',
                                                  style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      fontSize: 13))),
                                          DataColumn(
                                              label: Text('Entity',
                                                  style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      fontSize: 13))),
                                          DataColumn(
                                              label: Text('Details',
                                                  style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      fontSize: 13))),
                                          DataColumn(
                                              label: Text('Timestamp',
                                                  style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      fontSize: 13))),
                                        ],
                                        rows: _filteredLogs.map((log) {
                                          return DataRow(
                                            onSelectChanged: (_) =>
                                                _showLogDetails(log),
                                            cells: [
                                              DataCell(ConstrainedBox(
                                                constraints:
                                                    const BoxConstraints(
                                                        maxWidth: 120),
                                                child: Text(
                                                  log.userName ?? log.userId,
                                                  style: const TextStyle(
                                                      fontSize: 12),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  maxLines: 1,
                                                ),
                                              )),
                                              DataCell(ConstrainedBox(
                                                constraints:
                                                    const BoxConstraints(
                                                        maxWidth: 180),
                                                child: Text(
                                                  log.module,
                                                  style: const TextStyle(
                                                      fontSize: 12),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  maxLines: 1,
                                                ),
                                              )),
                                              DataCell(ConstrainedBox(
                                                constraints:
                                                    const BoxConstraints(
                                                        maxWidth: 100),
                                                child: Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 8,
                                                      vertical: 4),
                                                  decoration: BoxDecoration(
                                                    color: _getActionColor(
                                                            log.action)
                                                        .withValues(alpha: 0.1),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            4),
                                                  ),
                                                  child: Text(
                                                    log.action,
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: _getActionColor(
                                                          log.action),
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                ),
                                              )),
                                              DataCell(ConstrainedBox(
                                                constraints:
                                                    const BoxConstraints(
                                                        maxWidth: 120),
                                                child: Text(
                                                  '${log.entityType}${log.entityName != null ? ': ${log.entityName}' : ''}',
                                                  style: const TextStyle(
                                                      fontSize: 12),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  maxLines: 1,
                                                ),
                                              )),
                                              DataCell(ConstrainedBox(
                                                constraints:
                                                    const BoxConstraints(
                                                        maxWidth: 200),
                                                child: Text(
                                                  log.details ?? '-',
                                                  style: const TextStyle(
                                                      fontSize: 12),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  maxLines: 1,
                                                ),
                                              )),
                                              DataCell(ConstrainedBox(
                                                constraints:
                                                    const BoxConstraints(
                                                        maxWidth: 120),
                                                child: Text(
                                                  _formatTimestamp(
                                                      log.timestamp),
                                                  style: const TextStyle(
                                                      fontSize: 12),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  maxLines: 1,
                                                ),
                                              )),
                                            ],
                                          );
                                        }).toList(),
                                      ),
                                    ),
                                  ),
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

  Color _getActionColor(String action) {
    switch (action.toLowerCase()) {
      case 'created':
        return Colors.green;
      case 'updated':
      case 'edited':
        return Colors.blue;
      case 'deleted':
        return Colors.red;
      case 'viewed':
        return Colors.grey;
      default:
        return Colors.orange;
    }
  }
}
