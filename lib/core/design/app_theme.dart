import 'package:flutter/material.dart';

/// Design tokens copied from the web app (`swe-front/src/styles/global.css`),
/// so both clients look like one product.
abstract final class Brand {
  /// Accent: the logo's own orange (its centre is about #E8602A).
  static const orange = Color(0xFFE2562A);
  static const orangeHover = Color(0xFFC9431C);
  static const warmOrange = Color(0xFFF0702D);
  static const red = Color(0xFFDA3F2B);

  /// Orange dark enough for text and icons on white (contrast above 4.5:1).
  static const orangeText = Color(0xFFC2410C);
  static const ink = Color(0xFF1B1B1B);
  static const muted = Color(0xFF6B6B67);
  static const border = Color(0xFFEBE4E0);
  static const pale = Color(0xFFFEEEE4);
  static const accentStrong = Color(0xFFB23C0E);
  static const success = Color(0xFF1F6F47);
  static const successSoft = Color(0xFFE5F3EC);

  /// Errors, cancelled states, destructive actions: a deep orange, to stay
  /// inside the logo's palette.
  static const danger = Color(0xFFB93A0B);
  static const dangerSoft = Color(0xFFFCE3D4);

  /// The door scanner's "do not admit": true red, so a rejected ticket can
  /// never be mistaken for the orange brand colour.
  static const reject = Color(0xFFB0151B);
  static const infoSoft = Color(0xFFEAF0F8);
  static const info = Color(0xFF23466E);

  /// Logo gradient used for the header rule and hero strips.
  static const gradient = LinearGradient(
    colors: [red, Color(0xFFE8622A), warmOrange],
  );

  /// Buttons use the logo's orange range; white bold text on it.
  static const buttonGradient = LinearGradient(
    colors: [Color(0xFFE8672B), Color(0xFFDC4B23)],
  );

  /// Headings are serif on the web (Newsreader); fall back to system serif.
  static const serif = 'Georgia';
  static const serifFallback = ['Newsreader', 'Iowan Old Style', 'serif'];

  static const radiusSm = 12.0;
  static const radiusMd = 16.0;
  static const radiusLg = 20.0;

  static TextStyle _serif(double size, {double height = 1.2}) => TextStyle(
    fontFamily: serif,
    fontFamilyFallback: serifFallback,
    fontSize: size,
    fontWeight: FontWeight.w400,
    height: height,
    color: ink,
  );

  static ThemeData get theme => ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: Colors.white,
    colorScheme: ColorScheme.fromSeed(seedColor: orange).copyWith(
      primary: orange,
      onPrimary: Colors.white,
      secondary: warmOrange,
      onSecondary: Colors.white,
      surface: Colors.white,
      error: danger,
      outline: border,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: _serif(24),
      shape: const Border(bottom: BorderSide(color: border)),
    ),
    textTheme: TextTheme(
      headlineLarge: _serif(34),
      headlineMedium: _serif(28),
      headlineSmall: _serif(24),
      titleLarge: _serif(22),
      titleMedium: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
      bodyLarge: const TextStyle(fontSize: 16, height: 1.5, color: ink),
      bodyMedium: const TextStyle(fontSize: 14, height: 1.5, color: ink),
      bodySmall: const TextStyle(fontSize: 12, height: 1.4, color: muted),
      labelLarge: const TextStyle(fontWeight: FontWeight.w600),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: orange,
        foregroundColor: Colors.white,
        disabledBackgroundColor: const Color(0xFFF3BE9F),
        disabledForegroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size(48, 52),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSm),
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: orange,
        foregroundColor: Colors.white,
        disabledBackgroundColor: const Color(0xFFF3BE9F),
        disabledForegroundColor: Colors.white,
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSm),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: orangeText),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ink,
        minimumSize: const Size(48, 48),
        side: const BorderSide(color: border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSm),
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: pale,
      side: const BorderSide(color: border),
      labelStyle: const TextStyle(color: ink, fontWeight: FontWeight.w500),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      floatingLabelStyle: const TextStyle(color: ink),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radiusSm),
        borderSide: const BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radiusSm),
        borderSide: const BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radiusSm),
        borderSide: const BorderSide(color: orange, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radiusSm),
        borderSide: const BorderSide(color: danger),
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: Colors.white,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radiusLg),
        side: const BorderSide(color: border),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: pale,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? accentStrong : muted,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: s.contains(WidgetState.selected) ? accentStrong : muted,
        ),
      ),
    ),
    dividerTheme: const DividerThemeData(color: border, space: 1),
    listTileTheme: const ListTileThemeData(iconColor: muted),
    badgeTheme: const BadgeThemeData(
      backgroundColor: orange,
      textColor: Colors.white,
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: orange),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Colors.white : muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? orange : border,
      ),
    ),
  );
}
