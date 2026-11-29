import 'package:flutter_test/flutter_test.dart';
import 'package:just_utilities/src/ui/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('both themes use the palette and carry the finance colors', () {
    final light = buildAppTheme(Brightness.light);
    final dark = buildAppTheme(Brightness.dark);

    expect(light.colorScheme.primary, AppPalette.indigo);
    expect(light.colorScheme.tertiary, AppPalette.amber);
    expect(light.extension<FinanceColors>(), FinanceColors.light);
    expect(dark.colorScheme.brightness, Brightness.dark);
    expect(dark.extension<FinanceColors>(), FinanceColors.dark);
  });

  test('zero counts as a gain, anything below as a loss', () {
    const colors = FinanceColors.light;

    expect(colors.forValue(0), colors.gain);
    expect(colors.forValue(12.5), colors.gain);
    expect(colors.forValue(-0.01), colors.loss);
  });
}
