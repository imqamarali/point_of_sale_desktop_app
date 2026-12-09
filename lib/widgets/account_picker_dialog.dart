import 'package:flutter/material.dart';
import '../models/account.dart';
import '../services/account_management_service.dart';

class AccountPickerDialog {
  static Future<Account?> show(
    BuildContext context, {
    required String title,
    String? subtitle,
  }) async {
    await AccountManagementService.initialize();
    final all = AccountManagementService.getAccounts();

    return showDialog<Account>(
      context: context,
      builder: (context) => _AccountPickerDialog(
        title: title,
        subtitle: subtitle,
        accounts: all,
      ),
    );
  }
}

class _AccountPickerDialog extends StatefulWidget {
  final String title;
  final String? subtitle;
  final List<Account> accounts;

  const _AccountPickerDialog({
    required this.title,
    required this.accounts,
    this.subtitle,
  });

  @override
  State<_AccountPickerDialog> createState() => _AccountPickerDialogState();
}

class _AccountPickerDialogState extends State<_AccountPickerDialog> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Account> get _filtered {
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return widget.accounts;
    return widget.accounts.where((a) {
      return a.name.toLowerCase().contains(q) ||
          a.accountNumber.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.subtitle != null) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  widget.subtitle!,
                  style: TextStyle(
                    fontSize: 12,
                    color: theme.textTheme.bodyMedium?.color
                        ?.withValues(alpha: 0.75),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _search,
              decoration: InputDecoration(
                hintText: 'Search account name or number…',
                prefixIcon: const Icon(Icons.search, size: 18),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(2),
                ),
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: _filtered.isEmpty
                  ? const Center(child: Text('No accounts found'))
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: _filtered.length,
                      separatorBuilder: (_, __) =>
                          Divider(height: 1, color: theme.dividerColor),
                      itemBuilder: (context, idx) {
                        final a = _filtered[idx];
                        return ListTile(
                          dense: true,
                          title: Text(
                            a.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            'Code: ${a.accountNumber}',
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.textTheme.bodyMedium?.color
                                  ?.withValues(alpha: 0.75),
                            ),
                          ),
                          onTap: () => Navigator.of(context).pop(a),
                        );
                      },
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
      ],
    );
  }
}
