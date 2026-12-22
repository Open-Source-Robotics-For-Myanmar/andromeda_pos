import 'package:material_ui/material_ui.dart';

ThemeData buildPosTheme({bool compact = false}) {
  const brand = Color(0xFF176B5B);
  const ink = Color(0xFF172522);

  return ThemeData(
    useMaterial3: true,
    fontFamilyFallback: const ['NotoSansMyanmar'],
    colorScheme: ColorScheme.fromSeed(
      seedColor: brand,
      brightness: Brightness.light,
      surface: const Color(0xFFFCFDFB),
    ),
    scaffoldBackgroundColor: const Color(0xFFF4F7F5),
    textTheme: const TextTheme(
      headlineMedium: TextStyle(
        color: ink,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      ),
      titleLarge: TextStyle(color: ink, fontWeight: FontWeight.w700),
      bodyLarge: TextStyle(color: Color(0xFF40504B), height: 1.45),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFF7F9F8),
      contentPadding: EdgeInsets.symmetric(
        horizontal: compact ? 14 : 16,
        vertical: compact ? 12 : 16,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFDCE5E1)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFDCE5E1)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: brand, width: 1.6),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: Size(64, compact ? 46 : 52),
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
        minimumSize: Size(64, compact ? 46 : 52),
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
        minimumSize: Size(48, compact ? 40 : 44),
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
