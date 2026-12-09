import 'package:flutter/material.dart';
import 'package:point_of_sale/theme/ace.dart';

class SalesContent extends StatelessWidget {
  const SalesContent({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      color: theme.scaffoldBackgroundColor,
      padding: const EdgeInsets.all(12),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_shopping_cart, size: 64, color: theme.primaryColor),
            const SizedBox(height: 10),
            const Text(
              'New Sale',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w400,
                color: Ace.title,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Point of sale transaction interface will appear here',
              style: TextStyle(
                  fontSize: 16, color: theme.textTheme.bodyMedium?.color),
            ),
          ],
        ),
      ),
    );
  }
}
