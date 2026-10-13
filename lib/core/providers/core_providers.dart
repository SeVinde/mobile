import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/config.dart';
import '../api/api_client.dart';
import '../auth/token_store.dart';

/// Instanța `SharedPreferences`, încărcată în `main()` și injectată prin override.
final sharedPrefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPrefsProvider trebuie suprascris în ProviderScope'),
);

/// Stocarea tokenurilor (secure storage în producție).
final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());

/// Clientul API unic al aplicației.
final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(baseUrl: apiRoot, tokens: ref.watch(tokenStoreProvider)),
);
