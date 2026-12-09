import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/account_management_service.dart';
import '../../services/settings_service.dart';
import '../../services/user_management_service.dart';
import '../../models/account.dart';
import '../../models/account_group.dart';
import '../../models/account_category.dart';
import '../../widgets/custom_dialog.dart';
import '../../providers/session_provider.dart';
import 'package:point_of_sale/theme/ace.dart';

class AccountsListScreen extends StatefulWidget {
  final String? filterGroupId;
  final String? filterCategoryId;

  const AccountsListScreen({
    super.key,
    this.filterGroupId,
    this.filterCategoryId,
  });

  @override
  State<AccountsListScreen> createState() => _AccountsListScreenState();
}

class _AccountsListScreenState extends State<AccountsListScreen> {
  List<Account> _accounts = [];
  List<AccountGroup> _groups = [];
  List<AccountCategory> _categories = [];
  String _searchQuery = '';
  String? _selectedGroupId;
  String? _selectedCategoryId;
  bool _isLoading = true;
  String _currencyCode = 'USD';

  @override
  void initState() {
    super.initState();
    _selectedGroupId = widget.filterGroupId;
    _selectedCategoryId = widget.filterCategoryId;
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

  @override
  void didUpdateWidget(AccountsListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.filterGroupId != oldWidget.filterGroupId) {
      _selectedGroupId = widget.filterGroupId;
    }
    if (widget.filterCategoryId != oldWidget.filterCategoryId) {
      _selectedCategoryId = widget.filterCategoryId;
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
          // Validate selectedGroupId exists in groups after loading
          if (_selectedGroupId != null &&
              !_groups.any((g) => g.id == _selectedGroupId)) {
            _selectedGroupId = null;
          }
          // Validate selectedCategoryId exists in categories after loading
          if (_selectedCategoryId != null &&
              !_categories.any((c) => c.id == _selectedCategoryId)) {
            _selectedCategoryId = null;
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
    var filtered = _accounts;

    // Filter by group
    if (_selectedGroupId != null && _selectedGroupId!.isNotEmpty) {
      filtered = filtered
          .where((account) => account.groupId == _selectedGroupId)
          .toList();
    }

    // Filter by category
    if (_selectedCategoryId != null && _selectedCategoryId!.isNotEmpty) {
      filtered = filtered
          .where((account) => account.categoryId == _selectedCategoryId)
          .toList();
    }

    // Filter by search query
    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      filtered = filtered.where((account) {
        return account.name.toLowerCase().contains(query) ||
            account.accountNumber.toLowerCase().contains(query) ||
            (account.description?.toLowerCase().contains(query) ?? false);
      }).toList();
    }

    return filtered;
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

  Future<void> _showAccountForm({Account? account}) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => _AccountFormDialog(
        account: account,
        groups: _groups,
        categories: _categories,
        accounts: _accounts,
        onSaved: () {
          Navigator.of(context).pop();
          _loadData();
        },
      ),
    );
  }

