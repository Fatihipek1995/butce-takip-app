import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Modern, erişilebilir fintech renk paleti (Açık & Karanlık mod uyumlu)
class FinansAppColors {
  // Ana marka renkleri (Derin ve güven veren safir mavi)
  static const Color primary = Color(0xFF1E88E5);
  static const Color primaryDark = Color(0xFF1565C0);
  static const Color primaryDeep = Color(0xFF0D47A1);
  static const Color primaryIndigo = primary; // Geriye uyumluluk
  static const Color primaryIndigoLight = Color(0xFF42A5F5);
  static const Color primarySoft = Color(0xFFE3F2FD);

  // Nötr yüzey ve metin renkleri
  static const Color secondary = Color(0xFF334155);
  static const Color background = Color(0xFFF6F8FB);
  static const Color surface = Colors.white;
  static const Color backgroundGray = Color(0xFFF1F5F9);
  static const Color borderLight = Color(0xFFE2E8F0);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textGray = Color(0xFF64748B);

  // Karanlık mod yüzey ve metin renkleri
  static const Color darkBackground = Color(0xFF0B1117);
  static const Color darkSurface = Color(0xFF151E27);
  static const Color darkSurfaceElevated = Color(0xFF1E2936);
  static const Color darkBorder = Color(0xFF263342);
  static const Color darkPrimary = Color(0xFF4DA3FF);
  static const Color darkTextLight = Color(0xFFF1F5F9);
  static const Color darkTextGray = Color(0xFF94A3B8);

  // Semantik finans renkleri
  static const Color incomeGreen = Color(0xFF10B981);
  static const Color expenseRed = Color(0xFFEF4444);
  static const Color warningAmber = Color(0xFFF59E0B);

  /// Kategori ikonları için dengeli pastel renkler
  static const List<Color> pastelColors = [
    Color(0xFFDBEAFE),
    Color(0xFFFCE7F3),
    Color(0xFFEDE9FE),
    Color(0xFFD1FAE5),
    Color(0xFFFEF3C7),
    Color(0xFFCCFBF1),
    Color(0xFFF3E8FF),
    Color(0xFFE0F2FE),
    Color(0xFFECFCCB),
    Color(0xFFE2E8F0),
    Color(0xFFFFEDD5),
    Color(0xFFFEE2E2),
  ];

  /// Pastel arka planlarla eşleşen zengin ikon ön plan renkleri
  static const List<Color> pastelForegrounds = [
    Color(0xFF1D4ED8),
    Color(0xFFBE185D),
    Color(0xFF6D28D9),
    Color(0xFF047857),
    Color(0xFFB45309),
    Color(0xFF0F766E),
    Color(0xFF7E22CE),
    Color(0xFF0369A1),
    Color(0xFF4D7C0F),
    Color(0xFF334155),
    Color(0xFFC2410C),
    Color(0xFFB91C1C),
  ];

  static int _categoryColorIndex(String category) {
    var hash = 0;
    for (final unit in category.codeUnits) {
      hash = (hash * 31 + unit) & 0x7FFFFFFF;
    }
    return hash % pastelColors.length;
  }

  static Color pastelForCategory(String category) {
    return pastelColors[_categoryColorIndex(category)];
  }

  static Color foregroundForCategory(String category) {
    return pastelForegrounds[_categoryColorIndex(category)];
  }

  /// Grafik paleti (yüksek ayrışabilirlik)
  static const List<Color> chartPalette = [
    Color(0xFF2563EB),
    Color(0xFF10B981),
    Color(0xFFF59E0B),
    Color(0xFFEF4444),
    Color(0xFF8B5CF6),
    Color(0xFF06B6D4),
    Color(0xFFEC4899),
    Color(0xFF84CC16),
    Color(0xFFF97316),
    Color(0xFF14B8A6),
    Color(0xFF6366F1),
    Color(0xFF64748B),
  ];
}

/// Sayısal tutarlar için hizalı tabular-figures TextStyle yardımcısı
const List<FontFeature> kTabularFigures = [FontFeature.tabularFigures()];

