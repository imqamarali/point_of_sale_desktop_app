import 'package:flutter/material.dart';
import 'package:point_of_sale/theme/ace.dart';

class SettingsContent extends StatelessWidget {
  const SettingsContent({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      color: theme.scaffoldBackgroundColor,
      padding: const EdgeInsets.all(12),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Settings',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w400,
              color: Ace.title,
            ),
          ),
          SizedBox(height: 12),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  _SettingsSection(
                    title: 'General',
                    items: [
                      _SettingsItem(
                        icon: Icons.store,
                        title: 'Store Information',
                        subtitle: 'Manage store details',
                      ),
                      _SettingsItem(
                        icon: Icons.receipt_long,
                        title: 'Receipt Settings',
                        subtitle: 'Configure receipt format',
                      ),
                      _SettingsItem(
                        icon: Icons.currency_exchange,
                        title: 'Currency',
                        subtitle: 'Set default currency',
                      ),
                    ],
                  ),
                  SizedBox(height: 12),
                  _SettingsSection(
                    title: 'Preferences',
                    items: [
                      _SettingsItem(
                        icon: Icons.notifications,
                        title: 'Notifications',
                        subtitle: 'Manage notification settings',
                      ),
                      _SettingsItem(
                        icon: Icons.palette,
                        title: 'Theme',
                        subtitle: 'Customize appearance',
                      ),
                      _SettingsItem(
                        icon: Icons.language,
                        title: 'Language',
                        subtitle: 'Change language',
                      ),
                    ],
                  ),
                  SizedBox(height: 12),
                  _SettingsSection(
                    title: 'System',
                    items: [
                      _SettingsItem(
                        icon: Icons.backup,
                        title: 'Backup & Restore',
                        subtitle: 'Manage data backups',
                      ),
                      _SettingsItem(
                        icon: Icons.security,
                        title: 'Security',
                        subtitle: 'Security settings',
                      ),
                      _SettingsItem(
                        icon: Icons.info,
                        title: 'About',
                        subtitle: 'App version and info',
                      ),
                    ],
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

class _SettingsSection extends StatelessWidget {
  final String title;
  final List<Widget> items;

  const _SettingsSection({required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Color(0xFF202123),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            border: Border.all(color: Theme.of(context).dividerColor),
            borderRadius: BorderRadius.circular(2),
          ),
          child: Column(children: items),
        ),
      ],
    );
  }
}

class _SettingsItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _SettingsItem({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xFF10A37F).withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(2),
        ),
        child: Icon(icon, color: const Color(0xFF10A37F)),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          color: Color(0xFF202123),
        ),
      ),
      subtitle: Text(subtitle, style: TextStyle(color: Colors.grey.shade600)),
      trailing: Icon(Icons.chevron_right, color: Colors.grey.shade400),
      onTap: () {},
    );
  }
}
