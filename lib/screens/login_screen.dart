import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/navigation_provider.dart';
import '../providers/settings_provider.dart';
import '../services/settings_service.dart';
import '../server/database_file_service.dart';
import '../widgets/custom_dialog.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController(text: '');
  final _passwordController = TextEditingController(text: '');
  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _errorMessage;
  int _failedAttempts = 0;
  bool _showSwitchToLocalOption = false;

  // Keyboard shortcut tracking
  final FocusNode _keyboardFocusNode = FocusNode();
  String _typedSequence = '';
  static const String _shortcutSequence = 'opensetting';

  Future<void> _checkAndOfferLocalSwitch() async {
    try {
      final settings = await SettingsService.loadSettings();
      // Only show option if currently using API
      if (settings.databaseSourceType == 'api') {
        setState(() {
          _showSwitchToLocalOption = true;
        });
      }
    } catch (e) {
      // Ignore errors when checking settings
    }
  }

  Future<void> _switchToLocalDatabase() async {
    try {
      final settings = await SettingsService.loadSettings();
      final updatedSettings = settings.copyWith(
        databaseSourceType: 'local',
      );

      // Save settings
      await SettingsService.saveSettings(updatedSettings);

      // Clear cache to apply new settings immediately
      DatabaseFileService.clearCache();

      // Update settings provider if available
      try {
        final settingsProvider =
            Provider.of<SettingsProvider>(context, listen: false);
        await settingsProvider.updateSettings(updatedSettings);
      } catch (e) {
        // SettingsProvider might not be available on login screen
      }

      setState(() {
        _showSwitchToLocalOption = false;
        _failedAttempts = 0;
        _errorMessage =
            'Database switched to local. Please try logging in again.';
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to switch database: $e';
      });
    }
  }

  @override
  void initState() {
    super.initState();
    // Request focus for keyboard listener
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _keyboardFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _keyboardFocusNode.dispose();
    super.dispose();
  }

  void _handleKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent) {
      // Only process printable characters
      if (event.logicalKey.keyLabel.length == 1) {
        final char = event.logicalKey.keyLabel.toLowerCase();
        setState(() {
          _typedSequence += char;
          // Keep only the last N characters (where N is the length of shortcut)
          if (_typedSequence.length > _shortcutSequence.length) {
            _typedSequence = _typedSequence.substring(
              _typedSequence.length - _shortcutSequence.length,
            );
          }

          // Check if the typed sequence matches the shortcut
          if (_typedSequence == _shortcutSequence) {
            _typedSequence = ''; // Reset
            _showDatabaseConfiguration();
          }
        });
      }
    }
  }

  Future<void> _handleLogin() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });

      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final navProvider =
          Provider.of<NavigationProvider>(context, listen: false);

      final success = await authProvider.login(
        _usernameController.text.trim(),
        _passwordController.text,
      );

      setState(() {
        _isLoading = false;
      });

      if (success) {
        // Reset failed attempts counter on successful login
        setState(() {
          _failedAttempts = 0;
          _showSwitchToLocalOption = false;
        });
        // Reset navigation to dashboard
        navProvider.setCurrentRoute('/dashboard');
      } else {
        // Increment failed attempts counter
        setState(() {
          _failedAttempts++;
          _errorMessage = 'Invalid username or password';

          // After 5 failed attempts, check if using API and offer to switch to local
          if (_failedAttempts >= 5) {
            _checkAndOfferLocalSwitch();
          }
        });
      }
    }
  }

  Future<void> _showDatabaseConfiguration() async {
    try {
      final settingsProvider =
          Provider.of<SettingsProvider>(context, listen: false);
      final currentSettings = settingsProvider.settings;

      // Controllers for form fields
      final sourceTypeController = TextEditingController(
        text: currentSettings.databaseSourceType,
      );
      final apiBaseUrlController = TextEditingController(
        text: currentSettings.databaseApiBaseUrl ?? '',
      );
      final apiKeyController = TextEditingController(
        text: currentSettings.databaseApiKey ?? '',
      );
      final localPathController = TextEditingController(
        text: currentSettings.databaseLocalPath ?? '',
      );
      final appIdController = TextEditingController(
        text: currentSettings.appId,
      );

      final selectedSourceTypeNotifier =
          ValueNotifier<String>(currentSettings.databaseSourceType);

      await CustomDialog.show(
        context: context,
        title: 'Database Configuration',
        icon: Icons.settings,
        width: 600,
        barrierDismissible: false,
        actions: [
          const CustomDialogAction(
            label: 'Cancel',
            returnValue: false,
          ),
          const CustomDialogAction(
            label: 'Save',
            isPrimary: true,
            returnValue: true,
          ),
        ],
        content: StatefulBuilder(
          builder: (context, setState) {
            return ValueListenableBuilder<String>(
              valueListenable: selectedSourceTypeNotifier,
              builder: (context, currentType, _) {
                return SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // App ID (Permanent Unique ID)
                        Text(
                          'App ID',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color:
                                Theme.of(context).textTheme.titleMedium?.color,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .primaryColor
                                .withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(2),
                            border: Border.all(
                              color: Theme.of(context)
                                  .primaryColor
                                  .withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.fingerprint,
                                size: 18,
                                color: Theme.of(context).primaryColor,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextField(
                                  controller: appIdController,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontFamily: 'monospace',
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context).primaryColor,
                                  ),
                                  decoration: const InputDecoration(
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'This unique ID is used as the folder name for your project on the server.',
                          style: TextStyle(
                            fontSize: 11,
                            color: Theme.of(context).textTheme.bodySmall?.color,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Database Source Type
                        Text(
                          'Database Source Type',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color:
                                Theme.of(context).textTheme.titleMedium?.color,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(
                              value: 'local',
                              label: Text('Local Files'),
                              icon: Icon(Icons.folder, size: 16),
                            ),
                            ButtonSegment(
                              value: 'api',
                              label: Text('API Endpoint'),
                              icon: Icon(Icons.cloud, size: 16),
                            ),
                          ],
                          selected: {currentType},
                          onSelectionChanged: (Set<String> newSelection) {
                            selectedSourceTypeNotifier.value =
                                newSelection.first;
                          },
                        ),
                        const SizedBox(height: 12),

                        // Local Path (shown when source is 'local')
                        if (currentType == 'local') ...[
                          Text(
                            'Local Database Path',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.color,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: localPathController,
                            decoration: InputDecoration(
                              hintText: 'Leave empty for default: lib/database',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(2),
                              ),
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                            ),
                            style: const TextStyle(fontSize: 13),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Default: lib/database (relative to project root)',
                            style: TextStyle(
                              fontSize: 11,
                              color:
                                  Theme.of(context).textTheme.bodySmall?.color,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // API Configuration (shown when source is 'api')
                        if (currentType == 'api') ...[
                          Text(
                            'API Base URL',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.color,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: apiBaseUrlController,
                            decoration: InputDecoration(
                              hintText: 'https://api.example.com',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(2),
                              ),
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              prefixIcon: const Icon(Icons.link, size: 18),
                            ),
                            style: const TextStyle(fontSize: 13),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'API Key (Optional)',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.color,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: apiKeyController,
                            obscureText: true,
                            decoration: InputDecoration(
                              hintText: 'Enter API key for authentication',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(2),
                              ),
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              prefixIcon: const Icon(Icons.key, size: 18),
                            ),
                            style: const TextStyle(fontSize: 13),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'API endpoints will be: {baseUrl}/api/database/{filename}',
                            style: TextStyle(
                              fontSize: 11,
                              color:
                                  Theme.of(context).textTheme.bodySmall?.color,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // Info Box
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .primaryColor
                                .withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(2),
                            border: Border.all(
                              color: Theme.of(context)
                                  .primaryColor
                                  .withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.info_outline,
                                size: 20,
                                color: Theme.of(context).primaryColor,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  currentType == 'local'
                                      ? 'Changes will apply immediately. All services will use the configured local path for database files.'
                                      : 'Changes will apply immediately. All services will fetch data from the configured API endpoints. Make sure your API server is running and accessible.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.color,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ).then((result) async {
        if (result == true) {
          // Save configuration
          try {
            // Validate appId is not empty
            final newAppId = appIdController.text.trim();
            if (newAppId.isEmpty) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('App ID cannot be empty'),
                    backgroundColor: Colors.red,
                    duration: Duration(seconds: 2),
                  ),
                );
              }
              return;
            }

            final updatedSettings = currentSettings.copyWith(
              databaseSourceType: selectedSourceTypeNotifier.value,
              databaseApiBaseUrl: apiBaseUrlController.text.trim().isEmpty
                  ? null
                  : apiBaseUrlController.text.trim(),
              databaseApiKey: apiKeyController.text.trim().isEmpty
                  ? null
                  : apiKeyController.text.trim(),
              databaseLocalPath: localPathController.text.trim().isEmpty
                  ? null
                  : localPathController.text.trim(),
              appId: newAppId,
            );

            await settingsProvider.updateSettings(updatedSettings);

            // Clear cache to apply new settings immediately
            DatabaseFileService.clearCache();

            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Database configuration saved successfully!'),
                  backgroundColor: Colors.green,
                  duration: Duration(seconds: 2),
                ),
              );
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Failed to save configuration: $e'),
                  backgroundColor: Colors.red,
                  duration: const Duration(seconds: 3),
                ),
              );
            }
          }
        }

        // Dispose controllers and notifier
        sourceTypeController.dispose();
        apiBaseUrlController.dispose();
        apiKeyController.dispose();
        localPathController.dispose();
        appIdController.dispose();
        selectedSourceTypeNotifier.dispose();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error opening configuration: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return KeyboardListener(
      focusNode: _keyboardFocusNode,
      onKeyEvent: _handleKeyEvent,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Logo - Bigger size
                  Center(
                    child: SizedBox(
                      width: 150,
                      height: 150,
                      child: SvgPicture.asset(
                        'assets/images/logo.svg',
                        fit: BoxFit.contain,
                        colorFilter: theme.brightness == Brightness.dark
                            ? const ColorFilter.mode(
                                Colors.white, BlendMode.srcIn)
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Title
                  // Text(
                  //   'POS System',
                  //   textAlign: TextAlign.center,
                  //   style: TextStyle(
                  //     fontSize: 32,
                  //     fontWeight: FontWeight.w600,
                  //     color: theme.textTheme.headlineLarge?.color,
                  //   ),
                  // ),
                  // const SizedBox(height: 8),
                  Text(
                    'Sign in to your account',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      color: theme.textTheme.bodyMedium?.color,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Login Form
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(2),
                      border: Border.all(color: theme.dividerColor),
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Error Message
                          if (_errorMessage != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              margin: const EdgeInsets.only(bottom: 16),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.errorContainer,
                                borderRadius: BorderRadius.circular(2),
                                border:
                                    Border.all(color: theme.colorScheme.error),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.error_outline,
                                      color: theme.colorScheme.onErrorContainer,
                                      size: 20),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _errorMessage!,
                                      style: TextStyle(
                                        color:
                                            theme.colorScheme.onErrorContainer,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],

                          // Username Field
                          TextFormField(
                            controller: _usernameController,
                            decoration: InputDecoration(
                              labelText: 'Username',
                              hintText: 'Enter your username',
                              prefixIcon: const Icon(Icons.person_outline),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(2),
                              ),
                              filled: true,
                              fillColor: theme.inputDecorationTheme.fillColor ??
                                  theme.colorScheme.surface,
                            ),
                            style: TextStyle(
                                color: theme.textTheme.bodyLarge?.color),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter your username';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 10),

                          // Password Field
                          TextFormField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            decoration: InputDecoration(
                              labelText: 'Password',
                              hintText: 'Enter your password',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _obscurePassword = !_obscurePassword;
                                  });
                                },
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(2),
                              ),
                              filled: true,
                              fillColor: theme.inputDecorationTheme.fillColor ??
                                  theme.colorScheme.surface,
                            ),
                            style: TextStyle(
                                color: theme.textTheme.bodyLarge?.color),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter your password';
                              }
                              return null;
                            },
                            onFieldSubmitted: (_) => _handleLogin(),
                          ),
                          const SizedBox(height: 12),

                          // Login Button
                          ElevatedButton(
                            onPressed: _isLoading ? null : _handleLogin,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: theme.primaryColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            child: _isLoading
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                          Colors.white),
                                    ),
                                  )
                                : const Text(
                                    'Sign In',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                          const SizedBox(height: 10),

                          // Switch to Local Database Option (shown after 5 failed attempts)
                          if (_showSwitchToLocalOption) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.orange.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(2),
                                border: Border.all(
                                  color: Colors.orange,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.warning_amber_rounded,
                                        color: Colors.orange.shade700,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Multiple login failures detected',
                                          style: TextStyle(
                                            color: Colors.orange.shade700,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Having trouble connecting to the API? Switch to local database mode.',
                                    style: TextStyle(
                                      color: theme.textTheme.bodyMedium?.color,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  SizedBox(
                                    width: double.infinity,
                                    child: OutlinedButton.icon(
                                      onPressed: _switchToLocalDatabase,
                                      icon: const Icon(Icons.storage, size: 18),
                                      label: const Text(
                                          'Switch to Local Database'),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.orange.shade700,
                                        side: BorderSide(
                                          color: Colors.orange.shade700,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 12),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],

                          // // Default Credentials Hint
                          // Container(
                          //   padding: const EdgeInsets.all(12),
                          //   decoration: BoxDecoration(
                          //     color: theme.colorScheme.surfaceContainerHighest,
                          //     borderRadius: BorderRadius.circular(2),
                          //     border:
                          //         Border.all(color: theme.colorScheme.outline),
                          //   ),
                          //   child: Row(
                          //     children: [
                          //       Icon(Icons.info_outline,
                          //           color: theme.colorScheme.onSurfaceVariant,
                          //           size: 20),
                          //       const SizedBox(width: 8),
                          //       Expanded(
                          //         child: Text(
                          //           'Default: admin / admin123',
                          //           style: TextStyle(
                          //             color: theme.colorScheme.onSurfaceVariant,
                          //             fontSize: 12,
                          //           ),
                          //         ),
                          //       ),
                          //     ],
                          //   ),
                          // ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
