import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ite152_mobile/core/app_theme.dart';

const double contrastThreshold = 3.0;

void main() {
  testWidgets('AppTheme.line constant updated to high-contrast gray',
      (WidgetTester tester) async {
    // Verify the constant change - compare Color objects directly
    // to avoid using the deprecated .value getter
    expect(AppTheme.line, equals(const Color(0xFF828282)));

    // Use Flutter's built-in luminance computation
    final newColor = Color(0xFF828282);
    final oldColor = Color(0xFFD8D8DB);
    final white = Colors.white;

    final newLuma = newColor.computeLuminance();
    final oldLuma = oldColor.computeLuminance();
    final whiteLuma = white.computeLuminance(); // 1.0

    // Contrast ratio (light/dark): (L1+0.05)/(L2+0.05)
    final newContrast = (whiteLuma + 0.05) / (newLuma + 0.05);
    final oldContrast = (whiteLuma + 0.05) / (oldLuma + 0.05);

    print('New border contrast on white: $newContrast');
    print('Old border contrast on white: $oldContrast');

    expect(newContrast, greaterThanOrEqualTo(contrastThreshold));
    expect(oldContrast, lessThan(contrastThreshold));
  });
}
