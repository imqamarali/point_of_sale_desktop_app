import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/account.dart';
import '../../models/system_configuration.dart';
import '../../providers/session_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/account_management_service.dart';
import '../../services/settings_service.dart';
import '../../services/activity_log_service.dart';
import '../../widgets/custom_dialog.dart';
import 'package:point_of_sale/theme/ace.dart';

class SystemControlsScreen extends StatefulWidget {
  const SystemControlsScreen({super.key});

  @override
  State<SystemControlsScreen> createState() => _SystemControlsScreenState();
}

class _SystemControlsScreenState extends State<SystemControlsScreen> {
  bool _isLoading = true;
  List<SystemConfiguration> _configurations = [];
  SystemConfiguration? _defaultConfiguration;

  // Default accounts (loaded from settings.json via SettingsProvider)
  final Map<String, String> _accountNameById = {};
  List<Account> _accounts = [];

  // Theme and Colors state
  late String _selectedThemeMode;
  late String _primaryColor;
  late String _secondaryColor;
  late String _buttonColor;
  late String _backgroundColor;
  late String _foregroundColor;

  // All common currencies
  final List<Map<String, String>> _commonCurrencies = const [
    {'code': 'USD', 'symbol': r'$', 'name': 'US Dollar'},
    {'code': 'EUR', 'symbol': '€', 'name': 'Euro'},
    {'code': 'GBP', 'symbol': '£', 'name': 'British Pound'},
    {'code': 'JPY', 'symbol': '¥', 'name': 'Japanese Yen'},
    {'code': 'AUD', 'symbol': r'A$', 'name': 'Australian Dollar'},
    {'code': 'CAD', 'symbol': r'C$', 'name': 'Canadian Dollar'},
    {'code': 'CHF', 'symbol': 'CHF', 'name': 'Swiss Franc'},
    {'code': 'CNY', 'symbol': '¥', 'name': 'Chinese Yuan'},
    {'code': 'INR', 'symbol': '₹', 'name': 'Indian Rupee'},
    {'code': 'SGD', 'symbol': r'S$', 'name': 'Singapore Dollar'},
    {'code': 'AED', 'symbol': 'د.إ', 'name': 'UAE Dirham'},
    {'code': 'SAR', 'symbol': '﷼', 'name': 'Saudi Riyal'},
    {'code': 'PKR', 'symbol': '₨', 'name': 'Pakistani Rupee'},
    {'code': 'BHD', 'symbol': '.د.ب', 'name': 'Bahraini Dinar'},
    {'code': 'KWD', 'symbol': 'د.ك', 'name': 'Kuwaiti Dinar'},
  ];

