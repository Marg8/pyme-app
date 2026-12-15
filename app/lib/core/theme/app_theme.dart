import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppThemePreset {
  forest('Esmeralda', Color(0xFF176B4D)),
  ocean('Océano', Color(0xFF2367A9)),
  violet('Violeta', Color(0xFF7C3AED)),
  coral('Coral', Color(0xFFDB684A)),
  graphite('Grafito', Color(0xFF4B5563));

  const AppThemePreset(this.label, this.color);
  final String label;
  final Color color;
}

/// Tema visual de DeliveryProfit.
abstract final class AppTheme {
  static const AppThemePreset defaultPreset = AppThemePreset.forest;

  /// Colores de marca por plataforma de delivery.
  static const Color didiColor = Color(0xFFFF7A45);
  static const Color rappiColor = Color(0xFFFF4E6A);
  static const Color uberEatsColor = Color(0xFF06C167);

  static const Color profitColor = Color(0xFF16A34A);
  static const Color lossColor = Color(0xFFDC2626);

  static ThemeData light(AppThemePreset preset) =>
      _build(preset, Brightness.light);

  static ThemeData dark(AppThemePreset preset) =>
      _build(preset, Brightness.dark);

  static ThemeData _build(AppThemePreset preset, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: preset.color,
      brightness: brightness,
    );
    final surface = isDark ? const Color(0xFF18201D) : Colors.white;
    final border = isDark ? const Color(0xFF2C3834) : const Color(0xFFE5EAE7);
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      scaffoldBackgroundColor:
          isDark ? const Color(0xFF0E1412) : const Color(0xFFF5F7F6),
      dividerColor: border,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: const AppBarTheme(
        toolbarHeight: 64,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 1,
        titleSpacing: 20,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 42),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: surface,
        indicatorColor: scheme.primaryContainer,
        selectedIconTheme: IconThemeData(color: preset.color),
        selectedLabelTextStyle: TextStyle(
          color: preset.color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        backgroundColor: surface,
        indicatorColor: scheme.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontWeight:
                states.contains(WidgetState.selected) ? FontWeight.w700 : null,
            fontSize: 12,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(18)),
          side: BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

class ThemeController extends Notifier<AppThemePreset> {
  static const _key = 'delivery_profit_theme';

  @override
  AppThemePreset build() {
    _load();
    return AppTheme.defaultPreset;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final index = prefs.getInt(_key);
    if (index != null && index >= 0 && index < AppThemePreset.values.length) {
      state = AppThemePreset.values[index];
    }
  }

  Future<void> select(AppThemePreset preset) async {
    state = preset;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_key, preset.index);
  }
}

final themeProvider =
    NotifierProvider<ThemeController, AppThemePreset>(ThemeController.new);

/// Modo claro/oscuro. El predeterminado es oscuro; la elección se guarda.
class ThemeModeController extends Notifier<ThemeMode> {
  static const _key = 'delivery_profit_theme_mode';

  @override
  ThemeMode build() {
    _load();
    return ThemeMode.dark;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_key) == 'light') state = ThemeMode.light;
  }

  Future<void> select(ThemeMode mode) async {
    state = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, mode == ThemeMode.light ? 'light' : 'dark');
  }
}

final themeModeProvider =
    NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);
