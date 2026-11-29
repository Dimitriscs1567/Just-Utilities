import 'package:material_ui/material_ui.dart';

/// The palette's key colors: indigo for actions and selection, amber for
/// accents (projections, yearly earnings).
abstract final class AppPalette {
  static const indigo = Color(0xFF4F46E5);
  static const amber = Color(0xFFD97706);

  /// The app icon's background, a shade darker than [indigo].
  static const iconIndigo = Color(0xFF4338CA);
}

/// Colors for money going up or down, which the color scheme has no role for.
@immutable
class FinanceColors extends ThemeExtension<FinanceColors> {
  const FinanceColors({
    required this.gain,
    required this.loss,
    required this.gainContainer,
    required this.lossContainer,
  });

  static const light = FinanceColors(
    gain: Color(0xFF15803D),
    loss: Color(0xFFB91C1C),
    gainContainer: Color(0xFFDCFCE7),
    lossContainer: Color(0xFFFEE2E2),
  );

  static const dark = FinanceColors(
    gain: Color(0xFF4ADE80),
    loss: Color(0xFFF87171),
    gainContainer: Color(0xFF12351F),
    lossContainer: Color(0xFF3B1517),
  );

  final Color gain;
  final Color loss;
  final Color gainContainer;
  final Color lossContainer;

  static FinanceColors of(BuildContext context) =>
      Theme.of(context).extension<FinanceColors>()!;

  /// [gain] for zero and up, [loss] below zero.
  Color forValue(num value) => value < 0 ? loss : gain;

  @override
  FinanceColors copyWith({
    Color? gain,
    Color? loss,
    Color? gainContainer,
    Color? lossContainer,
  }) {
    return FinanceColors(
      gain: gain ?? this.gain,
      loss: loss ?? this.loss,
      gainContainer: gainContainer ?? this.gainContainer,
      lossContainer: lossContainer ?? this.lossContainer,
    );
  }

  @override
  FinanceColors lerp(FinanceColors? other, double t) {
    if (other == null) return this;
    return FinanceColors(
      gain: Color.lerp(gain, other.gain, t)!,
      loss: Color.lerp(loss, other.loss, t)!,
      gainContainer: Color.lerp(gainContainer, other.gainContainer, t)!,
      lossContainer: Color.lerp(lossContainer, other.lossContainer, t)!,
    );
  }
}

ColorScheme _colorScheme(Brightness brightness) {
  final base = ColorScheme.fromSeed(
    seedColor: AppPalette.indigo,
    brightness: brightness,
  );
  if (brightness == Brightness.light) {
    return base.copyWith(
      primary: AppPalette.indigo,
      onPrimary: const Color(0xFFFFFFFF),
      primaryContainer: const Color(0xFFE0E7FF),
      onPrimaryContainer: const Color(0xFF312E81),
      tertiary: AppPalette.amber,
      onTertiary: const Color(0xFFFFFFFF),
      tertiaryContainer: const Color(0xFFFEF3C7),
      onTertiaryContainer: const Color(0xFF92400E),
      surface: const Color(0xFFF7F7FC),
      onSurface: const Color(0xFF16152B),
      onSurfaceVariant: const Color(0xFF55546B),
      outline: const Color(0xFFC9C8E3),
      outlineVariant: const Color(0xFFDCDBF0),
      surfaceContainerLowest: const Color(0xFFFFFFFF),
      surfaceContainerLow: const Color(0xFFFFFFFF),
      surfaceContainer: const Color(0xFFF0F0FA),
      surfaceContainerHigh: const Color(0xFFEAEAF6),
      surfaceContainerHighest: const Color(0xFFE3E3F2),
    );
  }
  return base.copyWith(
    primary: const Color(0xFFA5B4FC),
    onPrimary: const Color(0xFF1E1B4B),
    primaryContainer: const Color(0xFF3730A3),
    onPrimaryContainer: const Color(0xFFE0E7FF),
    tertiary: const Color(0xFFFBBF24),
    onTertiary: const Color(0xFF412402),
    tertiaryContainer: const Color(0xFF4A3410),
    onTertiaryContainer: const Color(0xFFFCD34D),
    surface: const Color(0xFF13132A),
    onSurface: const Color(0xFFECEBFA),
    onSurfaceVariant: const Color(0xFFABAACB),
    outline: const Color(0xFF4A4A6A),
    outlineVariant: const Color(0xFF2A2A48),
    surfaceContainerLowest: const Color(0xFF0E0E22),
    surfaceContainerLow: const Color(0xFF1A1A35),
    surfaceContainer: const Color(0xFF1F1F3B),
    surfaceContainerHigh: const Color(0xFF262645),
    surfaceContainerHighest: const Color(0xFF2E2E50),
  );
}

/// The app's theme for one brightness: the indigo and amber palette, cards
/// with a hairline border and outlined form fields.
ThemeData buildAppTheme(Brightness brightness) {
  final scheme = _colorScheme(brightness);
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    extensions: [
      brightness == Brightness.light ? FinanceColors.light : FinanceColors.dark,
    ],
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
    ),
  );
}
