import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:responsive_framework/responsive_framework.dart';

import 'providers/auth_provider.dart';
import 'providers/session_provider.dart';
import 'providers/navigation_provider.dart';
import 'providers/connectivity_provider.dart';
import 'providers/loading_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/notification_provider.dart';
import 'screens/dashboard_screen.dart';
import 'screens/login_screen.dart';
import 'theme/ace.dart';
import 'utils/app_paths.dart';
import 'utils/app_restarter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppPaths.init();
  runApp(const RestartScope(child: MyApp()));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final sessionProvider = SessionProvider();
    final authProvider = AuthProvider();
    authProvider.setSessionProvider(sessionProvider);

    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: sessionProvider),
        ChangeNotifierProvider.value(value: authProvider),
        ChangeNotifierProvider(create: (_) => NavigationProvider()),
        ChangeNotifierProvider(create: (_) => ConnectivityProvider()),
        ChangeNotifierProvider(create: (_) => LoadingProvider()),
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider(
            create: (_) => NotificationProvider()..refreshCount()),
      ],
      child: Consumer2<SessionProvider, SettingsProvider>(
        builder: (context, sessionProvider, settingsProvider, _) {
          // Get theme colors from settings
          final primaryColor = settingsProvider.getPrimaryColor();
          final secondaryColor = settingsProvider.getSecondaryColor();
          final buttonColor = settingsProvider.getButtonColor();
          final backgroundColor = settingsProvider.getBackgroundColor();
          final foregroundColor = settingsProvider.getForegroundColor();
          final primaryFontSize = settingsProvider.settings.primaryFontSize;
          final secondaryFontSize = settingsProvider.settings.secondaryFontSize;
          final themeMode = settingsProvider.getThemeMode();

          // Create base text theme
          final baseTextTheme = GoogleFonts.openSansTextTheme();
          final baseTextThemeDark =
              GoogleFonts.openSansTextTheme(ThemeData.dark().textTheme);

          // Light theme
          final lightTheme = ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: primaryColor,
              brightness: Brightness.light,
              primary: primaryColor,
              secondary: secondaryColor,
            ),
            scaffoldBackgroundColor: backgroundColor,
            primaryColor: primaryColor,
            cardColor: backgroundColor,
            textTheme: baseTextTheme.copyWith(
              bodyLarge: baseTextTheme.bodyLarge
                  ?.copyWith(fontSize: primaryFontSize, color: foregroundColor),
              bodyMedium: baseTextTheme.bodyMedium?.copyWith(
                  fontSize: secondaryFontSize, color: foregroundColor),
              bodySmall: baseTextTheme.bodySmall?.copyWith(
                  fontSize: secondaryFontSize, color: foregroundColor),
              titleLarge: baseTextTheme.titleLarge?.copyWith(
                  fontSize: primaryFontSize * 1.25, color: foregroundColor),
              titleMedium: baseTextTheme.titleMedium?.copyWith(
                  fontSize: primaryFontSize * 1.1, color: foregroundColor),
              titleSmall: baseTextTheme.titleSmall
                  ?.copyWith(fontSize: primaryFontSize, color: foregroundColor),
              labelLarge: baseTextTheme.labelLarge
                  ?.copyWith(fontSize: primaryFontSize, color: foregroundColor),
              labelMedium: baseTextTheme.labelMedium?.copyWith(
                  fontSize: secondaryFontSize, color: foregroundColor),
              labelSmall: baseTextTheme.labelSmall?.copyWith(
                  fontSize: secondaryFontSize * 0.9, color: foregroundColor),
            ),
            elevatedButtonTheme: ElevatedButtonThemeData(
              style: ElevatedButton.styleFrom(
                backgroundColor: buttonColor,
                foregroundColor: Colors.white,
              ),
            ),
            dividerColor: Colors.grey.shade200,
            visualDensity: VisualDensity.compact,
            useMaterial3: true,
          );

          // Dark theme
          const darkBackgroundColor = Color(0xFF121212);
          final darkForegroundColor = Colors.grey.shade100;

          final darkTheme = ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: primaryColor,
              brightness: Brightness.dark,
              primary: primaryColor,
              secondary: secondaryColor,
            ),
            scaffoldBackgroundColor: darkBackgroundColor,
            primaryColor: primaryColor,
            cardColor: darkBackgroundColor,
            textTheme: baseTextThemeDark.copyWith(
              bodyLarge: baseTextThemeDark.bodyLarge?.copyWith(
                  fontSize: primaryFontSize, color: darkForegroundColor),
              bodyMedium: baseTextThemeDark.bodyMedium?.copyWith(
                  fontSize: secondaryFontSize, color: darkForegroundColor),
              bodySmall: baseTextThemeDark.bodySmall?.copyWith(
                  fontSize: secondaryFontSize, color: darkForegroundColor),
              titleLarge: baseTextThemeDark.titleLarge?.copyWith(
                  fontSize: primaryFontSize * 1.25, color: darkForegroundColor),
              titleMedium: baseTextThemeDark.titleMedium?.copyWith(
                  fontSize: primaryFontSize * 1.1, color: darkForegroundColor),
              titleSmall: baseTextThemeDark.titleSmall?.copyWith(
                  fontSize: primaryFontSize, color: darkForegroundColor),
              labelLarge: baseTextThemeDark.labelLarge?.copyWith(
                  fontSize: primaryFontSize, color: darkForegroundColor),
              labelMedium: baseTextThemeDark.labelMedium?.copyWith(
                  fontSize: secondaryFontSize, color: darkForegroundColor),
              labelSmall: baseTextThemeDark.labelSmall?.copyWith(
                  fontSize: secondaryFontSize * 0.9,
                  color: darkForegroundColor),
            ),
            elevatedButtonTheme: ElevatedButtonThemeData(
              style: ElevatedButton.styleFrom(
                backgroundColor: buttonColor,
                foregroundColor: Colors.white,
              ),
            ),
            dividerColor: Colors.grey.shade700,
            visualDensity: VisualDensity.compact,
            useMaterial3: true,
          );

          return MaterialApp(
            title: 'Point of Sale',
            debugShowCheckedModeBanner: false,
            themeMode: themeMode,
            theme: Ace.apply(lightTheme),
            darkTheme: Ace.apply(darkTheme),
            builder: (context, child) {
              // Smaller, denser text app-wide (applies to hardcoded sizes too).
              final mq = MediaQuery.of(context);
              final scale = mq.size.width < 450 ? 0.92 : 0.9;
              return MediaQuery(
                data: mq.copyWith(
                    textScaler:
                        TextScaler.linear(mq.textScaler.scale(1) * scale)),
                child: Scaffold(
                  body: ResponsiveBreakpoints.builder(
                    child: child!,
                    breakpoints: [
                      const Breakpoint(start: 0, end: 450, name: MOBILE),
                      const Breakpoint(start: 451, end: 800, name: TABLET),
                      const Breakpoint(start: 801, end: 1920, name: DESKTOP),
                    ],
                  ),
                ),
              );
            },
            home: sessionProvider.hasSession
                ? const DashboardScreen()
                : const LoginScreen(),
          );
        },
      ),
    );
  }
}
