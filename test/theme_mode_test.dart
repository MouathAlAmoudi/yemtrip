import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yemtrip/core/theme/app_theme.dart';
import 'package:yemtrip/data/app_state.dart';

void main() {
  test('theme choice is saved and restored after restart', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final first = AppState(prefs: prefs);
    expect(first.themeMode, ThemeMode.system, reason: 'default is System');
    first.setThemeMode(ThemeMode.dark);

    // Simulate an app restart: a new state reading the same storage.
    final restarted = AppState(prefs: await SharedPreferences.getInstance());
    expect(restarted.themeMode, ThemeMode.dark);

    restarted.setThemeMode(ThemeMode.light);
    expect(AppState(prefs: prefs).themeMode, ThemeMode.light);
  });

  test('dark theme uses the brand colors', () {
    final dark = AppTheme.dark;
    expect(dark.brightness, Brightness.dark);
    final p = dark.extension<AppPalette>()!;
    expect(p.primary, const Color(0xFF00A8A8));
    expect(p.black, const Color(0xFFF7FBFC)); // main text = brand white
    expect(AppTheme.light.extension<AppPalette>()!.isDark, isFalse);
  });
}