  @override
  void initState() {
    super.initState();
    final settingsProvider =
        Provider.of<SettingsProvider>(context, listen: false);
    final settings = settingsProvider.settings;
    _selectedThemeMode = settings.themeMode;
    _primaryColor = settings.primaryColor;
    _secondaryColor = settings.secondaryColor;
    _buttonColor = settings.buttonColor;
    _backgroundColor = settings.backgroundColor;
    _foregroundColor = settings.foregroundColor;
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final sessionProvider =
          Provider.of<SessionProvider>(context, listen: false);
      final currentUser = sessionProvider.currentUser;

      // Load existing configurations (this will initialize if file doesn't exist)
      await SettingsService.initializeSystemConfiguration();
      var existing = SettingsService.getSystemConfigurations();

      // Only seed currencies if no configurations exist (first time setup)
      if (existing.isEmpty) {
        for (final currency in _commonCurrencies) {
          final isPKR = currency['code'] == 'PKR';
          final config = SystemConfiguration(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            currencyCode: currency['code']!,
            currencySymbol: currency['symbol']!,
            currencyName: currency['name']!,
            isDefault: isPKR,
            createdAt: DateTime.now(),
          );
          await SettingsService.createSystemConfiguration(
            config,
            userId: currentUser?.id,
          );
        }
        // Reload after seeding
        await SettingsService.initializeSystemConfiguration();
      }

      // Load configurations without modifying them
      final allConfigurations = SettingsService.getSystemConfigurations();

      // Sort: default first, then alphabetically
      final configs = List<SystemConfiguration>.from(allConfigurations);
      configs.sort((a, b) {
        if (a.isDefault && !b.isDefault) return -1;
        if (!a.isDefault && b.isDefault) return 1;
        return a.currencyCode.compareTo(b.currencyCode);
      });

      final defaultConfig = SettingsService.getDefaultCurrency();

      if (!mounted) return;
      setState(() {
        _configurations = configs;
        _defaultConfiguration = defaultConfig;
        _isLoading = false;
      });

      // Prime accounts cache for Default Accounts tab
      await AccountManagementService.initialize();
      if (!mounted) return;
      final accounts = AccountManagementService.getAccounts();
      setState(() {
        _accounts = accounts;
        _accountNameById
          ..clear()
          ..addEntries(accounts.map((a) => MapEntry(a.id, a.name)));
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _setAsDefault(SystemConfiguration config) async {
    // Check if already default
    if (_defaultConfiguration != null &&
        config.id == _defaultConfiguration!.id) {
      return;
    }

    // Show confirmation dialog
    final confirmed = await ConfirmationDialog.show(
      context: context,
      title: 'Set Default Currency',
      message:
          'Are you sure you want to set "${config.currencyName} (${config.currencyCode})" as the default currency?\n\nThis will update the currency symbol across all screens where amounts are displayed.',
      confirmText: 'Confirm',
      cancelText: 'Cancel',
      icon: Icons.currency_exchange,
    );

    if (confirmed != true || !mounted) {
      return;
    }

    try {
      final sessionProvider =
          Provider.of<SessionProvider>(context, listen: false);
      final currentUser = sessionProvider.currentUser;

      await SettingsService.setDefaultCurrency(
        config.id,
        userId: currentUser?.id,
      );

      await SettingsService.initializeSystemConfiguration();
      if (!mounted) return;
      setState(() {
        _configurations = SettingsService.getSystemConfigurations();
        _defaultConfiguration = SettingsService.getDefaultCurrency();
      });

      if (mounted) {
        SuccessDialog.show(
          context: context,
          title: 'Success',
          message:
              'Default currency has been updated to ${config.currencyName} (${config.currencyCode}).',
        );
      }
    } catch (e) {
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Error',
          message: 'Failed to update default currency: $e',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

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
            child: const Row(
              children: [
                Text(
                  'System Controls',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w400,
                    color: Ace.title,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 1400;
                final isMedium = constraints.maxWidth >= 980;
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: isWide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                                child: _buildDefaultAccountsCompact(theme)),
                            const SizedBox(width: 16),
                            Expanded(child: _buildCurrencyCompact(theme)),
                            const SizedBox(width: 16),
                            Expanded(child: _buildThemeAndColors(theme)),
                          ],
                        )
                      : isMedium
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                        child: _buildDefaultAccountsCompact(
                                            theme)),
                                    const SizedBox(width: 16),
                                    Expanded(
                                        child: _buildCurrencyCompact(theme)),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                _buildThemeAndColors(theme),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildDefaultAccountsCompact(theme),
                                const SizedBox(height: 10),
                                _buildCurrencyCompact(theme),
                                const SizedBox(height: 10),
                                _buildThemeAndColors(theme),
                              ],
                            ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _moduleLabel(String route) {
    switch (route) {
      case '/sales/pos':
        return 'POS Billing';
      case '/inventory/purchase':
        return 'Inventory Purchase';
      default:
        return route;
    }
  }

  String _accountName(String? id) {
    if (id == null || id.isEmpty) return '-';
    return _accountNameById[id] ?? id;
  }

  String? _safeAccountId(String? id) {
    if (id == null || id.isEmpty) return null;
    // Only allow IDs that exist in the loaded accounts list
    final ok = _accountNameById.containsKey(id);
    return ok ? id : null;
  }

  Future<void> _confirmAndSetDefaultAccount({
    required String route,
    required String field, // debitAccountId | creditAccountId
    required String? newAccountId,
  }) async {
    if (newAccountId == null || newAccountId.isEmpty) return;

    final settingsProvider =
        Provider.of<SettingsProvider>(context, listen: false);
    final current = settingsProvider.settings.salesBillingAccountDefaults;
    final oldId = current[route]?[field];
    if (oldId == newAccountId) return;

    // prevent same debit/credit
    final otherField =
        field == 'debitAccountId' ? 'creditAccountId' : 'debitAccountId';
    final otherId = current[route]?[otherField];
    if (otherId != null && otherId == newAccountId) {
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Validation',
          message: 'Debit and Credit accounts cannot be the same.',
        );
      }
      setState(() {});
      return;
    }

    final moduleName = _moduleLabel(route);
    final oldName = _accountName(oldId);
    final newName = _accountName(newAccountId);

    final ok = await ConfirmationDialog.show(
      context: context,
      title: 'Change Default Account',
      message:
          'Change $moduleName ${field == 'debitAccountId' ? 'Debit' : 'Credit'} account?\n\nFrom: $oldName\nTo: $newName',
      confirmText: 'Change',
      cancelText: 'Cancel',
      icon: Icons.swap_horiz,
    );
    if (ok != true) {
      setState(() {});
      return;
    }

    final updated = <String, Map<String, String>>{}..addAll(current);
    final m = <String, String>{}..addAll(updated[route] ?? const {});
    m[field] = newAccountId;
    updated[route] = m;

    final sessionProvider =
        Provider.of<SessionProvider>(context, listen: false);
    final currentUser = sessionProvider.currentUser;

    await settingsProvider.updateSettings(
      settingsProvider.settings.copyWith(salesBillingAccountDefaults: updated),
    );

    // Log activity
    if (currentUser != null) {
      await ActivityLogService.log(
        userId: currentUser.id,
        userName: currentUser.fullName ?? currentUser.username,
        module: 'Settings',
        action: 'Updated',
        entityType: 'Default Account',
        entityId: null,
        entityName:
            '$moduleName ${field == 'debitAccountId' ? 'Debit' : 'Credit'}',
        details: 'Updated default account for $moduleName: $oldName → $newName',
        changes: {
          'route': route,
          'field': field,
          'oldAccount': oldName,
          'newAccount': newName,
        },
      );
    }
  }

  Future<void> _showCurrencyChangeDialog(ThemeData theme) async {
    if (_configurations.isEmpty) return;
    final current = _defaultConfiguration;
    String? selectedId = current?.id;

    final result = await CustomDialog.show<bool>(
      context: context,
      title: 'Change Default Currency',
      icon: Icons.currency_exchange,
      width: 560,
      actions: const [
        CustomDialogAction(label: 'Cancel', returnValue: false),
        CustomDialogAction(label: 'Change', isPrimary: true, returnValue: true),
      ],
      content: StatefulBuilder(
        builder: (context, setLocal) {
          return DropdownButtonFormField<String>(
            initialValue: selectedId,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'Default Currency',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(2),
              ),
              isDense: true,
            ),
            items: _configurations
                .map(
                  (c) => DropdownMenuItem<String>(
                    value: c.id,
                    child: Text(
                        '${c.currencyCode} (${c.currencySymbol}) - ${c.currencyName}'),
                  ),
                )
                .toList(),
            onChanged: (v) => setLocal(() => selectedId = v),
          );
        },
      ),
    );

