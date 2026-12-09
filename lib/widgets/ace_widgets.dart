import 'package:flutter/material.dart';

import '../theme/ace.dart';

/// ACE `.widget-box`: bordered panel with a gradient header bar.
class AceWidgetBox extends StatelessWidget {
  final String title;
  final IconData? icon;
  final Widget child;
  final List<Widget> actions;
  final EdgeInsetsGeometry padding;

  /// When true the body expands to fill the box (use inside fixed heights).
  final bool expand;

  const AceWidgetBox({
    super.key,
    required this.title,
    required this.child,
    this.icon,
    this.actions = const [],
    this.padding = const EdgeInsets.all(10),
    this.expand = false,
  });

  @override
  Widget build(BuildContext context) {
    final body = Padding(padding: padding, child: child);
    return Container(
      decoration: BoxDecoration(
        color: Ace.panelBg(context),
        border: Border.all(color: Ace.border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: [
          Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              gradient: Ace.headerGradient(context),
              border:
                  Border(bottom: BorderSide(color: Ace.lightBorder(context))),
            ),
            child: Row(children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: Ace.widgetTitle),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        color: Ace.dark(context)
                            ? const Color(0xFF8FB8D8)
                            : Ace.widgetTitle)),
              ),
              ...actions,
            ]),
          ),
          if (expand) Expanded(child: body) else body,
        ],
      ),
    );
  }
}

/// ACE info box / KPI card with a coloured left edge.
class AceInfoBox extends StatelessWidget {
  final String title;
  final String value;
  final String? subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const AceInfoBox({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Ace.panelBg(context),
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
              border: Border.all(color: Ace.lightBorder(context))),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 3, color: color),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(children: [
                        Expanded(
                          child: Text(title.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 11.5,
                                  letterSpacing: 0.3,
                                  fontWeight: FontWeight.w600,
                                  color: Ace.muted(context))),
                        ),
                        Icon(icon, size: 15, color: color),
                      ]),
                      const SizedBox(height: 3),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(value,
                            style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w500,
                                color: Ace.text(context))),
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty)
                        Text(subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 11.5, color: Ace.muted(context))),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
