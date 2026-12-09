import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/connectivity_provider.dart';
import 'loading_overlay.dart';

class ScreenWrapper extends StatefulWidget {
  final Widget child;
  final Future<void> Function()? onLoad;

  const ScreenWrapper({
    super.key,
    required this.child,
    this.onLoad,
  });

  @override
  State<ScreenWrapper> createState() => _ScreenWrapperState();
}

class _ScreenWrapperState extends State<ScreenWrapper> {
  bool _isLoading = true;
  String? _loadingMessage;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    if (widget.onLoad != null) {
      setState(() {
        _isLoading = true;
        _loadingMessage = 'Loading...';
      });

      try {
        // Check connectivity before loading
        final connectivity =
            Provider.of<ConnectivityProvider>(context, listen: false);
        if (!connectivity.isConnected) {
          setState(() {
            _loadingMessage = 'No internet connection';
          });
          await Future.delayed(const Duration(seconds: 1));
        }

        // Execute the load function
        await widget.onLoad!();
      } catch (e) {
        debugPrint('Error loading data: $e');
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    } else {
      // If no load function, just show brief loading
      await Future.delayed(const Duration(milliseconds: 300));
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return LoadingOverlay(
      isLoading: _isLoading,
      message: _loadingMessage,
      child: widget.child,
    );
  }
}
