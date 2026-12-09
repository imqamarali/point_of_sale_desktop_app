import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../providers/auth_provider.dart';
import '../providers/session_provider.dart';
import '../providers/navigation_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/settings_provider.dart';
import 'custom_dialog.dart';
import '../utils/app_restarter.dart';
import '../theme/ace.dart';

class AppNavbar extends StatefulWidget {
  final VoidCallback? onMenuTap;

  const AppNavbar({super.key, this.onMenuTap});

  @override
  State<AppNavbar> createState() => _AppNavbarState();
}

class _AppNavbarState extends State<AppNavbar> {
  @override
  void initState() {
    super.initState();
    // Initial load will be done by NotificationProvider in main.dart
    // But refresh it to ensure we have the latest count
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final notificationProvider =
          Provider.of<NotificationProvider>(context, listen: false);
      notificationProvider.refreshCount();
    });
  }

  Future<void> _handleRefresh(BuildContext context) async {
    final confirm = await ConfirmationDialog.show(
      context: context,
      title: 'Restart application',
      message:
          'The app will close and start again, reloading all data. Unsaved changes will be lost.',
      confirmText: 'Restart',
      cancelText: 'Cancel',
    );
    if (confirm == true && context.mounted) {
      await AppRestarter.restart(context);
    }
  }

  Future<void> _handleLogout(BuildContext context) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    // Show confirmation dialog using custom dialog
    final confirm = await ConfirmationDialog.show(
      context: context,
      title: 'Logout',
      message: 'Are you sure you want to logout?',
      confirmText: 'Logout',
      cancelText: 'Cancel',
      icon: Icons.logout,
    );

    if (confirm == true && context.mounted) {
      await authProvider.logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final sessionProvider = Provider.of<SessionProvider>(context);
    final notificationProvider = Provider.of<NotificationProvider>(context);
    final unapprovedCount = notificationProvider.unapprovedCount;

    final theme = Theme.of(context);
    const navFg = Colors.white;
    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: Ace.dark(context) ? const Color(0xFF1E3A4F) : Ace.blue,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          // Title with Dropdown (like ChatGPT)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              InkWell(
                onTap: widget.onMenuTap ?? () {},
                child: _buildPOSIcon(
                  size: 36,
                  theme: theme,
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'POS System',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w400,
                  color: navFg,
                ),
              ),
            ],
          ),

          const Spacer(),

          // Live Mode Tag (when API endpoint is active)
          Consumer<SettingsProvider>(
            builder: (context, settingsProvider, _) {
              final isApiMode =
                  settingsProvider.settings.databaseSourceType == 'api';

              return Container(
                margin: const EdgeInsets.only(right: 10),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                color: isApiMode ? Ace.green : Ace.red,
                child: Text(
                  isApiMode ? 'Live Mode' : 'Offline Mode',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              );
            },
          ),

          // Right Side Actions
          Row(
            children: [
              // Approval Notifications Button

              if (unapprovedCount > 0)
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.notifications_outlined,
                        color: navFg,
                        size: 20,
                      ),
                      onPressed: unapprovedCount > 0
                          ? () {
                              final navProvider =
                                  Provider.of<NavigationProvider>(context,
                                      listen: false);
                              navProvider.setCurrentRoute(
                                  '/accounts/pending-approvals');
                            }
                          : null,
                      tooltip: unapprovedCount > 0
                          ? '$unapprovedCount pending approval(s)'
                          : 'No pending approvals',
                    ),
                    if (unapprovedCount > 0)
                      Positioned(
                        right: 4,
                        top: 4,
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: unapprovedCount > 9 ? 4 : 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: theme.cardColor,
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.2),
                                blurRadius: 2,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 18,
                            minHeight: 18,
                          ),
                          child: Text(
                            unapprovedCount > 99 ? '99+' : '$unapprovedCount',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              height: 1.0,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                ),
              if (unapprovedCount > 0) const SizedBox(width: 8),

              // Refresh Button
              IconButton(
                icon: const Icon(
                  Icons.refresh,
                  color: navFg,
                  size: 20,
                ),
                onPressed: () => _handleRefresh(context),
                tooltip: 'Restart app',
              ),

              // Logout Button (only show if authenticated)
              if (sessionProvider.hasSession)
                IconButton(
                  icon: const Icon(
                    Icons.logout,
                    color: navFg,
                    size: 20,
                  ),
                  onPressed: () => _handleLogout(context),
                  tooltip: 'Logout',
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPOSIcon({
    required double size,
    required ThemeData theme,
  }) {
    return SizedBox(
      width: size,
      height: size,
      child: SvgPicture.asset(
        'assets/images/logo_simple.svg',
        fit: BoxFit.contain,
        // Always white on the blue ACE navbar.
        colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
      ),
    );
  }
}
