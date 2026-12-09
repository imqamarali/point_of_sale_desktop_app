import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/sidebar_menu_item.dart';
import '../providers/navigation_provider.dart';
import '../theme/ace.dart';

/// ACE-style breadcrumb bar ("Home / Section / Page") shown above every page.
class AceBreadcrumbs extends StatefulWidget {
  final String route;
  const AceBreadcrumbs({super.key, required this.route});

  @override
  State<AceBreadcrumbs> createState() => _AceBreadcrumbsState();
}

class _AceBreadcrumbsState extends State<AceBreadcrumbs> {
  static List<SidebarMenuItem>? _menu;

  @override
  void initState() {
    super.initState();
    if (_menu == null) {
      SidebarMenuData.loadFromAsset('lib/data/sider_meni.json').then((d) {
        _menu = d.sidebarMenu;
        if (mounted) setState(() {});
      }).catchError((_) {});
    }
  }

  /// Returns the chain of menu items leading to [route].
  static List<SidebarMenuItem> _trail(
      List<SidebarMenuItem> items, String route) {
    for (final item in items) {
      if (item.route == route) return [item];
      final sub = _trail(item.children, route);
      if (sub.isNotEmpty) return [item, ...sub];
    }
    return const [];
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.route.split('?').first;
    final trail = (base == '/dashboard' || _menu == null)
        ? const <SidebarMenuItem>[]
        : _trail(_menu!, base);
    final crumbs = <(String, String?)>[
      for (final t in trail) (t.title, t.route.isEmpty ? null : t.route),
    ];
    if (crumbs.isEmpty && base != '/dashboard') {
      crumbs.add((base.split('/').last.replaceAll('-', ' '), null));
    }

    final link = TextStyle(
        fontSize: 13,
        color: Ace.dark(context) ? const Color(0xFF6FB3E0) : Ace.link);
    final active = TextStyle(fontSize: 13, color: Ace.muted(context));
    const sep = Padding(
      padding: EdgeInsets.symmetric(horizontal: 6),
      child: Icon(Icons.chevron_right, size: 14, color: Ace.grey),
    );
    void go(String r) => Provider.of<NavigationProvider>(context, listen: false)
        .setCurrentRoute(r);

    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Ace.breadcrumbBg(context),
        border: Border(bottom: BorderSide(color: Ace.lightBorder(context))),
      ),
      child: Row(children: [
        Icon(Icons.home, size: 16, color: Ace.muted(context)),
        const SizedBox(width: 6),
        InkWell(
          onTap: () => go('/dashboard'),
          child: Text('Home', style: crumbs.isEmpty ? active : link),
        ),
        for (var i = 0; i < crumbs.length; i++) ...[
          sep,
          i == crumbs.length - 1 || crumbs[i].$2 == null
              ? Text(crumbs[i].$1, style: active)
              : InkWell(
                  onTap: () => go(crumbs[i].$2!),
                  child: Text(crumbs[i].$1, style: link)),
        ],
      ]),
    );
  }
}
