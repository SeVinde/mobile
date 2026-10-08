import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/providers/core_providers.dart';
import 'tokens.dart';

/// Dacă `false`, nu se folosește `google_fonts` (ex. în teste, fără rețea).
bool useGoogleFonts = true;

/// Construiește `ThemeData` din tokenuri. Fontul este Geist (+ Geist Mono).
ThemeData buildTheme(AppTokens base) {
  String? family;
  String? mono;
  if (useGoogleFonts) {
    family = GoogleFonts.geist().fontFamily;
    mono = GoogleFonts.geistMono().fontFamily;
  }
  final tk = base.copyWith(fontFamily: family, monoFontFamily: mono);
  final brightness = tk.isDark ? Brightness.dark : Brightness.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: tk.acc,
    brightness: brightness,
  ).copyWith(
    primary: tk.acc,
    onPrimary: tk.accInk,
    surface: tk.surf,
    onSurface: tk.ink,
    error: tk.danger,
    outline: tk.line,
  );
  final baseText = ThemeData(brightness: brightness).textTheme.apply(
        fontFamily: family,
        bodyColor: tk.ink,
        displayColor: tk.ink,
      );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: tk.bg,
    canvasColor: tk.bg,
    fontFamily: family,
    textTheme: baseText,
    dividerColor: tk.line,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: tk.acc,
      selectionColor: tk.soft,
      selectionHandleColor: tk.acc,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: tk.acc),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: tk.surf,
      modalBackgroundColor: tk.surf,
      modalBarrierColor: tk.scrim,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: tk.surf,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: tk.ink,
      contentTextStyle: TextStyle(color: tk.surf, fontSize: 13, fontWeight: FontWeight.w500, fontFamily: family),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    appBarTheme: AppBarTheme(
      systemOverlayStyle: tk.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
    ),
    extensions: [tk],
  );
}

/// Tema selectată (luminoasă / întunecată), persistată în `shared_preferences`.
class ThemeController extends Notifier<ThemeMode> {
  static const _key = 'theme_mode';

  @override
  ThemeMode build() {
    final prefs = ref.watch(sharedPrefsProvider);
    return prefs.getString(_key) == 'dark' ? ThemeMode.dark : ThemeMode.light;
  }

  Future<void> set(ThemeMode mode) async {
    state = mode;
    await ref.read(sharedPrefsProvider).setString(_key, mode == ThemeMode.dark ? 'dark' : 'light');
  }
}

final themeControllerProvider = NotifierProvider<ThemeController, ThemeMode>(ThemeController.new);
