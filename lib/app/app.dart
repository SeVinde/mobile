import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';
import 'theme.dart';
import 'tokens.dart';

ThemeData? _light;
ThemeData? _dark;

/// Rădăcina aplicației SeVinde.
class SeVindeApp extends ConsumerWidget {
  const SeVindeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final mode = ref.watch(themeControllerProvider);
    return MaterialApp.router(
      title: 'SeVinde',
      debugShowCheckedModeBanner: false,
      theme: _light ??= buildTheme(AppTokens.light),
      darkTheme: _dark ??= buildTheme(AppTokens.dark),
      themeMode: mode,
      routerConfig: router,
      locale: const Locale('ro', 'RO'),
      supportedLocales: const [Locale('ro', 'RO'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    );
  }
}
