import 'package:flutter/material.dart';

class PdfLoadingDialog {
  /// Shows a blocking loading dialog and returns a callback that closes it.
  /// Call the returned function exactly once (safe to call multiple times).
  static VoidCallback show(
    BuildContext context, {
    String message = 'Preparing PDF…',
  }) {
    BuildContext? dialogContext;
    bool closed = false;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (ctx) {
        dialogContext = ctx;
        final theme = Theme.of(ctx);
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: Row(
                children: [
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.6,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(theme.primaryColor),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      message,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: theme.textTheme.bodyMedium?.color,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    return () {
      if (closed) return;
      closed = true;
      final ctx = dialogContext;
      if (ctx == null) return;
      if (!Navigator.of(ctx).canPop()) return;
      Navigator.of(ctx).pop();
    };
  }
}
