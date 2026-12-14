import 'package:material_ui/material_ui.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get light => _build(Brightness.light);

  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;

    final background = isDark
        ? const Color(0xFF0A0A0A)
        : const Color(0xFFFFFFFF);

    final foreground = isDark
        ? const Color(0xFFFAFAFA)
        : const Color(0xFF0A0A0A);

    final primary = isDark ? const Color(0xFFE5E5E5) : const Color(0xFF171717);

    final primaryForeground = isDark
        ? const Color(0xFF171717)
        : const Color(0xFFFAFAFA);

    final surface = isDark ? const Color(0xFF171717) : const Color(0xFFFFFFFF);

    final muted = isDark ? const Color(0xFF262626) : const Color(0xFFF5F5F5);

    final mutedForeground = isDark
        ? const Color(0xFFA3A3A3)
        : const Color(0xFF737373);

    final border = isDark ? const Color(0xFF303030) : const Color(0xFFE5E5E5);

    final error = isDark ? const Color(0xFFFF6467) : const Color(0xFFDC2626);

    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: primary,
          brightness: brightness,
        ).copyWith(
          primary: primary,
          onPrimary: primaryForeground,
          primaryContainer: muted,
          onPrimaryContainer: foreground,

          secondary: muted,
          onSecondary: foreground,
          secondaryContainer: muted,
          onSecondaryContainer: foreground,

          tertiary: mutedForeground,
          onTertiary: background,
          tertiaryContainer: muted,
          onTertiaryContainer: foreground,

          surface: surface,
          onSurface: foreground,
          onSurfaceVariant: mutedForeground,

          surfaceDim: background,
          surfaceBright: surface,
          surfaceContainerLowest: background,
          surfaceContainerLow: surface,
          surfaceContainer: surface,
          surfaceContainerHigh: muted,
          surfaceContainerHighest: muted,
          surfaceTint: Colors.transparent,

          inverseSurface: foreground,
          onInverseSurface: background,
          inversePrimary: primaryForeground,

          outline: border,
          outlineVariant: border,

          error: error,
          onError: isDark ? const Color(0xFF171717) : Colors.white,
        );

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
    );

    final borderedShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: BorderSide(color: border),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      dividerColor: border,
      shadowColor: Colors.transparent,

      // App bar
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: foreground,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),

      // Primary buttons
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 42),
          shape: shape,
          elevation: 0,
        ),
      ),

      // Secondary buttons
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: foreground,
          minimumSize: const Size(0, 42),
          side: BorderSide(color: border),
          shape: shape,
        ),
      ),

      // Text buttons
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: foreground,
          minimumSize: const Size(0, 42),
          shape: shape,
        ),
      ),

      // Input fields
      inputDecorationTheme: InputDecorationTheme(
        filled: false,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        hintStyle: TextStyle(color: mutedForeground),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: primary, width: 1.5),
        ),
      ),

      // Dialogs
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.black,
        elevation: 8,
        shape: borderedShape,
        titleTextStyle: TextStyle(
          color: foreground,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
        contentTextStyle: TextStyle(color: foreground, fontSize: 14),
      ),

      // Notifications
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: surface,
        contentTextStyle: TextStyle(color: foreground, fontSize: 14),
        actionTextColor: primary,
        closeIconColor: mutedForeground,
        showCloseIcon: true,
        elevation: 4,
        width: 400,
        shape: borderedShape,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),

      // Popup menus
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 4,
        shape: borderedShape,
        textStyle: TextStyle(color: foreground, fontSize: 14),
      ),

      // Dropdown menus
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(surface),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(borderedShape),
          elevation: const WidgetStatePropertyAll(4),
        ),
      ),

      // Tooltips
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: foreground,
          borderRadius: BorderRadius.circular(6),
        ),
        textStyle: TextStyle(color: background, fontSize: 12),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        waitDuration: const Duration(milliseconds: 500),
      ),

      // Dividers
      dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
    );
  }
}