class AppThemes {
  static ThemeData get lightTheme {
    const colorScheme = ColorScheme.light(
      primary: FinansAppColors.primary,
      onPrimary: Colors.white,
      primaryContainer: FinansAppColors.primarySoft,
      onPrimaryContainer: FinansAppColors.primaryDeep,
      secondary: FinansAppColors.secondary,
      onSecondary: Colors.white,
      surface: FinansAppColors.surface,
      onSurface: FinansAppColors.textDark,
      surfaceContainerHighest: FinansAppColors.backgroundGray,
      outline: FinansAppColors.borderLight,
      error: FinansAppColors.expenseRed,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      primaryColor: FinansAppColors.primary,
      scaffoldBackgroundColor: FinansAppColors.background,
      dividerColor: FinansAppColors.borderLight,
      cardTheme: CardThemeData(
        color: FinansAppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: FinansAppColors.borderLight, width: 1),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: FinansAppColors.surface,
        foregroundColor: FinansAppColors.textDark,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: true,
        iconTheme: IconThemeData(color: FinansAppColors.textDark),
        titleTextStyle: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: FinansAppColors.textDark,
          letterSpacing: -0.3,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: FinansAppColors.surface,
        indicatorColor: FinansAppColors.primary.withValues(alpha: 0.14),
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? FinansAppColors.primary : FinansAppColors.textGray,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? FinansAppColors.primary : FinansAppColors.textGray,
            size: 24,
          );
        }),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: FinansAppColors.primary,
        foregroundColor: Colors.white,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: FinansAppColors.backgroundGray,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: FinansAppColors.borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: FinansAppColors.borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: FinansAppColors.primary, width: 1.8),
        ),
      ),
      textTheme: const TextTheme(
        displayLarge: TextStyle(
          fontSize: 34,
          fontWeight: FontWeight.w800,
          color: FinansAppColors.textDark,
          letterSpacing: -0.8,
        ),
        displayMedium: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w800,
          color: FinansAppColors.textDark,
          letterSpacing: -0.6,
        ),
        displaySmall: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          color: FinansAppColors.textDark,
          letterSpacing: -0.4,
        ),
        headlineMedium: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: FinansAppColors.textDark,
          letterSpacing: -0.3,
        ),
        titleLarge: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: FinansAppColors.textDark,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: FinansAppColors.textDark,
        ),
        bodyLarge: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: FinansAppColors.textDark,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: FinansAppColors.textGray,
        ),
        bodySmall: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w400,
          color: FinansAppColors.textGray,
        ),
      ),
    );
  }

  static ThemeData get darkTheme {
    const colorScheme = ColorScheme.dark(
      primary: FinansAppColors.darkPrimary,
      onPrimary: Color(0xFF06203A),
      primaryContainer: Color(0xFF132F4C),
      onPrimaryContainer: Color(0xFFBFDBFE),
      secondary: Color(0xFF94A3B8),
      onSecondary: FinansAppColors.darkBackground,
      surface: FinansAppColors.darkSurface,
      onSurface: FinansAppColors.darkTextLight,
      surfaceContainerHighest: FinansAppColors.darkSurfaceElevated,
      outline: FinansAppColors.darkBorder,
      error: FinansAppColors.expenseRed,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      primaryColor: FinansAppColors.darkPrimary,
      scaffoldBackgroundColor: FinansAppColors.darkBackground,
      dividerColor: FinansAppColors.darkBorder,
      cardTheme: CardThemeData(
        color: FinansAppColors.darkSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: FinansAppColors.darkBorder, width: 1),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: FinansAppColors.darkSurface,
        foregroundColor: FinansAppColors.darkTextLight,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: true,
        iconTheme: IconThemeData(color: FinansAppColors.darkTextLight),
        titleTextStyle: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: FinansAppColors.darkTextLight,
          letterSpacing: -0.3,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: FinansAppColors.darkSurface,
        indicatorColor: FinansAppColors.darkPrimary.withValues(alpha: 0.2),
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? FinansAppColors.darkPrimary
                : FinansAppColors.darkTextGray,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected
                ? FinansAppColors.darkPrimary
                : FinansAppColors.darkTextGray,
            size: 24,
          );
        }),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: FinansAppColors.darkPrimary,
        foregroundColor: const Color(0xFF06203A),
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: FinansAppColors.darkSurfaceElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: FinansAppColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: FinansAppColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: FinansAppColors.darkPrimary, width: 1.8),
        ),
      ),
      textTheme: const TextTheme(
        displayLarge: TextStyle(
          fontSize: 34,
          fontWeight: FontWeight.w800,
          color: FinansAppColors.darkTextLight,
          letterSpacing: -0.8,
        ),
        displayMedium: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w800,
          color: FinansAppColors.darkTextLight,
          letterSpacing: -0.6,
        ),
        displaySmall: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          color: FinansAppColors.darkTextLight,
          letterSpacing: -0.4,
        ),
        headlineMedium: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: FinansAppColors.darkTextLight,
          letterSpacing: -0.3,
        ),
        titleLarge: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: FinansAppColors.darkTextLight,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: FinansAppColors.darkTextLight,
        ),
        bodyLarge: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: FinansAppColors.darkTextLight,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: FinansAppColors.darkTextGray,
        ),
        bodySmall: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w400,
          color: FinansAppColors.darkTextGray,
        ),
      ),
    );
  }
}

/// Tema yöneticisi (Hive settings kutusuna kaydeder)
class ThemeManager extends ChangeNotifier {
  static final ThemeManager _instance = ThemeManager._internal();
  factory ThemeManager() => _instance;
  ThemeManager._internal();

  bool _isDarkMode = false;
  Box? _settingsBox;

  bool get isDarkMode => _isDarkMode;

  Future<void> init() async {
    _settingsBox = Hive.box('settings');
    _isDarkMode = _settingsBox?.get('isDarkMode', defaultValue: false) as bool? ?? false;
    notifyListeners();
  }

  Future<void> toggleTheme() async {
    _isDarkMode = !_isDarkMode;
    await _settingsBox?.put('isDarkMode', _isDarkMode);
    notifyListeners();
  }

  Future<void> setTheme(bool isDark) async {
    if (_isDarkMode == isDark) return;
    _isDarkMode = isDark;
    await _settingsBox?.put('isDarkMode', _isDarkMode);
    notifyListeners();
  }
}