  Future<void> _deleteAccount(Account account) async {
    if (account.isSystemAccount) {
      if (mounted) {
        ErrorDialog.show(
          context: context,
          title: 'Cannot Delete',
          message: 'System accounts cannot be deleted.',
        );
      }
      return;
    }

    final confirm = await ConfirmationDialog.show(
      context: context,
      title: 'Delete Account',
      message: 'Are you sure you want to delete account "${account.name}"?',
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
        await AccountManagementService.deleteAccount(account.id,
            userId: currentUser?.id);
        _loadData();
        if (mounted) {
          SuccessDialog.show(
            context: context,
            title: 'Success',
            message: 'Account deleted successfully.',
          );
        }
      } catch (e) {
        if (mounted) {
          ErrorDialog.show(
            context: context,
            title: 'Error',
            message: e.toString(),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentUser = Provider.of<SessionProvider>(context).currentUser;
    const route = '/accounts/list';
    final canAdd =
        UserManagementService.hasRoutePermissionType(currentUser, route, 'add');
    final canEdit = UserManagementService.hasRoutePermissionType(
        currentUser, route, 'edit');
    final canDelete = UserManagementService.hasRoutePermissionType(
        currentUser, route, 'delete');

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
                  'Accounts',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w400,
                    color: Ace.title,
                  ),
                ),
                const Spacer(),
                if (canAdd)
                  ElevatedButton.icon(
                    onPressed: () => _showAccountForm(),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add Account'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.primaryColor,
                      foregroundColor: Colors.white,
                    ),
                  ),
              ],
            ),
          ),

          // Filters and Search Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: theme.cardColor,
              border: Border(
                bottom: BorderSide(color: theme.dividerColor, width: 1),
              ),
            ),
            child: Row(
              children: [
                // Group Filter
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedGroupId != null &&
                            _groups.any((g) => g.id == _selectedGroupId)
                        ? _selectedGroupId
                        : null,
                    decoration: InputDecoration(
                      labelText: 'Group',
                      labelStyle: TextStyle(
                        fontSize: 12,
                        color: theme.textTheme.bodyMedium?.color
                            ?.withValues(alpha: 0.7),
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
                        borderSide:
                            BorderSide(color: theme.primaryColor, width: 1.5),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      isDense: true,
                    ),
                    style: TextStyle(
                      fontSize: 13,
                      color: theme.textTheme.bodyMedium?.color,
                    ),
                    dropdownColor: theme.cardColor,
                    items: [
                      DropdownMenuItem<String>(
                        value: null,
                        child: Text(
                          'All Groups',
                          style: TextStyle(
                            fontSize: 13,
                            color: theme.textTheme.bodyMedium?.color,
                          ),
                        ),
                      ),
                      ..._groups.map((group) {
                        return DropdownMenuItem<String>(
                          value: group.id,
                          child: Text(
                            group.name,
                            style: TextStyle(
                              fontSize: 13,
                              color: theme.textTheme.bodyMedium?.color,
                            ),
                          ),
                        );
                      }),
                    ],
                    onChanged: (value) {
                      setState(() {
                        _selectedGroupId = value;
                        _selectedCategoryId =
                            null; // Reset category when group changes
                      });
                    },
                  ),
                ),
                const SizedBox(width: 12),
                // Category Filter
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedCategoryId != null &&
                            _categories.any((c) => c.id == _selectedCategoryId)
                        ? _selectedCategoryId
                        : null,
                    decoration: InputDecoration(
                      labelText: 'Category',
                      labelStyle: TextStyle(
                        fontSize: 12,
                        color: theme.textTheme.bodyMedium?.color
                            ?.withValues(alpha: 0.7),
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
                        borderSide:
                            BorderSide(color: theme.primaryColor, width: 1.5),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      isDense: true,
                    ),
                    style: TextStyle(
                      fontSize: 13,
                      color: theme.textTheme.bodyMedium?.color,
                    ),
                    dropdownColor: theme.cardColor,
                    items: [
                      DropdownMenuItem<String>(
                        value: null,
                        child: Text(
                          'All Categories',
                          style: TextStyle(
                            fontSize: 13,
                            color: theme.textTheme.bodyMedium?.color,
                          ),
                        ),
                      ),
                      ..._categories
                          .where((c) =>
                              _selectedGroupId == null ||
                              c.groupId == _selectedGroupId)
                          .map((category) {
                        return DropdownMenuItem<String>(
                          value: category.id,
                          child: Text(
                            category.name,
                            style: TextStyle(
                              fontSize: 13,
                              color: theme.textTheme.bodyMedium?.color,
                            ),
                          ),
                        );
                      }),
                    ],
                    onChanged:
                        _selectedGroupId == null && widget.filterGroupId == null
                            ? null
                            : (value) {
                                setState(() {
                                  _selectedCategoryId = value;
                                });
                              },
                  ),
                ),
                const SizedBox(width: 12),
                // Search Bar
                Expanded(
                  flex: 3,
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: 'Search accounts...',
                      hintStyle: TextStyle(
                        fontSize: 12,
                        color: theme.textTheme.bodyMedium?.color
                            ?.withValues(alpha: 0.6),
                      ),
                      prefixIcon: const Icon(Icons.search, size: 18),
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
                            BorderSide(color: theme.primaryColor, width: 1.5),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      isDense: true,
                    ),
                    style: TextStyle(
                      fontSize: 13,
                      color: theme.textTheme.bodyMedium?.color,
                    ),
                    onChanged: (value) {
                      setState(() {
                        _searchQuery = value;
                      });
                    },
                  ),
                ),
                const SizedBox(width: 8),
                // Clear Filters Button
                if (_selectedGroupId != null || _selectedCategoryId != null)
                  IconButton(
                    icon: const Icon(Icons.clear, size: 18),
                    onPressed: () {
                      setState(() {
                        _selectedGroupId = null;
                        _selectedCategoryId = null;
                      });
                    },
                    tooltip: 'Clear Filters',
                    color: theme.primaryColor,
                    padding: const EdgeInsets.all(8),
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                  ),
              ],
            ),
          ),

          // Data Table
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(),
                  )
                : _filteredAccounts.isEmpty
                    ? Center(
                        child: Text(
                          'No accounts found',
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
                            child: SingleChildScrollView(
                              scrollDirection: Axis.vertical,
                              child: SizedBox(
                                width: constraints.maxWidth,
                                child: DataTable(
                                  border: Ace.tableBorder(context),
                                  columnSpacing: 12,
                                  horizontalMargin: 16,
                                  columns: const [
                                    DataColumn(
                                        label: Text('Account #',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Name',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Type',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Group',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Category',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Balance',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Approved Payments',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Status',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                    DataColumn(
                                        label: Text('Actions',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13))),
                                  ],
                                  rows: _filteredAccounts.map((account) {
                                    return DataRow(
                                      cells: [
                                        DataCell(ConstrainedBox(
                                          constraints: const BoxConstraints(
                                              maxWidth: 100),
                                          child: Text(account.accountNumber,
                                              style:
                                                  const TextStyle(fontSize: 12),
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 1),
                                        )),
                                        DataCell(ConstrainedBox(
                                          constraints: const BoxConstraints(
                                              maxWidth: 150),
                                          child: Text(account.name,
                                              style:
                                                  const TextStyle(fontSize: 12),
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 1),
                                        )),
                                        DataCell(ConstrainedBox(
                                          constraints: const BoxConstraints(
                                              maxWidth: 100),
                                          child: Text(
                                              account.type
                                                  .toString()
                                                  .split('.')
                                                  .last
                                                  .toUpperCase(),
                                              style:
                                                  const TextStyle(fontSize: 12),
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 1),
                                        )),
                                        DataCell(ConstrainedBox(
                                          constraints: const BoxConstraints(
                                              maxWidth: 120),
                                          child: Text(
                                              _getGroupName(account.groupId),
                                              style:
                                                  const TextStyle(fontSize: 12),
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 1),
                                        )),
                                        DataCell(ConstrainedBox(
                                          constraints: const BoxConstraints(
                                              maxWidth: 120),
                                          child: Text(
                                              _getCategoryName(
                                                  account.categoryId),
                                              style:
                                                  const TextStyle(fontSize: 12),
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 1),
                                        )),
                                        DataCell(ConstrainedBox(
                                          constraints: const BoxConstraints(
                                              maxWidth: 120),
                                          child: Text(
                                              '$_currencyCode ${AccountManagementService.calculateAccountBalance(account.id).toStringAsFixed(2)}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: AccountManagementService
                                                            .calculateAccountBalance(
                                                                account.id) >=
                                                        0
                                                    ? Colors.green.shade700
                                                    : Colors.red.shade700,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 1),
                                        )),
                                        DataCell(ConstrainedBox(
                                          constraints: const BoxConstraints(
                                              maxWidth: 140),
                                          child: Text(
                                              '$_currencyCode ${AccountManagementService.calculateApprovedPaymentSum(account.id).toStringAsFixed(2)}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w500,
                                                color: AccountManagementService
                                                            .calculateApprovedPaymentSum(
                                                                account.id) >
                                                        0
                                                    ? Colors.blue.shade700
                                                    : theme.textTheme.bodyMedium
                                                        ?.color,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 1),
                                        )),
                                        DataCell(
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: account.isActive
                                                  ? Colors.green.shade50
                                                  : Colors.red.shade50,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              account.isActive
                                                  ? 'Active'
                                                  : 'Inactive',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: account.isActive
                                                    ? Colors.green.shade700
                                                    : Colors.red.shade700,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                        ),
                                        DataCell(
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (canEdit)
                                                IconButton(
                                                  icon: Icon(Icons.edit,
                                                      size: 18,
                                                      color:
                                                          theme.primaryColor),
                                                  onPressed: () =>
                                                      _showAccountForm(
                                                          account: account),
                                                  tooltip: 'Edit',
                                                ),
                                              if (canDelete)
                                                IconButton(
                                                  icon: const Icon(Icons.delete,
                                                      size: 18,
                                                      color: Colors.red),
                                                  onPressed: account
                                                          .isSystemAccount
                                                      ? null
                                                      : () => _deleteAccount(
                                                          account),
                                                  tooltip: account
                                                          .isSystemAccount
                                                      ? 'Cannot delete system account'
                                                      : 'Delete',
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

class _AccountFormDialog extends StatefulWidget {
  final Account? account;
  final List<AccountGroup> groups;
  final List<AccountCategory> categories;
  final List<Account> accounts;
  final VoidCallback onSaved;

  const _AccountFormDialog({
    this.account,
    required this.groups,
    required this.categories,
    required this.accounts,
    required this.onSaved,
  });

  @override
  State<_AccountFormDialog> createState() => _AccountFormDialogState();
}

class _AccountFormDialogState extends State<_AccountFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _accountNumberController;
  late TextEditingController _nameController;
  late TextEditingController _descriptionController;
  late TextEditingController _openingBalanceController;
  late TextEditingController _bankAccountNumberController;
  late TextEditingController _bankNameController;
  AccountType _selectedType = AccountType.asset;
  String? _selectedGroupId;
  String? _selectedCategoryId;
  String? _selectedParentId;
  bool _isActive = true;
  bool _isSystemAccount = false;

  @override
  void initState() {
    super.initState();
    _accountNumberController =
        TextEditingController(text: widget.account?.accountNumber ?? '');
    _nameController = TextEditingController(text: widget.account?.name ?? '');
    _descriptionController =
        TextEditingController(text: widget.account?.description ?? '');
    _openingBalanceController = TextEditingController(
        text: widget.account?.openingBalance.toString() ?? '0.0');
    _bankAccountNumberController =
        TextEditingController(text: widget.account?.bankAccountNumber ?? '');
    _bankNameController =
        TextEditingController(text: widget.account?.bankName ?? '');
    _selectedType = widget.account?.type ?? AccountType.asset;
    _selectedGroupId = widget.account?.groupId;
    _selectedCategoryId = widget.account?.categoryId;
    _selectedParentId = widget.account?.parentId;
    _isActive = widget.account?.isActive ?? true;
    _isSystemAccount = widget.account?.isSystemAccount ?? false;

    // For new account or when editing, keep preview in sync
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _refreshAccountNumberPreview();
    });
  }

  @override
  void dispose() {
    _accountNumberController.dispose();
    _nameController.dispose();
    _descriptionController.dispose();
    _openingBalanceController.dispose();
    _bankAccountNumberController.dispose();
    _bankNameController.dispose();
    super.dispose();
  }

  List<AccountCategory> get _filteredCategories {
    if (_selectedGroupId == null) return widget.categories;
    return widget.categories
        .where((c) => c.groupId == _selectedGroupId)
        .toList();
  }

  List<Account> get _filteredParentAccounts {
    // Parent must be in the same category for hierarchical code generation
    if (_selectedCategoryId == null) return const [];
    return widget.accounts
        .where((a) =>
            a.id != widget.account?.id && a.categoryId == _selectedCategoryId)
        .toList();
  }

  void _refreshAccountNumberPreview() {
    if (_selectedCategoryId == null) {
      _accountNumberController.text =
          widget.account?.accountNumber ?? 'Auto-generated';
      return;
    }

    try {
      // When editing: show existing number unless parent/category changed,
      // then show the next generated one.
      final isEditing = widget.account != null;
      final parentChanged =
          isEditing && widget.account!.parentId != _selectedParentId;
      final categoryChanged =
          isEditing && widget.account!.categoryId != _selectedCategoryId;

      if (isEditing && !parentChanged && !categoryChanged) {
        _accountNumberController.text = widget.account!.accountNumber;
        return;
      }

      final next = AccountManagementService.generateNextAccountNumber(
        categoryId: _selectedCategoryId!,
        parentId: _selectedParentId,
        excludeAccountId: widget.account?.id,
      );
      _accountNumberController.text = next;
    } catch (_) {
      // If parent/category mismatch etc.
      _accountNumberController.text =
          widget.account?.accountNumber ?? 'Auto-generated';
    }
  }

  Future<void> _save() async {
    if (_formKey.currentState!.validate()) {
      if (_selectedGroupId == null || _selectedCategoryId == null) {
        if (mounted) {
          ErrorDialog.show(
            context: context,
            title: 'Error',
            message: 'Please select both account group and category.',
          );
        }
        return;
      }

      try {
        final sessionProvider =
            Provider.of<SessionProvider>(context, listen: false);
        final currentUser = sessionProvider.currentUser;
        final now = DateTime.now();

        if (widget.account == null) {
          // Create new account (account number will be auto-generated)
          final newAccount = Account(
            id: 'acc_${DateTime.now().millisecondsSinceEpoch}',
            accountNumber: '', // Will be auto-generated
            name: _nameController.text.trim(),
            type: _selectedType,
            groupId: _selectedGroupId!,
            categoryId: _selectedCategoryId!,
            parentId: _selectedParentId,
            description: _descriptionController.text.trim().isEmpty
                ? null
                : _descriptionController.text.trim(),
            openingBalance:
                double.tryParse(_openingBalanceController.text) ?? 0.0,
            currentBalance:
                double.tryParse(_openingBalanceController.text) ?? 0.0,
            bankAccountNumber: _bankAccountNumberController.text.trim().isEmpty
                ? null
                : _bankAccountNumberController.text.trim(),
            bankName: _bankNameController.text.trim().isEmpty
                ? null
                : _bankNameController.text.trim(),
            isSystemAccount: _isSystemAccount,
            isActive: _isActive,
            createdAt: now,
          );
          final createdAccount = await AccountManagementService.createAccount(
              newAccount,
              userId: currentUser?.id);
          _accountNumberController.text = createdAccount.accountNumber;
        } else {
          // Update existing account (account number may change if parent/category changed)
          final updatedAccount = widget.account!.copyWith(
            accountNumber: widget.account!.accountNumber,
            name: _nameController.text.trim(),
            type: _selectedType,
            groupId: _selectedGroupId!,
            categoryId: _selectedCategoryId!,
            parentId: _selectedParentId,
            description: _descriptionController.text.trim().isEmpty
                ? null
                : _descriptionController.text.trim(),
            openingBalance:
                double.tryParse(_openingBalanceController.text) ?? 0.0,
            bankAccountNumber: _bankAccountNumberController.text.trim().isEmpty
                ? null
                : _bankAccountNumberController.text.trim(),
            bankName: _bankNameController.text.trim().isEmpty
                ? null
                : _bankNameController.text.trim(),
            isSystemAccount: _isSystemAccount,
            isActive: _isActive,
            updatedAt: now,
          );
          final saved = await AccountManagementService.updateAccount(
            updatedAccount,
            userId: currentUser?.id,
          );
          _accountNumberController.text = saved.accountNumber;
        }
        widget.onSaved();
        if (mounted) {
          SuccessDialog.show(
            context: context,
            title: 'Success',
            message: widget.account == null
                ? 'Account created successfully.'
                : 'Account updated successfully.',
          );
        }
      } catch (e) {
        if (mounted) {
          ErrorDialog.show(
            context: context,
            title: 'Error',
            message: e.toString(),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CustomDialog(
      title: widget.account == null ? 'Add Account' : 'Edit Account',
      width: 700,
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Display auto-generated account number (read-only)
              TextFormField(
                controller: _accountNumberController,
                decoration: InputDecoration(
                  labelText: 'Account Number',
                  hintText: 'Auto-generated based on category/parent',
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
                    borderSide: BorderSide(color: theme.dividerColor),
                  ),
                  filled: true,
                  fillColor: theme.cardColor.withValues(alpha: 0.5),
                ),
                style: TextStyle(
                  fontSize: 14,
                  color:
                      theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                ),
                readOnly: true,
                enabled: false,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: 'Account Name *',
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
                  errorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(2),
                    borderSide: BorderSide(color: theme.colorScheme.error),
                  ),
                  focusedErrorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(2),
                    borderSide:
                        BorderSide(color: theme.colorScheme.error, width: 2),
                  ),
                ),
                style: const TextStyle(fontSize: 14),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Account name is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<AccountType>(
                initialValue: _selectedType,
                decoration: InputDecoration(
                  labelText: 'Account Type *',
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
                  errorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(2),
                    borderSide: BorderSide(color: theme.colorScheme.error),
                  ),
                  focusedErrorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(2),
                    borderSide:
                        BorderSide(color: theme.colorScheme.error, width: 2),
                  ),
                ),
                items: AccountType.values.map((type) {
                  return DropdownMenuItem<AccountType>(
                    value: type,
                    child: Text(type.toString().split('.').last.toUpperCase()),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedType = value!;
                    _selectedCategoryId =
                        null; // Reset category when type changes
                  });
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _selectedGroupId,
                decoration: InputDecoration(
                  labelText: 'Account Group *',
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
                  errorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(2),
                    borderSide: BorderSide(color: theme.colorScheme.error),
                  ),
                  focusedErrorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(2),
                    borderSide:
                        BorderSide(color: theme.colorScheme.error, width: 2),
                  ),
                ),
                items: widget.groups.map((group) {
                  return DropdownMenuItem<String>(
                    value: group.id,
                    child: Text(group.name),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedGroupId = value;
                    _selectedCategoryId =
                        null; // Reset category when group changes
                    _selectedParentId = null;
                    _refreshAccountNumberPreview();
                  });
                },
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please select an account group';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _selectedCategoryId,
                decoration: InputDecoration(
                  labelText: 'Account Category *',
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
                  errorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(2),
                    borderSide: BorderSide(color: theme.colorScheme.error),
                  ),
                  focusedErrorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(2),
                    borderSide:
                        BorderSide(color: theme.colorScheme.error, width: 2),
                  ),
                ),
                items: _filteredCategories.map((category) {
                  return DropdownMenuItem<String>(
                    value: category.id,
                    child: Text(category.name),
                  );
                }).toList(),
                onChanged: _selectedGroupId == null
                    ? null
                    : (value) {
                        setState(() {
                          _selectedCategoryId = value;
                          // Parent must belong to selected category
                          _selectedParentId = null;
                          _refreshAccountNumberPreview();
                        });
                      },
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please select an account category';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _selectedParentId,
                decoration: InputDecoration(
                  labelText: 'Parent Account (Optional)',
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
                  errorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(2),
                    borderSide: BorderSide(color: theme.colorScheme.error),
                  ),
                  focusedErrorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(2),
                    borderSide:
                        BorderSide(color: theme.colorScheme.error, width: 2),
                  ),
                ),
                items: [
                  const DropdownMenuItem<String>(
                    value: null,
                    child: Text('None'),
                  ),
                  ..._filteredParentAccounts.map((account) {
                    return DropdownMenuItem<String>(
                      value: account.id,
                      child: Text('${account.accountNumber} - ${account.name}'),
                    );
                  }),
                ],
                onChanged: (value) {
                  setState(() {
                    _selectedParentId = value;
                    _refreshAccountNumberPreview();
                  });
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _descriptionController,
                decoration: InputDecoration(
                  labelText: 'Description',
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
                  errorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(2),
                    borderSide: BorderSide(color: theme.colorScheme.error),
                  ),
                  focusedErrorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(2),
                    borderSide:
                        BorderSide(color: theme.colorScheme.error, width: 2),
                  ),
                ),
                style: const TextStyle(fontSize: 14),
                maxLines: 3,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _openingBalanceController,
                decoration: InputDecoration(
                  labelText: 'Opening Balance',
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
                  errorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(2),
                    borderSide: BorderSide(color: theme.colorScheme.error),
                  ),
                  focusedErrorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(2),
                    borderSide:
                        BorderSide(color: theme.colorScheme.error, width: 2),
                  ),
                ),
                style: const TextStyle(fontSize: 14),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _bankAccountNumberController,
                decoration: InputDecoration(
                  labelText: 'Bank Account Number (Optional)',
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
                  errorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(2),
                    borderSide: BorderSide(color: theme.colorScheme.error),
                  ),
                  focusedErrorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(2),
                    borderSide:
                        BorderSide(color: theme.colorScheme.error, width: 2),
                  ),
                ),
                style: const TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _bankNameController,
                decoration: InputDecoration(
                  labelText: 'Bank Name (Optional)',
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
                  errorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(2),
                    borderSide: BorderSide(color: theme.colorScheme.error),
                  ),
                  focusedErrorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(2),
                    borderSide:
                        BorderSide(color: theme.colorScheme.error, width: 2),
                  ),
                ),
                style: const TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 10),
              CheckboxListTile(
                title: const Text('Active'),
                value: _isActive,
                onChanged: (value) {
                  setState(() {
                    _isActive = value ?? true;
                  });
                },
                controlAffinity: ListTileControlAffinity.leading,
              ),
              if (widget.account == null)
                CheckboxListTile(
                  title: const Text('System Account'),
                  subtitle: const Text('System accounts cannot be deleted'),
                  value: _isSystemAccount,
                  onChanged: (value) {
                    setState(() {
                      _isSystemAccount = value ?? false;
                    });
                  },
                  controlAffinity: ListTileControlAffinity.leading,
                ),
            ],
          ),
        ),
      ),
      actions: [
        const CustomDialogAction(
          label: 'Cancel',
          dismissOnPressed: true,
        ),
        CustomDialogAction(
          label: 'Save',
          isPrimary: true,
          onPressed: _save,
          dismissOnPressed: false,
        ),
      ],
      showCloseButton: true,
    );
  }
}
