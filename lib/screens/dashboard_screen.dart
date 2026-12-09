import '../widgets/ace_breadcrumbs.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:provider/provider.dart';
import 'package:responsive_framework/responsive_framework.dart';

import '../providers/navigation_provider.dart';
import '../providers/loading_provider.dart';
import '../providers/session_provider.dart';
import '../services/user_management_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/app_navbar.dart';
import '../widgets/loading_overlay.dart';
import '../widgets/access_denied_view.dart';
import 'dashboard_content.dart';
import '../server/database_file_service.dart';
import '../widgets/custom_dialog.dart';

// Sales screens
import 'sales/pos_dashboard_screen.dart';
import 'sales/pos_billing_screen.dart';
import 'sales/sales_invoice_screen.dart';
import 'sales/sales_return_screen.dart';
import 'pos/pos_ecommerce_dashboard_screen.dart';

// Users screens
import 'users/users_dashboard_screen.dart';
import 'users/users_list_screen.dart';
import 'users/roles_screen.dart';
import 'users/permissions_screen.dart';
import 'users/activity_logs_screen.dart';

// CRM screens
import 'crm/crm_dashboard_screen.dart';
import 'crm/customers_screen.dart';
import 'crm/customer_groups_screen.dart';
import 'crm/loyalty_program_screen.dart';
import 'crm/customer_ledger_screen.dart';

// Inventory screens
import 'inventory/inventory_dashboard_screen.dart';
import 'inventory/products_screen.dart';
import 'inventory/categories_screen.dart';
import 'inventory/stock_adjustment_screen.dart';
import 'inventory/stock_transfer_screen.dart';
import 'inventory/warehouses_screen.dart';
import 'inventory/reports/stock_report_screen.dart';
import 'inventory/reports/low_stock_report_screen.dart';
import 'inventory/reports/stock_adjustment_report_screen.dart';
import 'inventory/reports/stock_transfer_report_screen.dart';
import 'inventory/reports/inventory_valuation_report_screen.dart';

// Accounts screens
import 'accounts/accounts_dashboard_screen.dart';
import 'accounts/account_groups_screen.dart';
import 'accounts/account_categories_screen.dart';
import 'accounts/accounts_list_screen.dart';
import 'accounts/chart_of_accounts_screen.dart';
import 'accounts/receiving_voucher_screen.dart';
import 'accounts/payment_voucher_screen.dart';
import 'accounts/journal_voucher_screen.dart';
import 'accounts/adjustments_screen.dart';
import 'accounts/trial_balance_screen.dart';
import 'accounts/general_ledger_screen.dart';
import 'accounts/profit_loss_screen.dart';
import 'accounts/balance_sheet_screen.dart';
import 'accounts/pending_approvals_screen.dart';

