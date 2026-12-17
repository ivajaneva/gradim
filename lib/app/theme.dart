import 'package:flutter/material.dart';

/// Colors of the mockups (dokumentacija/mockupi/izvor/style.css).
class AppColors {
  const AppColors._();

  /// Main color: buttons, active tab, progress.
  static const orange = Color(0xFFF26A1B);

  /// Dark header and selected chips.
  static const dark = Color(0xFF1F2430);

  /// Screen background behind the white cards.
  static const background = Color(0xFFF3F4F6);
  static const surface = Colors.white;

  static const text = Color(0xFF111111);

  /// Secondary text: subtitles, captions, section labels.
  static const muted = Color(0xFF6B7280);

  /// Inactive tab icons and labels. Darker than in the mockups (#8a8f98),
  /// so the small labels are readable (contrast 4.8:1 on white).
  static const inactive = Color(0xFF6B7280);

  /// Lines, progress track and the top edge of the navigation bar.
  static const border = Color(0xFFE5E7EB);

  /// Edge of outlined buttons and chips.
  static const outline = Color(0xFFE1E3E7);

  /// Edge of input fields.
  static const fieldBorder = Color(0xFFECEEF1);

  /// Lines between rows inside a card.
  static const divider = Color(0xFFF0F1F3);

  static const green = Color(0xFF16A34A);
  static const red = Color(0xFFDC2626);
}

/// Smallest size of anything the user taps. The app is used on the
/// construction site, often with gloves.
const double minTapSize = 48;

/// Radius of buttons and input fields.
const double controlRadius = 14;

/// Radius of cards.
const double cardRadius = 16;

/// The look of the whole app, following the mockups.
ThemeData buildAppTheme() {
  final colorScheme = ColorScheme.fromSeed(seedColor: AppColors.orange)
      .copyWith(
        primary: AppColors.orange,
        onPrimary: Colors.white,
        secondary: AppColors.dark,
        onSecondary: Colors.white,
        surface: AppColors.surface,
        onSurface: AppColors.text,
        onSurfaceVariant: AppColors.muted,
        error: AppColors.red,
        outline: AppColors.outline,
        outlineVariant: AppColors.border,
      );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    fontFamily: 'Inter',
  );
  final textTheme = _textTheme(base.textTheme);
  final controlShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(controlRadius),
  );
  const buttonText = TextStyle(
    fontFamily: 'Inter',
    fontSize: 16.5,
    fontWeight: FontWeight.w700,
  );

  return base.copyWith(
    scaffoldBackgroundColor: AppColors.background,
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: textTheme.headlineSmall,
    ),
    cardTheme: const CardThemeData(
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(cardRadius)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.orange,
        foregroundColor: Colors.white,
        minimumSize: const Size(minTapSize, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
        shape: controlShape,
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.text,
        minimumSize: const Size(minTapSize, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
        side: const BorderSide(color: AppColors.outline),
        shape: controlShape,
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.orange,
        minimumSize: const Size(minTapSize, minTapSize),
        shape: controlShape,
        textStyle: buttonText.copyWith(fontSize: 15),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(minTapSize, minTapSize),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.orange,
      foregroundColor: Colors.white,
      extendedTextStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 16,
        fontWeight: FontWeight.w700,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      labelStyle: const TextStyle(color: AppColors.muted),
      floatingLabelStyle: const TextStyle(color: AppColors.muted),
      border: _fieldBorder(AppColors.fieldBorder),
      enabledBorder: _fieldBorder(AppColors.fieldBorder),
      disabledBorder: _fieldBorder(AppColors.fieldBorder),
      focusedBorder: _fieldBorder(AppColors.orange, width: 1.5),
      errorBorder: _fieldBorder(AppColors.red),
      focusedErrorBorder: _fieldBorder(AppColors.red, width: 1.5),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.dark,
      secondarySelectedColor: AppColors.dark,
      side: const BorderSide(color: AppColors.outline),
      shape: const StadiumBorder(),
      // White text on the dark selected chip, for every kind of chip
      // (FilterChip does not use secondaryLabelStyle).
      labelStyle: textTheme.bodyMedium?.copyWith(
        fontWeight: FontWeight.w500,
        color: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.white
              : AppColors.text,
        ),
      ),
      checkmarkColor: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 68,
      indicatorColor: Colors.transparent,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 26,
          color: states.contains(WidgetState.selected)
              ? AppColors.orange
              : AppColors.inactive,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontFamily: 'Inter',
          fontSize: 12,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          color: selected ? AppColors.orange : AppColors.inactive,
        );
      }),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.divider,
      thickness: 1,
      space: 1,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.orange,
      linearTrackColor: AppColors.border,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(controlRadius),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AppColors.dark,
      behavior: SnackBarBehavior.floating,
    ),
  );
}

/// Text sizes of the mockups.
TextTheme _textTheme(TextTheme material) {
  final base = material.apply(
    bodyColor: AppColors.text,
    displayColor: AppColors.text,
  );
  return base.copyWith(
    // Large title in the dark header (screen 01).
    headlineMedium: base.headlineMedium?.copyWith(
      fontSize: 28,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.4,
    ),
    // Screen title.
    headlineSmall: base.headlineSmall?.copyWith(
      fontSize: 23,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.3,
      height: 1.15,
    ),
    // Big numbers and card titles.
    titleLarge: base.titleLarge?.copyWith(
      fontSize: 20,
      fontWeight: FontWeight.w700,
    ),
    titleMedium: base.titleMedium?.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w600,
    ),
    titleSmall: base.titleSmall?.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w600,
    ),
    bodyLarge: base.bodyLarge?.copyWith(fontSize: 16),
    bodyMedium: base.bodyMedium?.copyWith(fontSize: 15),
    // Subtitles and captions.
    bodySmall: base.bodySmall?.copyWith(fontSize: 13, color: AppColors.muted),
    labelLarge: base.labelLarge?.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w600,
    ),
    // Section labels, e.g. PROJECTS.
    labelMedium: base.labelMedium?.copyWith(
      fontSize: 12.5,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.6,
      color: AppColors.muted,
    ),
    labelSmall: base.labelSmall?.copyWith(
      fontSize: 12.5,
      fontWeight: FontWeight.w600,
    ),
  );
}

OutlineInputBorder _fieldBorder(Color color, {double width = 1}) {
  return OutlineInputBorder(
    borderRadius: BorderRadius.circular(controlRadius),
    borderSide: BorderSide(color: color, width: width),
  );
}
