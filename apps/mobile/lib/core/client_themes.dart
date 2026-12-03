import 'package:flutter/material.dart';

/// Client review palettes. Only explicit demo/preview builds expose the picker by default.
enum ClientPalette {
  forest('01 — Forest Green', Color(0xFF185B42), Color(0xFF85B89B), Color(0xFFF2F7F1), Color(0xFF183B2D), false),
  midnight('02 — Midnight Gold', Color(0xFFD6B36A), Color(0xFF252830), Color(0xFF111318), Color(0xFFF5E9D0), true),
  ocean('03 — Ocean Blue', Color(0xFF1765C1), Color(0xFF79BFFF), Color(0xFFF0F6FF), Color(0xFF152D4C), false),
  terracotta('04 — Ivory & Terracotta', Color(0xFFA8462C), Color(0xFFE4A183), Color(0xFFFFF5E8), Color(0xFF503326), false),
  purple('05 — Royal Purple', Color(0xFF7040B7), Color(0xFFBD9CFA), Color(0xFFF7F1FF), Color(0xFF34224C), false),
  graphite('06 — Graphite & Electric Blue', Color(0xFF65B7FF), Color(0xFF353E4B), Color(0xFF141922), Color(0xFFE7F1FF), true),
  emerald('07 — Emerald & Cream', Color(0xFF007D66), Color(0xFF78CFB2), Color(0xFFFAF7ED), Color(0xFF153A32), false),
  rose('08 — Rose & Charcoal', Color(0xFFFF7996), Color(0xFF49313E), Color(0xFF19151C), Color(0xFFFCEAF0), true);

  const ClientPalette(this.label, this.primary, this.accent, this.surface, this.ink, this.dark);
  final String label;
  final Color primary, accent, surface, ink;
  final bool dark;

  Color get onPrimary => dark ? surface : Colors.white;
  Color get onAccent => ink;

  ThemeData get theme {
    final brightness = dark ? Brightness.dark : Brightness.light;
    final scheme = ColorScheme.fromSeed(seedColor: primary, brightness: brightness).copyWith(
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: accent,
      onPrimaryContainer: onAccent,
      surface: surface,
      onSurface: ink,
      secondaryContainer: accent,
      onSecondaryContainer: onAccent,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: surface,
      appBarTheme: AppBarTheme(backgroundColor: surface, foregroundColor: ink),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: accent,
      ),
      cardTheme: CardThemeData(color: Color.alphaBlend(primary.withValues(alpha: 0.055), surface)),
    );
  }
}

Future<ClientPalette?> showClientThemePicker(BuildContext context, ClientPalette current) {
  return showModalBottomSheet<ClientPalette>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: FractionallySizedBox(
        heightFactor: 0.86,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Choose a theme', style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  const Text('Select a palette to preview the entire app.'),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                itemCount: ClientPalette.values.length,
                itemBuilder: (context, index) {
                  final palette = ClientPalette.values[index];
                  return ListTile(
                    key: ValueKey('theme-${palette.name}'),
                    title: Text(palette.label),
                    selected: palette == current,
                    trailing: palette == current ? const Icon(Icons.check_circle) : null,
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Row(
                        children: [palette.primary, palette.accent, palette.surface, palette.ink].map((color) =>
                          Container(
                            width: 30,
                            height: 19,
                            margin: const EdgeInsets.only(right: 5),
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
                            ),
                          ),
                        ).toList(),
                      ),
                    ),
                    onTap: () => Navigator.pop(context, palette),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

 
/// Owner-selected brand colours; historical review palettes remain available for QA.
ThemeData faunexTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final primary = dark ? const Color(0xFFC29AF2) : const Color(0xFF713BA4);
  final secondary = dark ? const Color(0xFFD7B59E) : const Color(0xFF79513C);
  final surface = dark ? const Color(0xFF18131D) : const Color(0xFFF9F5F1);
  final ink = dark ? const Color(0xFFF4E8DC) : const Color(0xFF35243E);
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF713BA4), brightness: brightness).copyWith(
    primary: primary,
    onPrimary: dark ? const Color(0xFF241334) : Colors.white,
    secondary: secondary,
    onSecondary: dark ? const Color(0xFF332017) : Colors.white,
    surface: surface,
    onSurface: ink,
    secondaryContainer: dark ? const Color(0xFF493653) : const Color(0xFFEDE2F7),
    onSecondaryContainer: ink,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: surface,
    appBarTheme: AppBarTheme(backgroundColor: surface, foregroundColor: ink),
    navigationBarTheme: NavigationBarThemeData(backgroundColor: surface, indicatorColor: scheme.secondaryContainer),
  );
}

Future<ThemeMode?> showFaunexAppearance(BuildContext context, ThemeMode current) {
  return showModalBottomSheet<ThemeMode>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Appearance', style: Theme.of(context).textTheme.titleLarge),
          for (final mode in ThemeMode.values)
            ListTile(
              key: ValueKey('appearance-${mode.name}'),
              leading: Icon(mode == ThemeMode.system ? Icons.settings_suggest_outlined : mode == ThemeMode.dark ? Icons.dark_mode_outlined : Icons.light_mode_outlined),
              title: Text(mode == ThemeMode.system ? 'Use device setting' : mode == ThemeMode.dark ? 'Dark mode' : 'Light mode'),
              trailing: mode == current ? const Icon(Icons.check) : null,
              onTap: () => Navigator.pop(context, mode),
            ),
        ],
      ),
    ),
  );
}