// Settings screens
import 'settings/company_profile_screen.dart';
import 'settings/taxes_screen.dart';
import 'settings/payment_methods_screen.dart';
import 'settings/system_controls_screen.dart';
import 'settings/backup_restore_screen.dart';
import 'settings/how_it_works_screen.dart';
import 'settings/truncate_system_screen.dart';
import 'settings/admin_area_screen.dart';
import '../providers/settings_provider.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  // Keyboard shortcut tracking
  final FocusNode _keyboardFocusNode = FocusNode();
  String _typedSequence = '';
  static const String _shortcutSequence = 'opensetting';
  static const String _adminAreaShortcut = 'openadminarea';
  static const int _maxShortcutLength = 13; // Length of 'openadminarea'

  @override
  void initState() {
    super.initState();
    // Request focus for keyboard listener
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _keyboardFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _keyboardFocusNode.dispose();
    super.dispose();
  }

  void _handleKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent) {
      // Only process printable characters
      if (event.logicalKey.keyLabel.length == 1) {
        final char = event.logicalKey.keyLabel.toLowerCase();
        setState(() {
          _typedSequence += char;
          // Keep only the last N characters (where N is the max shortcut length)
          if (_typedSequence.length > _maxShortcutLength) {
            _typedSequence = _typedSequence.substring(
              _typedSequence.length - _maxShortcutLength,
            );
          }

          // Check if the typed sequence matches any shortcut
          if (_typedSequence.endsWith(_shortcutSequence)) {
            _typedSequence = ''; // Reset
            _showDatabaseConfiguration();
          } else if (_typedSequence.endsWith(_adminAreaShortcut)) {
            _typedSequence = ''; // Reset
            _navigateToAdminArea();
          }
        });
      }
    }
  }

  void _navigateToAdminArea() {
    try {
      final navProvider =
          Provider.of<NavigationProvider>(context, listen: false);
      navProvider.setCurrentRoute('/settings/admin-area');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error navigating to Admin Area: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Future<void> _showDatabaseConfiguration() async {
    try {
      final settingsProvider =
          Provider.of<SettingsProvider>(context, listen: false);
      final currentSettings = settingsProvider.settings;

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

      await CustomDialog.show(
        context: context,
        title: 'Database Configuration',
        icon: Icons.settings,
        width: 600,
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
                            color:
                                Theme.of(context).textTheme.titleMedium?.color,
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
                            color:
                                Theme.of(context).textTheme.titleMedium?.color,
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
                            selectedSourceTypeNotifier.value =
                                newSelection.first;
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
                              color: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.color,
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
                              color:
                                  Theme.of(context).textTheme.bodySmall?.color,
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
                              color: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.color,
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
                              color: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.color,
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
                              color:
                                  Theme.of(context).textTheme.bodySmall?.color,
                              fontStyle: FontStyle.italic,
                            ),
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
        if (result == true) {
          // Save configuration
          try {
            // Validate appId is not empty
            final newAppId = appIdController.text.trim();
            if (newAppId.isEmpty) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('App ID cannot be empty'),
                    backgroundColor: Colors.red,
                    duration: Duration(seconds: 2),
                  ),
                );
              }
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

            await settingsProvider.updateSettings(updatedSettings);

            // Clear cache to apply new settings immediately
            DatabaseFileService.clearCache();

            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Database configuration saved successfully!'),
                  backgroundColor: Colors.green,
                  duration: Duration(seconds: 2),
                ),
              );
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Failed to save configuration: $e'),
                  backgroundColor: Colors.red,
                  duration: const Duration(seconds: 3),
                ),
              );
            }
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
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error opening configuration: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  String? _extractQueryParam(String route, String paramName) {
    final uri = Uri.tryParse(route);
    if (uri != null && uri.queryParameters.containsKey(paramName)) {
      return uri.queryParameters[paramName];
    }
    return null;
  }

  String _permissionRouteForView(String baseRoute) {
    switch (baseRoute) {
      case '/users':
        return '/users/list';
      case '/inventory':
        return '/inventory/products';
      case '/accounts':
        return '/accounts/groups';
      case '/crm':
        return '/crm/customers';
      default:
        return baseRoute;
    }
  }

  Widget _getBodyContent(
    BuildContext context,
    String route,
    int permissionsCounter,
  ) {
    // Extract base route without query parameters for switch statement
    final baseRoute = route.split('?').first;

    // Block the whole screen if view permission is not granted (dashboard is always accessible).
    final currentUser = Provider.of<SessionProvider>(context).currentUser;
    if (baseRoute != '/dashboard') {
      final permissionRoute = _permissionRouteForView(baseRoute);
      final canView = UserManagementService.hasRoutePermissionType(
        currentUser,
        permissionRoute,
        'view',
      );
      if (!canView) {
        return AccessDeniedView(
          subtitle: 'You do not have permission to view "$permissionRoute".',
          onGoBack: () {
            Provider.of<NavigationProvider>(context, listen: false)
                .setCurrentRoute('/dashboard');
          },
        );
      }
    }

    switch (baseRoute) {
      // Dashboard
      case '/dashboard':
        return const DashboardContent();

      // POS Dashboard (E-commerce style)
      case '/pos-dashboard':
        return const PosEcommerceDashboardScreen();

      // Sales & Billing
      case '/sales':
        return KeyedSubtree(
          key: ValueKey('sales-$permissionsCounter'),
          child: const PosDashboardScreen(),
        );
      case '/sales/pos':
        return KeyedSubtree(
          key: ValueKey('sales-pos-$permissionsCounter'),
          child: const PosBillingScreen(),
        );
      case '/sales/invoice':
        return KeyedSubtree(
          key: ValueKey('sales-invoice-$permissionsCounter'),
          child: const SalesInvoiceScreen(),
        );
      case '/sales/return':
        return KeyedSubtree(
          key: ValueKey('sales-return-$permissionsCounter'),
          child: const SalesReturnScreen(),
        );

      // Users & Access Control
      case '/users':
        return KeyedSubtree(
          key: ValueKey('users-dashboard-$permissionsCounter'),
          child: const UsersDashboardScreen(),
        );
      case '/users/list':
        return KeyedSubtree(
          key: ValueKey('users-list-$permissionsCounter'),
          child: const UsersListScreen(),
        );
      case '/users/roles':
        return KeyedSubtree(
          key: ValueKey('users-roles-$permissionsCounter'),
          child: const RolesScreen(),
        );
      case '/users/permissions':
        return KeyedSubtree(
          key: ValueKey('users-permissions-$permissionsCounter'),
          child: const PermissionsScreen(),
        );
      case '/users/logs':
        return KeyedSubtree(
          key: ValueKey('users-logs-$permissionsCounter'),
          child: const ActivityLogsScreen(),
        );

      // CRM
      case '/crm':
        return const CrmDashboardScreen();
      case '/crm/customers':
        return const CustomersScreen();
      case '/crm/groups':
        return const CustomerGroupsScreen();
      case '/crm/loyalty':
        return const LoyaltyProgramScreen();
      case '/crm/ledger':
        return const CustomerLedgerScreen();

      // Inventory Management
      case '/inventory':
        return KeyedSubtree(
          key: ValueKey('inv-dashboard-$permissionsCounter'),
          child: const InventoryDashboardScreen(),
        );
      case '/inventory/products':
        return KeyedSubtree(
          key: ValueKey('inv-products-$permissionsCounter'),
          child: const ProductsScreen(),
        );
      case '/inventory/categories':
        return KeyedSubtree(
          key: ValueKey('inv-categories-$permissionsCounter'),
          child: const CategoriesScreen(),
        );
      case '/inventory/adjustment':
        return KeyedSubtree(
          key: ValueKey('inv-adjustment-$permissionsCounter'),
          child: const StockAdjustmentScreen(),
        );
      case '/inventory/transfer':
        return KeyedSubtree(
          key: ValueKey('inv-transfer-$permissionsCounter'),
          child: const StockTransferScreen(),
        );
      case '/inventory/warehouses':
        return KeyedSubtree(
          key: ValueKey('inv-warehouses-$permissionsCounter'),
          child: const WarehousesScreen(),
        );
      case '/inventory/reports/stock':
        return KeyedSubtree(
          key: ValueKey('inv-reports-stock-$permissionsCounter'),
          child: const StockReportScreen(),
        );
      case '/inventory/reports/low-stock':
        return KeyedSubtree(
          key: ValueKey('inv-reports-low-stock-$permissionsCounter'),
          child: const LowStockReportScreen(),
        );
      case '/inventory/reports/adjustments':
        return KeyedSubtree(
          key: ValueKey('inv-reports-adjustments-$permissionsCounter'),
          child: const StockAdjustmentReportScreen(),
        );
      case '/inventory/reports/transfers':
        return KeyedSubtree(
          key: ValueKey('inv-reports-transfers-$permissionsCounter'),
          child: const StockTransferReportScreen(),
        );
      case '/inventory/reports/valuation':
        return KeyedSubtree(
          key: ValueKey('inv-reports-valuation-$permissionsCounter'),
          child: const InventoryValuationReportScreen(),
        );

      // Accounts & Finance
      case '/accounts':
        return KeyedSubtree(
          key: ValueKey('acct-dashboard-$permissionsCounter'),
          child: const AccountsDashboardScreen(),
        );
      case '/accounts/groups':
        return KeyedSubtree(
          key: ValueKey('acct-groups-$permissionsCounter'),
          child: const AccountGroupsScreen(),
        );
      case '/accounts/categories':
        return KeyedSubtree(
          key: ValueKey('acct-categories-$permissionsCounter'),
          child: AccountCategoriesScreen(
            filterGroupId: _extractQueryParam(route, 'groupId'),
          ),
        );
      case '/accounts/list':
        return KeyedSubtree(
          key: ValueKey('acct-list-$permissionsCounter'),
          child: AccountsListScreen(
            filterGroupId: _extractQueryParam(route, 'groupId'),
            filterCategoryId: _extractQueryParam(route, 'categoryId'),
          ),
        );
      case '/accounts/chart-of-accounts':
        return KeyedSubtree(
          key: ValueKey('acct-coa-$permissionsCounter'),
          child: const ChartOfAccountsScreen(),
        );
      case '/accounts/transactions/receiving':
        return const ReceivingVoucherScreen();
      case '/accounts/transactions/payment':
        return const PaymentVoucherScreen();
      case '/accounts/transactions/jv':
        return const JournalVoucherScreen();
      case '/accounts/transactions/adjustments':
        return const AdjustmentsScreen();
      case '/accounts/reports/trial-balance':
        return const TrialBalanceScreen();
      case '/accounts/reports/ledger':
        return const GeneralLedgerScreen();
      case '/accounts/reports/profit-loss':
        return const ProfitLossScreen();
      case '/accounts/reports/balance-sheet':
        return const BalanceSheetScreen();
      case '/accounts/pending-approvals':
        return const PendingApprovalsScreen();

      // Settings
      case '/settings':
      case '/settings/company':
        return const CompanyProfileScreen();
      case '/settings/taxes':
        return const TaxesScreen();
      case '/settings/payments':
        return const PaymentMethodsScreen();
      case '/settings/system-controls':
        return const SystemControlsScreen();
      case '/settings/backup':
        return const BackupRestoreScreen();
      case '/settings/how-it-works':
        return const HowItWorksScreen();
      case '/settings/truncate':
        return const TruncateSystemScreen();
      case '/settings/admin-area':
        return const AdminAreaScreen();

      default:
        return const DashboardContent();
    }
  }

  @override
  Widget build(BuildContext context) {
    final navProvider = Provider.of<NavigationProvider>(context);
    final loadingProvider = Provider.of<LoadingProvider>(context);
    final isMobile = ResponsiveBreakpoints.of(context).isMobile;
    final isTablet = ResponsiveBreakpoints.of(context).isTablet;

    // Build content widget
    final content = LoadingOverlay(
      isLoading: loadingProvider.isLoading,
      message: loadingProvider.loadingMessage,
      child: isMobile
          ? Scaffold(
              body: _buildMobileBody(context, navProvider),
              drawer: Drawer(
                width: 280,
                backgroundColor: Theme.of(context).cardColor,
                child: const AppSidebar(isCollapsed: false),
              ),
            )
          : Scaffold(
              body: _buildDesktopLayout(context, navProvider, isTablet),
            ),
    );

    if (kIsWeb) {
      return content;
    } else {
      return KeyboardListener(
        focusNode: _keyboardFocusNode,
        onKeyEvent: _handleKeyEvent,
        child: content,
      );
    }
  }

  Widget _buildMobileBody(
    BuildContext context,
    NavigationProvider navProvider,
  ) {
    return Column(
      children: [
        AppNavbar(
          onMenuTap: () {
            // Show drawer for mobile (ChatGPT-style slide-in)
            Scaffold.of(context).openDrawer();
          },
        ),
        Expanded(
            child: _getBodyContent(context, navProvider.currentRoute,
                navProvider.permissionsCounter)),
      ],
    );
  }

  Widget _buildDesktopLayout(
    BuildContext context,
    NavigationProvider navProvider,
    bool isTablet,
  ) {
    final isCollapsed = !navProvider.isSidebarExpanded;

    return Column(
      children: [
        // Navbar at top
        AppNavbar(
          onMenuTap: () {
            navProvider.toggleSidebar();
          },
        ),
        // Sidebar and Content Row below navbar
        Expanded(
          child: Row(
            children: [
              // Sidebar
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeInOut,
                child: AppSidebar(isCollapsed: isCollapsed),
              ),
              // Main Content with ACE breadcrumbs
              Expanded(
                child: Column(
                  children: [
                    AceBreadcrumbs(route: navProvider.currentRoute),
                    Expanded(
                      child: _getBodyContent(context, navProvider.currentRoute,
                          navProvider.permissionsCounter),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
