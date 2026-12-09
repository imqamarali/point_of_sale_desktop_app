import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/system_configuration.dart';
import '../../services/settings_service.dart';
import '../../widgets/custom_dialog.dart';
import '../../providers/session_provider.dart';
import 'package:point_of_sale/theme/ace.dart';

class SystemConfigurationScreen extends StatefulWidget {
  const SystemConfigurationScreen({super.key});

  @override
  State<SystemConfigurationScreen> createState() =>
      _SystemConfigurationScreenState();
}

class _SystemConfigurationScreenState extends State<SystemConfigurationScreen> {
  List<SystemConfiguration> _configurations = [];
  SystemConfiguration? _defaultConfiguration;
  bool _isLoading = true;

  // Common currencies
  final List<Map<String, String>> _commonCurrencies = [
    {'code': 'USD', 'symbol': '\$', 'name': 'US Dollar'},
    {'code': 'EUR', 'symbol': '€', 'name': 'Euro'},
    {'code': 'GBP', 'symbol': '£', 'name': 'British Pound'},
    {'code': 'JPY', 'symbol': '¥', 'name': 'Japanese Yen'},
    {'code': 'AUD', 'symbol': 'A\$', 'name': 'Australian Dollar'},
    {'code': 'CAD', 'symbol': 'C\$', 'name': 'Canadian Dollar'},
    {'code': 'CHF', 'symbol': 'CHF', 'name': 'Swiss Franc'},
    {'code': 'CNY', 'symbol': '¥', 'name': 'Chinese Yuan'},
    {'code': 'INR', 'symbol': '₹', 'name': 'Indian Rupee'},
    {'code': 'SGD', 'symbol': 'S\$', 'name': 'Singapore Dollar'},
    {'code': 'AED', 'symbol': 'د.إ', 'name': 'UAE Dirham'},
    {'code': 'SAR', 'symbol': '﷼', 'name': 'Saudi Riyal'},
    {'code': 'PKR', 'symbol': '₨', 'name': 'Pakistani Rupee'},
    {'code': 'BHD', 'symbol': '.د.ب', 'name': 'Bahraini Dinar'},
    {'code': 'KWD', 'symbol': 'د.ك', 'name': 'Kuwaiti Dinar'},
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });
    try {
      await SettingsService.initializeSystemConfiguration();
      if (mounted) {
        setState(() {
          _configurations = SettingsService.getSystemConfigurations();
          _defaultConfiguration = SettingsService.getDefaultCurrency();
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

  Future<void> _addCurrency(Map<String, String> currency) async {
    try {
      final sessionProvider =
          Provider.of<SessionProvider>(context, listen: false);
      final currentUser = sessionProvider.currentUser;

      final config = SystemConfiguration(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        currencyCode: currency['code']!,
        currencySymbol: currency['symbol']!,
        currencyName: currency['name']!,
        isDefault: _configurations.isEmpty, // First currency is default
        createdAt: DateTime.now(),
      );

      await SettingsService.createSystemConfiguration(config,
          userId: currentUser?.id);
      _loadData();

      if (mounted) {
        SuccessDialog.show(
          context: context,
          title: 'Success',
          message: 'Currency added successfully.',
        );
      }
    } catch (e) {
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Error',
          message: 'Failed to add currency: $e',
        );
      }
    }
  }

  Future<void> _setAsDefault(SystemConfiguration config) async {
    try {
      final sessionProvider =
          Provider.of<SessionProvider>(context, listen: false);
      final currentUser = sessionProvider.currentUser;

      await SettingsService.setDefaultCurrency(config.id,
          userId: currentUser?.id);
      _loadData();

      if (mounted) {
        SuccessDialog.show(
          context: context,
          title: 'Success',
          message: 'Default currency updated successfully.',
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

  Future<void> _deleteConfiguration(SystemConfiguration config) async {
    if (config.isDefault) {
      ErrorDialog.show(
        context: context,
        title: 'Error',
        message:
            'Cannot delete the default currency. Please set another currency as default first.',
      );
      return;
    }

    final confirm = await ConfirmationDialog.show(
      context: context,
      title: 'Delete Currency',
      message:
          'Are you sure you want to delete "${config.currencyName}" (${config.currencyCode})?',
      confirmText: 'Delete',
      cancelText: 'Cancel',
      isDanger: true,
      icon: Icons.delete_outline,
    );

    if (confirm == true && mounted) {
      try {
        final sessionProvider =
            Provider.of<SessionProvider>(context, listen: false);
        final currentUser = sessionProvider.currentUser;

        await SettingsService.deleteSystemConfiguration(config.id,
            userId: currentUser?.id);
        _loadData();

        if (mounted) {
          SuccessDialog.show(
            context: context,
            title: 'Success',
            message: 'Currency deleted successfully.',
          );
        }
      } catch (e) {
        if (mounted) {
          ErrorDialog.show(
            context: context,
            title: 'Error',
            message: 'Failed to delete currency: $e',
          );
        }
      }
    }
  }

  void _showAddCurrencyDialog() {
    final theme = Theme.of(context);
    final availableCurrencies = _commonCurrencies.where((currency) {
      return !_configurations
          .any((config) => config.currencyCode == currency['code']);
    }).toList();

    if (availableCurrencies.isEmpty) {
      ErrorDialog.show(
        context: context,
        title: 'Info',
        message: 'All common currencies have been added.',
      );
      return;
    }

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: theme.scaffoldBackgroundColor,
        title: Text(
          'Add Currency',
          style: TextStyle(
            color: theme.textTheme.titleLarge?.color,
          ),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: availableCurrencies.length,
            itemBuilder: (context, index) {
              final currency = availableCurrencies[index];
              return ListTile(
                leading: Text(
                  currency['symbol']!,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: theme.primaryColor,
                  ),
                ),
                title: Text(
                  currency['name']!,
                  style: TextStyle(
                    color: theme.textTheme.titleLarge?.color,
                  ),
                ),
                subtitle: Text(
                  currency['code']!,
                  style: TextStyle(
                    color: theme.textTheme.bodyMedium?.color,
                  ),
                ),
                onTap: () {
                  Navigator.of(dialogContext).pop();
                  _addCurrency(currency);
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(
              'Cancel',
              style: TextStyle(color: theme.textTheme.bodyMedium?.color),
            ),
          ),
        ],
      ),
    );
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
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 8),
                const Text(
                  'System Configuration',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w400,
                    color: Ace.title,
                  ),
                ),
                const Spacer(),
                ElevatedButton.icon(
                  onPressed: _showAddCurrencyDialog,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add Currency'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.primaryColor,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          // Content
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _configurations.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.currency_exchange,
                              size: 64,
                              color: theme.textTheme.bodyMedium?.color
                                  ?.withValues(alpha: 0.5),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'No currencies configured',
                              style: TextStyle(
                                fontSize: 18,
                                color: theme.textTheme.bodyMedium?.color,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Add a currency to get started',
                              style: TextStyle(
                                fontSize: 14,
                                color: theme.textTheme.bodyMedium?.color
                                    ?.withValues(alpha: 0.7),
                              ),
                            ),
                          ],
                        ),
                      )
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_defaultConfiguration != null)
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color:
                                      theme.primaryColor.withValues(alpha: 0.1),
                                  border: Border.all(
                                    color: theme.primaryColor,
                                    width: 2,
                                  ),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.star,
                                      color: theme.primaryColor,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Default Currency',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: theme.primaryColor,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${_defaultConfiguration!.currencySymbol} ${_defaultConfiguration!.currencyName} (${_defaultConfiguration!.currencyCode})',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600,
                                              color: theme
                                                  .textTheme.titleLarge?.color,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            const SizedBox(height: 12),
                            Text(
                              'All Currencies',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: theme.textTheme.titleLarge?.color,
                              ),
                            ),
                            const SizedBox(height: 10),
                            ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: _configurations.length,
                              itemBuilder: (context, index) {
                                final config = _configurations[index];
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  decoration: BoxDecoration(
                                    color: theme.cardColor,
                                    border: Border.all(
                                      color: config.isDefault
                                          ? theme.primaryColor
                                          : theme.dividerColor,
                                    ),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                  child: ListTile(
                                    leading: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: config.isDefault
                                            ? theme.primaryColor
                                                .withValues(alpha: 0.1)
                                            : theme.cardColor,
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                      child: Text(
                                        config.currencySymbol,
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: config.isDefault
                                              ? theme.primaryColor
                                              : theme
                                                  .textTheme.titleLarge?.color,
                                        ),
                                      ),
                                    ),
                                    title: Text(
                                      config.currencyName,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color:
                                            theme.textTheme.titleLarge?.color,
                                      ),
                                    ),
                                    subtitle: Text(
                                      config.currencyCode,
                                      style: TextStyle(
                                        color:
                                            theme.textTheme.bodyMedium?.color,
                                      ),
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (config.isDefault)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: theme.primaryColor,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: const Text(
                                              'Default',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.white,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          )
                                        else
                                          TextButton(
                                            onPressed: () =>
                                                _setAsDefault(config),
                                            child: Text(
                                              'Set as Default',
                                              style: TextStyle(
                                                color: theme.primaryColor,
                                              ),
                                            ),
                                          ),
                                        const SizedBox(width: 8),
                                        IconButton(
                                          icon: const Icon(
                                            Icons.delete,
                                            size: 20,
                                            color: Colors.red,
                                          ),
                                          onPressed: () =>
                                              _deleteConfiguration(config),
                                          tooltip: 'Delete',
                                        ),
                                      ],
                                    ),
                                  ),
                                );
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
