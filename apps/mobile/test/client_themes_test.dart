import 'package:anima_app/core/api_client.dart';
import 'package:anima_app/core/client_themes.dart';
import 'package:anima_app/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('eight distinct palettes have accessible primary and surface text', () {
    expect(ClientPalette.values.length, 8);
    expect(ClientPalette.values.map((p) => p.primary).toSet().length, 8);
    double contrast(Color a, Color b) {
      final x = a.computeLuminance(), y = b.computeLuminance();
      return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
    }
    for (final p in ClientPalette.values) {
      expect(contrast(p.primary, p.onPrimary), greaterThanOrEqualTo(4.5), reason: p.label);
      expect(contrast(p.surface, p.ink), greaterThanOrEqualTo(4.5), reason: p.label);
      expect(contrast(p.accent, p.onAccent), greaterThanOrEqualTo(4.5), reason: p.label);
    }
  });

  testWidgets('switching themes recolors the app and keeps the selected tab', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    final api = ApiClient(
      baseUrl: 'https://api.example.invalid',
      client: MockClient((_) async => http.Response(
        '{"count":0,"next":null,"results":[]}', 200,
        headers: {'content-type': 'application/json'},
      )),
    );
    await tester.pumpWidget(AnimaApp(api: api, enableThemePreview: true));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Market'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-theme-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('theme-midnight')));
    await tester.pumpAndSettle();
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 1);
    expect(Theme.of(tester.element(find.byType(NavigationBar))).colorScheme.primary, ClientPalette.midnight.primary);
    expect(Theme.of(tester.element(find.byType(NavigationBar))).brightness, Brightness.dark);
    await tester.tap(find.byKey(const Key('open-theme-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('theme-ocean')));
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(find.byType(NavigationBar))).colorScheme.primary, ClientPalette.ocean.primary);
    expect(Theme.of(tester.element(find.byType(NavigationBar))).brightness, Brightness.light);
  }, skip: animaDemoMode);
}
