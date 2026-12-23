import 'package:material_ui/material_ui.dart';

ThemeData buildPosTheme({
  bool compact = false,
  Brightness brightness = Brightness.light,
}) {
  const brand = Color(0xFF176B5B);
  final dark = brightness == Brightness.dark;
  final ink = dark ? const Color(0xFFE7EEEA) : const Color(0xFF172522);
  final body = dark ? const Color(0xFFC0CCC6) : const Color(0xFF40504B);
  final surface = dark ? const Color(0xFF1B2220) : const Color(0xFFFCFDFB);
  final inputFill = dark ? const Color(0xFF242D2A) : const Color(0xFFF7F9F8);
  final outline = dark ? const Color(0xFF46534E) : const Color(0xFFDCE5E1);

  return ThemeData(
    useMaterial3: true,
    fontFamilyFallback: const ['NotoSansMyanmar'],
    colorScheme: ColorScheme.fromSeed(
      seedColor: brand,
      brightness: brightness,
      surface: surface,
    ),
    scaffoldBackgroundColor: dark
        ? const Color(0xFF111715)
        : const Color(0xFFF4F7F5),
    textTheme: TextTheme(
      headlineMedium: TextStyle(
        color: ink,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      ),
      titleLarge: TextStyle(color: ink, fontWeight: FontWeight.w700),
      bodyLarge: TextStyle(color: body, height: 1.45),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: inputFill,
      contentPadding: EdgeInsets.symmetric(
        horizontal: compact ? 14 : 16,
        vertical: compact ? 12 : 16,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: brand, width: 1.6),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 18),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(compact ? 12 : 14),
        ),
        textStyle: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: compact ? 14 : 16,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 18),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(compact ? 12 : 14),
        ),
        textStyle: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: compact ? 14 : 15,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12),
        textStyle: TextStyle(fontSize: compact ? 14 : 15),
      ),
    ),
    chipTheme: compact
        ? const ChipThemeData(
            padding: EdgeInsets.symmetric(horizontal: 4),
            labelPadding: EdgeInsets.symmetric(horizontal: 2),
          )
        : null,
    listTileTheme: compact
        ? const ListTileThemeData(
            dense: true,
            contentPadding: EdgeInsets.symmetric(horizontal: 16),
          )
        : null,
    appBarTheme: AppBarTheme(toolbarHeight: compact ? 50 : 56),
    dialogTheme: compact
        ? const DialogThemeData(
            insetPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          )
        : null,
  );
}
