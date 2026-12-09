import 'package:flutter/material.dart';

/// Look & feel matching the ACE / Bootstrap admin panel the business uses.
/// All screens pull colours and table styling from here so they stay
/// consistent in both light and dark modes.
class Ace {
  Ace._();

  // Brand colours (ACE defaults).
  static const blue = Color(0xFF438EB9); // navbar
  static const primary = Color(0xFF428BCA); // btn-primary
  static const link = Color(0xFF337AB7);
  static const title = Color(0xFF2679B5); // page-header h1
  static const widgetTitle = Color(0xFF669FC7);
  static const green = Color(0xFF87B87F); // btn-success
  static const green2 = Color(0xFF28A745);
  static const red = Color(0xFFD15B47); // btn-danger
  static const orange = Color(0xFFFFB752); // btn-warning
  static const info = Color(0xFF6FB3E0); // btn-info
  static const purple = Color(0xFF9585BF);
  static const grey = Color(0xFFABBAC3);

  static bool dark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;

  static Color pageBg(BuildContext c) =>
      dark(c) ? const Color(0xFF141518) : Colors.white;
  static Color panelBg(BuildContext c) =>
      dark(c) ? const Color(0xFF1C1D21) : Colors.white;
  static Color border(BuildContext c) =>
      dark(c) ? const Color(0xFF34363C) : const Color(0xFFCCCCCC);
  static Color lightBorder(BuildContext c) =>
      dark(c) ? const Color(0xFF2E3036) : const Color(0xFFDDDDDD);
  static Color headerBg(BuildContext c) =>
      dark(c) ? const Color(0xFF24262B) : const Color(0xFFF2F2F2);
  static Color text(BuildContext c) =>
      dark(c) ? const Color(0xFFE6E8EB) : const Color(0xFF393939);
  static Color muted(BuildContext c) =>
      dark(c) ? const Color(0xFF9AA0A6) : const Color(0xFF707070);
  static Color sidebarBg(BuildContext c) =>
      dark(c) ? const Color(0xFF1A1B1F) : const Color(0xFFF2F2F2);
  static Color sidebarItemBorder(BuildContext c) =>
      dark(c) ? const Color(0xFF26282D) : const Color(0xFFE5E5E5);
  static Color breadcrumbBg(BuildContext c) =>
      dark(c) ? const Color(0xFF1C1D21) : const Color(0xFFF5F5F5);

  /// `.table-bordered` grid lines for [DataTable.border].
  static TableBorder tableBorder(BuildContext c) =>
      TableBorder.all(color: lightBorder(c), width: 1);

  /// Gradient used by ACE widget headers and table heads.
  static LinearGradient headerGradient(BuildContext c) => dark(c)
      ? const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF26282D), Color(0xFF202226)])
      : const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFFFF), Color(0xFFEEEEEE)]);

  /// Applies ACE component styling on top of a base [ThemeData].
  static ThemeData apply(ThemeData base) {
    final isDark = base.brightness == Brightness.dark;
    final border = isDark ? const Color(0xFF34363C) : const Color(0xFFCCCCCC);
    final light = isDark ? const Color(0xFF2E3036) : const Color(0xFFDDDDDD);
    final textC = isDark ? const Color(0xFFE6E8EB) : const Color(0xFF393939);
    final mutedC = isDark ? const Color(0xFF9AA0A6) : const Color(0xFF707070);
    final headBg = isDark ? const Color(0xFF24262B) : const Color(0xFFF2F2F2);
    const square = RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(2)));
    const btnPad = EdgeInsets.symmetric(horizontal: 12, vertical: 8);
    const btnText = TextStyle(fontSize: 13, fontWeight: FontWeight.w500);

    return base.copyWith(
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      dividerColor: light,
      dividerTheme: DividerThemeData(color: light, thickness: 1, space: 1),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: isDark ? const Color(0xFF1C1D21) : Colors.white,
        shape: RoundedRectangleBorder(
            side: BorderSide(color: border),
            borderRadius: BorderRadius.circular(2)),
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStatePropertyAll(headBg),
        headingRowHeight: 34,
        dataRowMinHeight: 30,
        dataRowMaxHeight: 40,
        horizontalMargin: 10,
        columnSpacing: 16,
        dividerThickness: 1,
        headingTextStyle:
            TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: mutedC),
        dataTextStyle: TextStyle(fontSize: 13, color: textC),
        dataRowColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.hovered)
                ? (isDark ? const Color(0xFF23252A) : const Color(0xFFF1F5F9))
                : null),
      ),
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        labelStyle: TextStyle(fontSize: 13, color: mutedC),
        hintStyle: TextStyle(fontSize: 13, color: mutedC),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(0),
            borderSide:
                BorderSide(color: isDark ? border : const Color(0xFFD5D5D5))),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(0),
            borderSide:
                BorderSide(color: isDark ? border : const Color(0xFFD5D5D5))),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(0),
            borderSide: const BorderSide(color: Color(0xFFF59942))),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          shape: square,
          padding: btnPad,
          textStyle: btnText,
          minimumSize: const Size(0, 34),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: square,
          padding: btnPad,
          textStyle: btnText,
          minimumSize: const Size(0, 34),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: square,
          padding: btnPad,
          textStyle: btnText,
          minimumSize: const Size(0, 34),
          side: BorderSide(color: border),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: square,
          textStyle: btnText,
          foregroundColor: isDark ? const Color(0xFF6FB3E0) : Ace.link,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(shape: square),
      ),
      dialogTheme: DialogThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2)),
        titleTextStyle: const TextStyle(
            fontSize: 17, fontWeight: FontWeight.w400, color: Ace.title),
      ),
      listTileTheme: const ListTileThemeData(
        dense: true,
        visualDensity: VisualDensity.compact,
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2)),
        labelStyle: const TextStyle(fontSize: 12),
      ),
      tabBarTheme: TabBarThemeData(
        labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        unselectedLabelStyle: const TextStyle(fontSize: 13),
        labelColor: isDark ? const Color(0xFF6FB3E0) : Ace.link,
        indicatorColor: const Color(0xFF4C8FBD),
      ),
      tooltipTheme: const TooltipThemeData(
        textStyle: TextStyle(fontSize: 12, color: Colors.white),
        decoration: BoxDecoration(color: Color(0xFF333333)),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(2))),
      ),
      popupMenuTheme: PopupMenuThemeData(
        shape: RoundedRectangleBorder(
            side: BorderSide(color: border),
            borderRadius: BorderRadius.circular(0)),
        textStyle: TextStyle(fontSize: 13, color: textC),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(1)),
      ),
    );
  }
}