    if (result != true) return;
    if (selectedId == null || selectedId == current?.id) return;
    final selected = _configurations.firstWhere((c) => c.id == selectedId,
        orElse: () => _configurations.first);
    await _setAsDefault(selected);
  }

  Widget _buildDefaultAccountsCompact(ThemeData theme) {
    final settingsProvider = Provider.of<SettingsProvider>(context);
    final defaults = settingsProvider.settings.salesBillingAccountDefaults;
    final accounts = List<Account>.from(_accounts)
      ..sort((a, b) => a.accountNumber.compareTo(b.accountNumber));

    final dropdownItems = accounts
        .map(
          (a) => DropdownMenuItem<String>(
            value: a.id,
            child: Text(
              '${a.accountNumber} - ${a.name}',
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
        )
        .toList();

    const routes = [
      '/sales/pos',
      '/inventory/purchase',
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Default Accounts',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: theme.textTheme.titleLarge?.color,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Used for auto-created vouchers in Sales & Billing.',
            style: TextStyle(
              fontSize: 12,
              color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.75),
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;

              const columnSpacing = 12.0;
              const horizontalMargin = 12.0;
              const minModuleW = 140.0;
              const maxModuleW = 220.0;
              const minFieldW = 200.0;
              const maxFieldW = 360.0;

              // Prefer fitting all columns in the available parent width.
              final moduleW = (w * 0.24).clamp(minModuleW, maxModuleW);
              final availableForFields =
                  w - moduleW - (columnSpacing * 2) - (horizontalMargin * 2);
              var fieldW = availableForFields / 2;
              final needsScroll = fieldW < minFieldW;
              if (needsScroll) {
                fieldW = minFieldW;
              } else {
                fieldW = fieldW.clamp(minFieldW, maxFieldW);
              }
              final debitW = fieldW;
              final creditW = fieldW;

              final tableMinWidth = moduleW +
                  debitW +
                  creditW +
                  (columnSpacing * 2) +
                  (horizontalMargin * 2);
              final effectiveMinWidth = w > tableMinWidth ? w : tableMinWidth;

              Widget accountField({
                required String? value,
                required String route,
                required String field,
              }) {
                return SizedBox(
                  width: field == 'debitAccountId' ? debitW : creditW,
                  child: DropdownButtonFormField<String>(
                    initialValue: value,
                    isExpanded: true,
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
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
                    ),
                    hint: const Text('-'),
                    items: dropdownItems,
                    onChanged: (v) => _confirmAndSetDefaultAccount(
                      route: route,
                      field: field,
                      newAccountId: v,
                    ),
                  ),
                );
              }

              return Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  border: Border.all(color: theme.dividerColor),
                  borderRadius: BorderRadius.circular(2),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: effectiveMinWidth),
                    child: DataTable(
                      border: Ace.tableBorder(context),
                      headingRowHeight: 34,
                      dataRowMinHeight: 34,
                      dataRowMaxHeight: 48,
                      columnSpacing: columnSpacing,
                      horizontalMargin: horizontalMargin,
                      headingTextStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: theme.textTheme.titleLarge?.color,
                      ),
                      dataTextStyle: TextStyle(
                        fontSize: 12,
                        color: theme.textTheme.bodyMedium?.color,
                      ),
                      columns: [
                        DataColumn(
                          label: SizedBox(
                            width: moduleW,
                            child: const Text('Module'),
                          ),
                        ),
                        DataColumn(
                          label: SizedBox(
                            width: debitW,
                            child: const Text('Debit'),
                          ),
                        ),
                        DataColumn(
                          label: SizedBox(
                            width: creditW,
                            child: const Text('Credit'),
                          ),
                        ),
                      ],
                      rows: routes.map((route) {
                        final debitId =
                            _safeAccountId(defaults[route]?['debitAccountId']);
                        final creditId =
                            _safeAccountId(defaults[route]?['creditAccountId']);
                        final moduleName = _moduleLabel(route);
                        return DataRow(
                          cells: [
                            DataCell(
                              SizedBox(
                                width: moduleW,
                                child: Text(
                                  moduleName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            DataCell(
                              accountField(
                                value: debitId,
                                route: route,
                                field: 'debitAccountId',
                              ),
                            ),
                            DataCell(
                              accountField(
                                value: creditId,
                                route: route,
                                field: 'creditAccountId',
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
        ],
      ),
    );
  }

  Widget _buildCurrencyCompact(ThemeData theme) {
    if (_isLoading) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(color: theme.dividerColor),
        ),
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    final current = _defaultConfiguration;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Currency',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: theme.textTheme.titleLarge?.color,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Select the default system currency.',
            style: TextStyle(
              fontSize: 12,
              color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.75),
            ),
          ),
          const SizedBox(height: 12),
          if (current == null)
            Text(
              'No default currency selected',
              style: TextStyle(
                fontSize: 13,
                color: theme.textTheme.bodyMedium?.color,
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${current.currencyCode} (${current.currencySymbol}) - ${current.currencyName}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: theme.textTheme.bodyMedium?.color,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: () => _showCurrencyChangeDialog(theme),
                  icon: const Icon(Icons.edit, size: 16),
                  label: const Text('Change'),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Color _hexToColor(String hexString) {
    final hexCode = hexString.replaceAll('#', '');
    if (hexCode.length == 6) {
      return Color(int.parse('FF$hexCode', radix: 16));
    } else if (hexCode.length == 8) {
      return Color(int.parse(hexCode, radix: 16));
    }
    return const Color(0xFF10A37F);
  }

  String _colorToHex(Color color) {
    final rgb = color.toARGB32();
    return '#${rgb.toRadixString(16).substring(2).toUpperCase()}';
  }

  Future<void> _pickColor(
    BuildContext context,
    String currentColor,
    Function(String) onColorChanged,
  ) async {
    final Color current = _hexToColor(currentColor);
    final Color? picked = await showDialog<Color>(
      context: context,
      builder: (context) => _ColorPickerDialog(initialColor: current),
    );
    if (picked != null) {
      onColorChanged(_colorToHex(picked));
    }
  }

  Future<void> _saveThemeAndColors() async {
    final settingsProvider =
        Provider.of<SettingsProvider>(context, listen: false);
    final currentSettings = settingsProvider.settings;

    final updatedSettings = currentSettings.copyWith(
      themeMode: _selectedThemeMode,
      primaryColor: _primaryColor,
      secondaryColor: _secondaryColor,
      buttonColor: _buttonColor,
      backgroundColor: _backgroundColor,
      foregroundColor: _foregroundColor,
    );

    try {
      final sessionProvider =
          Provider.of<SessionProvider>(context, listen: false);
      final currentUser = sessionProvider.currentUser;

      // Get old values for logging
      final oldThemeMode = currentSettings.themeMode;
      final oldPrimaryColor = currentSettings.primaryColor;
      final oldSecondaryColor = currentSettings.secondaryColor;
      final oldButtonColor = currentSettings.buttonColor;
      final oldBackgroundColor = currentSettings.backgroundColor;
      final oldForegroundColor = currentSettings.foregroundColor;

      await settingsProvider.updateSettings(updatedSettings);

      // Log activity
      if (currentUser != null) {
        final changes = <String, dynamic>{};
        if (oldThemeMode != _selectedThemeMode) {
          changes['themeMode'] = '$oldThemeMode → $_selectedThemeMode';
        }
        if (oldPrimaryColor != _primaryColor) {
          changes['primaryColor'] = '$oldPrimaryColor → $_primaryColor';
        }
        if (oldSecondaryColor != _secondaryColor) {
          changes['secondaryColor'] = '$oldSecondaryColor → $_secondaryColor';
        }
        if (oldButtonColor != _buttonColor) {
          changes['buttonColor'] = '$oldButtonColor → $_buttonColor';
        }
        if (oldBackgroundColor != _backgroundColor) {
          changes['backgroundColor'] =
              '$oldBackgroundColor → $_backgroundColor';
        }
        if (oldForegroundColor != _foregroundColor) {
          changes['foregroundColor'] =
              '$oldForegroundColor → $_foregroundColor';
        }

        if (changes.isNotEmpty) {
          await ActivityLogService.log(
            userId: currentUser.id,
            userName: currentUser.fullName ?? currentUser.username,
            module: 'Settings',
            action: 'Updated',
            entityType: 'Theme & Colors',
            entityId: null,
            entityName: 'Appearance Settings',
            details: 'Updated theme and color settings',
            changes: changes,
          );
        }
      }

      if (mounted) {
        SuccessDialog.show(
          context: context,
          title: 'Success',
          message: 'Theme and color settings saved successfully.',
        );
      }
    } catch (e) {
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Error',
          message: 'Failed to save theme settings: $e',
        );
      }
    }
  }

  Widget _buildColorPicker(
    String label,
    String colorHex,
    Function(String) onColorChanged,
  ) {
    final color = _hexToColor(colorHex);
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: () => _pickColor(context, colorHex, onColorChanged),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(
            color: theme.dividerColor,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
                border: Border.all(
                  color: theme.dividerColor,
                  width: 1.5,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              fit: FlexFit.loose,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: theme.textTheme.bodyLarge?.color,
                    ),
                  ),
                  Text(
                    colorHex,
                    style: TextStyle(
                      fontSize: 9,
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
    );
  }

  Widget _buildThemeAndColors(ThemeData theme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Theme & Colors',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: theme.textTheme.titleLarge?.color,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Customize appearance settings.',
            style: TextStyle(
              fontSize: 12,
              color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.75),
            ),
          ),
          const SizedBox(height: 10),
          // Theme Mode
          Text(
            'Theme Mode',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: theme.textTheme.bodyLarge?.color,
            ),
          ),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: 'light',
                label: Text('Light', style: TextStyle(fontSize: 11)),
                icon: Icon(Icons.light_mode, size: 16),
              ),
              ButtonSegment(
                value: 'dark',
                label: Text('Dark', style: TextStyle(fontSize: 11)),
                icon: Icon(Icons.dark_mode, size: 16),
              ),
              ButtonSegment(
                value: 'system',
                label: Text('System', style: TextStyle(fontSize: 11)),
                icon: Icon(Icons.brightness_auto, size: 16),
              ),
            ],
            selected: {_selectedThemeMode},
            onSelectionChanged: (Set<String> newSelection) {
              setState(() {
                _selectedThemeMode = newSelection.first;
              });
              _saveThemeAndColors();
            },
          ),
          const SizedBox(height: 10),
          // Colors
          Text(
            'Colors',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: theme.textTheme.bodyLarge?.color,
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: IntrinsicWidth(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildColorPicker(
                    'Primary',
                    _primaryColor,
                    (color) {
                      setState(() => _primaryColor = color);
                      _saveThemeAndColors();
                    },
                  ),
                  const SizedBox(width: 8),
                  _buildColorPicker(
                    'Secondary',
                    _secondaryColor,
                    (color) {
                      setState(() => _secondaryColor = color);
                      _saveThemeAndColors();
                    },
                  ),
                  const SizedBox(width: 8),
                  _buildColorPicker(
                    'Button',
                    _buttonColor,
                    (color) {
                      setState(() => _buttonColor = color);
                      _saveThemeAndColors();
                    },
                  ),
                  const SizedBox(width: 8),
                  _buildColorPicker(
                    'Background',
                    _backgroundColor,
                    (color) {
                      setState(() => _backgroundColor = color);
                      _saveThemeAndColors();
                    },
                  ),
                  const SizedBox(width: 8),
                  _buildColorPicker(
                    'Foreground',
                    _foregroundColor,
                    (color) {
                      setState(() => _foregroundColor = color);
                      _saveThemeAndColors();
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ColorPickerDialog extends StatefulWidget {
  final Color initialColor;

  const _ColorPickerDialog({required this.initialColor});

  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  late Color _selectedColor;

  final List<Color> _presetColors = [
    const Color(0xFF10A37F), // Primary green
    const Color(0xFF71717A), // Secondary gray
    const Color(0xFF202123), // Dark text
    const Color(0xFFFFFFFF), // White
    const Color(0xFF000000), // Black
    const Color(0xFF3B82F6), // Blue
    const Color(0xFFEF4444), // Red
    const Color(0xFFF59E0B), // Orange
    const Color(0xFF8B5CF6), // Purple
    const Color(0xFFEC4899), // Pink
    const Color(0xFF06B6D4), // Cyan
    const Color(0xFF10B981), // Green
  ];

  @override
  void initState() {
    super.initState();
    _selectedColor = widget.initialColor;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Select Color'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Preset Colors
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: _presetColors.map((color) {
                final isSelected =
                    _selectedColor.toARGB32() == color.toARGB32();
                return GestureDetector(
                  onTap: () => setState(() => _selectedColor = color),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected
                            ? theme.primaryColor
                            : Colors.grey.shade300,
                        width: isSelected ? 3 : 1,
                      ),
                    ),
                    child: isSelected
                        ? const Icon(Icons.check, color: Colors.white, size: 24)
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            // RGB Sliders
            Text(
              'RGB Values',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: theme.textTheme.bodyLarge?.color,
              ),
            ),
            const SizedBox(height: 12),
            _buildColorSlider(
              'Red',
              (_selectedColor.r * 255).toDouble(),
              (value) => setState(() {
                final r = value.toInt().clamp(0, 255);
                final g = (_selectedColor.g * 255).toInt().clamp(0, 255);
                final b = (_selectedColor.b * 255).toInt().clamp(0, 255);
                _selectedColor = Color.fromARGB(255, r, g, b);
              }),
            ),
            _buildColorSlider(
              'Green',
              (_selectedColor.g * 255).toDouble(),
              (value) => setState(() {
                final r = (_selectedColor.r * 255).toInt().clamp(0, 255);
                final g = value.toInt().clamp(0, 255);
                final b = (_selectedColor.b * 255).toInt().clamp(0, 255);
                _selectedColor = Color.fromARGB(255, r, g, b);
              }),
            ),
            _buildColorSlider(
              'Blue',
              (_selectedColor.b * 255).toDouble(),
              (value) => setState(() {
                final r = (_selectedColor.r * 255).toInt().clamp(0, 255);
                final g = (_selectedColor.g * 255).toInt().clamp(0, 255);
                final b = value.toInt().clamp(0, 255);
                _selectedColor = Color.fromARGB(255, r, g, b);
              }),
            ),
            const SizedBox(height: 10),
            // Preview
            Container(
              width: double.infinity,
              height: 60,
              decoration: BoxDecoration(
                color: _selectedColor,
                borderRadius: BorderRadius.circular(2),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Center(
                child: Text(
                  '#${_selectedColor.toARGB32().toRadixString(16).substring(2).toUpperCase()}',
                  style: TextStyle(
                    color: _selectedColor.computeLuminance() > 0.5
                        ? Colors.black
                        : Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(_selectedColor),
          child: const Text('OK'),
        ),
      ],
    );
  }

  Widget _buildColorSlider(
    String label,
    double value,
    ValueChanged<double> onChanged,
  ) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                color: theme.textTheme.bodyMedium?.color,
              ),
            ),
            Text(
              value.toInt().toString(),
              style: TextStyle(
                color: theme.textTheme.bodyMedium?.color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        Slider(
          value: value,
          min: 0,
          max: 255,
          divisions: 255,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
