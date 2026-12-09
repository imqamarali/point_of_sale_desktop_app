import 'package:flutter/material.dart';
import '../../services/account_management_service.dart';
import '../../services/settings_service.dart';
import '../../models/account.dart';
import '../../models/account_group.dart';
import '../../models/account_category.dart';
import 'package:point_of_sale/theme/ace.dart';

class ChartOfAccountsScreen extends StatefulWidget {
  const ChartOfAccountsScreen({super.key});

  @override
  State<ChartOfAccountsScreen> createState() => _ChartOfAccountsScreenState();
}

class _ChartOfAccountsScreenState extends State<ChartOfAccountsScreen> {
  List<Account> _accounts = [];
  List<AccountGroup> _groups = [];
  List<AccountCategory> _categories = [];
  String _searchQuery = '';
  bool _isLoading = true;
  String _currencyCode = 'USD';
  final Map<String, bool> _expandedItems =
      {}; // For groups, categories, and accounts

  @override
  void initState() {
    super.initState();
    _loadCurrencyCode();
    _loadData();
  }

  Future<void> _loadCurrencyCode() async {
    try {
      await SettingsService.initializeSystemConfiguration();
      if (!mounted) return;
      setState(() {
        _currencyCode =
            SettingsService.getDefaultCurrency()?.currencyCode ?? 'USD';
      });
    } catch (_) {
      _currencyCode = 'USD';
    }
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });
    try {
      await AccountManagementService.initialize();
      if (mounted) {
        setState(() {
          _accounts = AccountManagementService.getAccounts();
          _groups = AccountManagementService.getAccountGroups();
          _categories = AccountManagementService.getAccountCategories();
          // Initialize expanded state for all groups (default to collapsed)
          for (var group in _groups) {
            _expandedItems['group_${group.id}'] = false;
          }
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

  List<Account> get _filteredAccounts {
    if (_searchQuery.isEmpty) return _accounts;
    final query = _searchQuery.toLowerCase();
    return _accounts.where((account) {
      return account.name.toLowerCase().contains(query) ||
          account.accountNumber.toLowerCase().contains(query) ||
          _getCategoryName(account.categoryId).toLowerCase().contains(query) ||
          _getGroupName(account.groupId).toLowerCase().contains(query);
    }).toList();
  }

  List<AccountCategory> get _filteredCategories {
    if (_searchQuery.isEmpty) return _categories;
    final query = _searchQuery.toLowerCase();
    return _categories.where((category) {
      return category.name.toLowerCase().contains(query) ||
          category.code.toLowerCase().contains(query) ||
          _getGroupName(category.groupId).toLowerCase().contains(query);
    }).toList();
  }

  List<AccountGroup> get _filteredGroups {
    if (_searchQuery.isEmpty) return _groups;
    final query = _searchQuery.toLowerCase();
    return _groups.where((group) {
      return group.name.toLowerCase().contains(query) ||
          group.code.toLowerCase().contains(query);
    }).toList();
  }

  String _getGroupName(String groupId) {
    final group = _groups.firstWhere((g) => g.id == groupId,
        orElse: () => AccountGroup(
              id: '',
              name: 'Unknown',
              code: '',
              createdAt: DateTime.now(),
            ));
    return group.name;
  }

  String _getCategoryName(String categoryId) {
    final category = _categories.firstWhere((c) => c.id == categoryId,
        orElse: () => AccountCategory(
              id: '',
              name: 'Unknown',
              code: '',
              groupId: '',
              createdAt: DateTime.now(),
            ));
    return category.name;
  }

  List<AccountCategory> _getCategoriesByGroup(String groupId) {
    return _filteredCategories.where((c) => c.groupId == groupId).toList();
  }

  List<Account> _getAccountsByCategory(String categoryId) {
    return _filteredAccounts
        .where((a) => a.categoryId == categoryId && a.parentId == null)
        .toList();
  }

  List<Account> _getChildAccounts(String parentId) {
    return _filteredAccounts.where((a) => a.parentId == parentId).toList();
  }

  void _toggleExpanded(String key) {
    setState(() {
      _expandedItems[key] = !(_expandedItems[key] ?? false);
    });
  }

  bool _isExpanded(String key) {
    return _expandedItems[key] ?? false;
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
                  'Chart of Accounts',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w400,
                    color: Ace.title,
                  ),
                ),
              ],
            ),
          ),

          // Search Bar
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.cardColor,
              border: Border(
                bottom: BorderSide(color: theme.dividerColor, width: 1),
              ),
            ),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search accounts...',
                hintStyle: TextStyle(
                  fontSize: 12,
                  color:
                      theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.6),
                ),
                prefixIcon: Icon(
                  Icons.search,
                  size: 20,
                  color:
                      theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.6),
                ),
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
                  borderSide: BorderSide(color: theme.primaryColor, width: 2),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
              style: TextStyle(
                fontSize: 14,
                color: theme.textTheme.bodyMedium?.color,
              ),
              onChanged: (value) {
                setState(() {
                  _searchQuery = value;
                });
              },
            ),
          ),

          // Chart of Accounts Tree
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(),
                  )
                : _filteredGroups.isEmpty
                    ? Center(
                        child: Text(
                          'No accounts found',
                          style: TextStyle(
                              color: theme.textTheme.bodyMedium?.color),
                        ),
                      )
                    : Container(
                        margin: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          border: Border.all(color: theme.dividerColor),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: Column(
                          children: [
                            // Header Row
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 12),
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
                                  const SizedBox(width: 18 + 8),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      'Account #',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color:
                                            theme.textTheme.titleLarge?.color,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 4,
                                    child: Text(
                                      'Account Name',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color:
                                            theme.textTheme.titleLarge?.color,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      'Balance',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color:
                                            theme.textTheme.titleLarge?.color,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      'Approved',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color:
                                            theme.textTheme.titleLarge?.color,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      'Status',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color:
                                            theme.textTheme.titleLarge?.color,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // List View
                            Expanded(
                              child: ListView.builder(
                                itemCount: _filteredGroups.length,
                                itemBuilder: (context, groupIndex) {
                                  final group = _filteredGroups[groupIndex];
                                  final groupCategories =
                                      _getCategoriesByGroup(group.id);

                                  if (groupCategories.isEmpty &&
                                      _searchQuery.isNotEmpty) {
                                    return const SizedBox.shrink();
                                  }

                                  return _buildGroupNode(
                                      context, theme, group, groupCategories);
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

  Widget _buildGroupNode(
    BuildContext context,
    ThemeData theme,
    AccountGroup group,
    List<AccountCategory> categories,
  ) {
    final groupKey = 'group_${group.id}';
    final isExpanded = _isExpanded(groupKey);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Group Header (Level 0)
        InkWell(
          onTap: () => _toggleExpanded(groupKey),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: theme.primaryColor.withValues(alpha: 0.1),
              border: Border(
                bottom: BorderSide(color: theme.dividerColor, width: 1),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  isExpanded ? Icons.expand_more : Icons.chevron_right,
                  size: 20,
                  color: theme.primaryColor,
                ),
                const SizedBox(width: 8),
                Text(
                  '${group.code} - ${group.name}',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: theme.primaryColor,
                  ),
                ),
                const Spacer(),
                Text(
                  '${categories.length} category(ies)',
                  style: TextStyle(
                    fontSize: 12,
                    color: theme.textTheme.bodyMedium?.color,
                  ),
                ),
              ],
            ),
          ),
        ),
        // Categories (Level 1)
        if (isExpanded)
          ...categories.map((category) {
            return _buildCategoryNode(context, theme, category, 1);
          }),
      ],
    );
  }

  Widget _buildCategoryNode(
    BuildContext context,
    ThemeData theme,
    AccountCategory category,
    int indentLevel,
  ) {
    final categoryKey = 'category_${category.id}';
    final isExpanded = _isExpanded(categoryKey);
    final accounts = _getAccountsByCategory(category.id);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Category Header (Level 1)
        InkWell(
          onTap: () => _toggleExpanded(categoryKey),
          child: Container(
            padding: EdgeInsets.only(
              left: 16 + (indentLevel * 24),
              right: 16,
              top: 10,
              bottom: 10,
            ),
            decoration: BoxDecoration(
              color: theme.primaryColor.withValues(alpha: 0.05),
              border: Border(
                bottom: BorderSide(
                    color: theme.dividerColor.withValues(alpha: 0.5)),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  isExpanded ? Icons.expand_more : Icons.chevron_right,
                  size: 18,
                  color: theme.primaryColor.withValues(alpha: 0.8),
                ),
                const SizedBox(width: 8),
                Text(
                  '${category.code} - ${category.name}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: theme.primaryColor.withValues(alpha: 0.9),
                  ),
                ),
                const Spacer(),
                Text(
                  '${accounts.length} account(s)',
                  style: TextStyle(
                    fontSize: 12,
                    color: theme.textTheme.bodyMedium?.color,
                  ),
                ),
              ],
            ),
          ),
        ),
        // Accounts (Level 2+)
        if (isExpanded)
          ...accounts.map((account) {
            return _buildAccountRow(
              context,
              theme,
              account,
              _getChildAccounts(account.id),
              indentLevel + 1,
            );
          }),
      ],
    );
  }

  Widget _buildAccountRow(
    BuildContext context,
    ThemeData theme,
    Account account,
    List<Account> childAccounts,
    int indentLevel,
  ) {
    final accountKey = 'account_${account.id}';
    final isExpanded = _isExpanded(accountKey);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: EdgeInsets.only(
            left: 16 + (indentLevel * 24),
            right: 16,
            top: 8,
            bottom: 8,
          ),
          decoration: BoxDecoration(
            border: Border(
              bottom:
                  BorderSide(color: theme.dividerColor.withValues(alpha: 0.3)),
            ),
          ),
          child: Row(
            children: [
              if (childAccounts.isNotEmpty)
                InkWell(
                  onTap: () => _toggleExpanded(accountKey),
                  child: Icon(
                    isExpanded ? Icons.expand_more : Icons.chevron_right,
                    size: 18,
                    color: theme.textTheme.bodyMedium?.color,
                  ),
                )
              else
                const SizedBox(width: 18),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: Text(
                  account.accountNumber,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: theme.textTheme.bodyMedium?.color,
                  ),
                ),
              ),
              Expanded(
                flex: 4,
                child: Text(
                  account.name,
                  style: TextStyle(
                    fontSize: 12,
                    color: theme.textTheme.bodyMedium?.color,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  '$_currencyCode ${AccountManagementService.calculateAccountBalance(account.id).toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AccountManagementService.calculateAccountBalance(
                                account.id) >=
                            0
                        ? Colors.green.shade700
                        : Colors.red.shade700,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  '$_currencyCode ${AccountManagementService.calculateApprovedPaymentSum(account.id).toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AccountManagementService.calculateApprovedPaymentSum(
                                account.id) >
                            0
                        ? Colors.blue.shade700
                        : theme.textTheme.bodyMedium?.color,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: account.isActive
                        ? Colors.green.shade50
                        : Colors.red.shade50,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    account.isActive ? 'Active' : 'Inactive',
                    style: TextStyle(
                      fontSize: 11,
                      color: account.isActive
                          ? Colors.green.shade700
                          : Colors.red.shade700,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
        ),
        // Child Accounts (Level 3+)
        if (isExpanded && childAccounts.isNotEmpty)
          ...childAccounts.map((child) {
            return _buildAccountRow(
              context,
              theme,
              child,
              _getChildAccounts(child.id),
              indentLevel + 1,
            );
          }),
      ],
    );
  }
}
