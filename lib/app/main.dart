import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/providers/core_providers.dart';
import 'app.dart';
import 'licenses.dart';

/// Pornește aplicația: încarcă preferințele, apoi montează `ProviderScope`.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerAppLicense();
  await initializeDateFormatting('ro');
  final prefs = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
      // Erorile se afișează imediat cu „Reîncearcă”, fără retry automat.
      retry: (_, _) => null,
      child: const SeVindeApp(),
    ),
  );
}
