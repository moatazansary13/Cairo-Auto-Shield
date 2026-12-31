import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class AppTheme {
  AppTheme._();

  static const navy = Color(0xff071324);
  static const cyan = Color(0xff58ddf7);
  static final light = _buildTheme(Brightness.light);
  static final dark = _buildTheme(Brightness.dark);

  static ThemeData _buildTheme(Brightness brightness) {
    final night = brightness == Brightness.dark;
    final paper = night ? const Color(0xff10233c) : Colors.white;
    final canvas = night ? navy : const Color(0xfff1f6fc);
    final ink = night ? const Color(0xfff3f8ff) : navy;
    final accent = night ? cyan : const Color(0xff00677f);
    final colors =
        ColorScheme.fromSeed(
          seedColor: const Color(0xff008cba),
          brightness: brightness,
        ).copyWith(
          surface: paper,
          onSurface: ink,
          primary: accent,
          onPrimary: night ? navy : Colors.white,
          primaryContainer: night
              ? const Color(0xff123e57)
              : const Color(0xffcbf5ff),
          onPrimaryContainer: night ? cyan : navy,
          onSurfaceVariant: night
              ? const Color(0xffb6c7db)
              : const Color(0xff415971),
          outlineVariant: night
              ? const Color(0xff29445f)
              : const Color(0xffc4d5e4),
          outline: night ? const Color(0xff7795b0) : const Color(0xff657d94),
          error: night ? const Color(0xffff919a) : const Color(0xffb01f35),
        );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      brightness: brightness,
    );
    final type = GoogleFonts.interTextTheme(base.textTheme)
        .apply(bodyColor: ink, displayColor: ink);
    final fonts = type.copyWith(
      headlineSmall: type.headlineSmall?.copyWith(
        fontSize: 28,
        height: 34 / 28,
        fontWeight: FontWeight.w800,
        letterSpacing: -.8,
      ),
      titleLarge: type.titleLarge?.copyWith(
        fontSize: 20,
        height: 1.3,
        fontWeight: FontWeight.w700,
        letterSpacing: -.35,
      ),
      titleMedium: type.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      bodyLarge: type.bodyLarge?.copyWith(height: 1.5),
      labelLarge: type.labelLarge?.copyWith(
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w700,
      ),
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: colors.outline),
    );
    return base.copyWith(
      textTheme: fonts,
      scaffoldBackgroundColor: canvas,
      dividerColor: colors.outlineVariant,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: canvas,
        foregroundColor: ink,
        titleTextStyle: fonts.titleLarge,
      ),
      cardTheme: CardThemeData(
        margin: EdgeInsets.zero,
        elevation: 0,
        color: paper,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: colors.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: paper,
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: accent, width: 2),
        ),
        errorMaxLines: 6,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        contentPadding: const EdgeInsets.all(16),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: shape,
          textStyle: fonts.titleMedium,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: shape,
          textStyle: fonts.titleMedium,
          side: BorderSide(color: colors.outline),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: paper,
        indicatorColor: colors.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => fonts.labelMedium?.copyWith(
            color: states.contains(WidgetState.selected)
                ? accent
                : colors.onSurfaceVariant,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
