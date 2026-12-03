import 'package:anima_app/core/client_themes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('FAUNEX themes have accessible text and brand colours', () {
    double contrast(Color a, Color b) {
      final x = a.computeLuminance(), y = b.computeLuminance();
      return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
    }
    for (final brightness in Brightness.values) {
      final scheme = faunexTheme(brightness).colorScheme;
      expect(scheme.brightness, brightness);
      expect(contrast(scheme.primary, scheme.onPrimary), greaterThanOrEqualTo(4.5));
      expect(contrast(scheme.secondary, scheme.onSecondary), greaterThanOrEqualTo(4.5));
      expect(contrast(scheme.surface, scheme.onSurface), greaterThanOrEqualTo(4.5));
    }
    expect(faunexTheme(Brightness.light).colorScheme.primary, const Color(0xFF713BA4));
    expect(faunexTheme(Brightness.dark).colorScheme.primary, const Color(0xFFC29AF2));
  });
}
