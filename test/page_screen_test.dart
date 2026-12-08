import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sevinde/app/theme.dart';
import 'package:sevinde/app/tokens.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:sevinde/core/api/api_exception.dart';
import 'package:sevinde/core/auth/token_store.dart';
import 'package:sevinde/features/account/presentation/account_screen.dart';
import 'package:sevinde/core/providers/core_providers.dart';
import 'package:sevinde/features/pages/presentation/legal_consent_text.dart';
import 'package:sevinde/features/pages/presentation/page_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_api.dart';
import 'support/fixtures.dart';

const _terms = '''# Termeni și condiții

Bine ai venit pe **SeVinde**.

## 1. Contul

- Un singur cont per persoană
- Date reale

Vezi și [Politica de confidențialitate](privacy).
''';

Map<String, dynamic> termsJson() => {
      'slug': 'terms',
      'title': 'Termeni și condiții',
      'body': _terms,
      'updated_at': '2026-09-30T10:00:00Z',
    };

Map<String, dynamic> privacyJson() => {
      'slug': 'privacy',
      'title': 'Politica de confidențialitate',
      'body': 'Datele tale sunt în siguranță.',
      'updated_at': '2026-09-30T10:00:00Z',
    };

Future<dynamic> pagesHandler(String method, String path, Object? body) async => switch (path) {
      '/pages/terms' => termsJson(),
      '/pages/privacy' => privacyJson(),
      _ => throw const ApiException(code: 'not_found', message: 'Pagina nu există.', statusCode: 404),
    };

/// Montează un GoRouter minimal (pentru linkuri interne).
Future<GoRouter> pumpRouter(WidgetTester tester, FakeApiClient api, {required Widget home, bool dark = false}) async {
  useGoogleFonts = false;
  SharedPreferences.setMockInitialValues({});
  final sp = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sharedPrefsProvider.overrideWithValue(sp),
      tokenStoreProvider.overrideWithValue(api.tokens),
      apiClientProvider.overrideWithValue(api),
    ],
    retry: (_, _) => null,
  );
  addTearDown(container.dispose);
  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, _) => Scaffold(body: Center(child: home))),
    GoRoute(path: '/pages/:slug', builder: (_, s) => PageScreen(slug: s.pathParameters['slug']!)),
  ]);
  addTearDown(router.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(theme: buildTheme(dark ? AppTokens.dark : AppTokens.light), routerConfig: router),
  ));
  return router;
}

void main() {
  test('stripLeadingTitle scoate doar titlul identic cu antetul', () {
    expect(stripLeadingTitle('# Ajutor\n\nText', 'Ajutor'), 'Text');
    expect(stripLeadingTitle('# Altceva\n\nText', 'Ajutor'), '# Altceva\n\nText');
    expect(stripLeadingTitle('Text simplu', 'Ajutor'), 'Text simplu');
  });

  for (final dark in [false, true]) {
    testWidgets('randează markdown-ul paginii (${dark ? 'dark' : 'light'})', (tester) async {
      await setPhoneSize(tester);
      final api = FakeApiClient(handler: pagesHandler);
      await pumpApp(tester, const PageScreen(slug: 'terms'), api: api, dark: dark);

      // Loading cu titlul de rezervă.
      expect(find.byKey(const Key('page-loading')), findsOneWidget);
      expect(find.text('Termeni și condiții'), findsOneWidget);
      await tester.pumpAndSettle();

      expect(api.calls.single.path, '/pages/terms');
      // Titlul din antet nu e dublat de `# Termeni și condiții` din corp.
      expect(find.text('Termeni și condiții'), findsOneWidget);
      expect(find.text('1. Contul'), findsOneWidget);
      expect(find.textContaining('Un singur cont per persoană', findRichText: true), findsOneWidget);
      expect(find.textContaining('SeVinde', findRichText: true), findsWidgets);
      expect(find.text('Ultima actualizare: 30 septembrie 2026'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('eroare → „Reîncearcă” reîncarcă pagina', (tester) async {
    await setPhoneSize(tester);
    var fail = true;
    final api = FakeApiClient(handler: (m, p, b) async {
      if (fail) throw ApiException.network;
      return pagesHandler(m, p, b);
    });
    await pumpApp(tester, const PageScreen(slug: 'terms'), api: api);
    await tester.pumpAndSettle();

    expect(find.text('Nu am putut încărca datele'), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Reîncearcă'));
    await tester.pumpAndSettle();

    expect(find.text('1. Contul'), findsOneWidget);
    expect(api.calls.length, 2);
  });

  testWidgets('link intern din markdown deschide altă pagină; cache în memorie', (tester) async {
    await setPhoneSize(tester);
    final api = FakeApiClient(handler: pagesHandler);
    final router = await pumpRouter(tester, api, home: const SizedBox());
    router.push('/pages/terms');
    await tester.pumpAndSettle();

    await tester.tapOnText(find.textRange.ofSubstring('Politica de confidențialitate'));
    await tester.pumpAndSettle();
    expect(find.text('Datele tale sunt în siguranță.'), findsOneWidget);
    expect(router.state.uri.path, '/pages/privacy');

    // Înapoi și din nou pe Termeni: fără cerere nouă (cache).
    router.pop();
    await tester.pumpAndSettle();
    router.pop();
    await tester.pumpAndSettle();
    router.push('/pages/terms');
    await tester.pumpAndSettle();
    expect(find.text('1. Contul'), findsOneWidget);
    expect(api.calls.map((c) => c.path).toList(), ['/pages/terms', '/pages/privacy']);
  });

  testWidgets('textul de acord de la Înregistrare duce la Termeni și Confidențialitate', (tester) async {
    await setPhoneSize(tester);
    final api = FakeApiClient(handler: pagesHandler);
    final router = await pumpRouter(tester, api, home: const LegalConsentText());

    expect(find.textContaining('Creând un cont ești de acord cu', findRichText: true), findsOneWidget);
    await tester.tapOnText(find.textRange.ofSubstring('Termenii și condițiile'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/pages/terms');

    router.pop();
    await tester.pumpAndSettle();
    await tester.tapOnText(find.textRange.ofSubstring('Politica de confidențialitate'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/pages/privacy');
    expect(find.text('Datele tale sunt în siguranță.'), findsOneWidget);
  });

  testWidgets('Cont: secțiunea DESPRE cu paginile legale și versiunea', (tester) async {
    await setPhoneSize(tester);
    PackageInfo.setMockInitialValues(
        appName: 'SeVinde', packageName: 'ro.sevinde.sevinde', version: '1.0.0', buildNumber: '1', buildSignature: '');
    final tokens = MemoryTokenStore(const AuthTokens(accessToken: 'a', refreshToken: 'r'));
    final api = FakeApiClient(tokens: tokens, handler: fakeBackend);
    await pumpApp(tester, const AccountScreen(),
        api: api, tokens: tokens, prefs: {'auth_user': jsonEncode(userJson(1, 'Andrei Pop', private: true))});
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('Versiune'), 200, scrollable: list);
    expect(find.text('Ajutor'), findsOneWidget);
    expect(find.text('DESPRE'), findsOneWidget);
    expect(find.text('Termeni și condiții'), findsOneWidget);
    expect(find.text('Politica de confidențialitate'), findsOneWidget);
    expect(find.text('Despre SeVinde'), findsOneWidget);
    expect(find.text('1.0.0 (1)'), findsOneWidget);
    // Atribuirea cerută de NOTICE (AGPL-3.0, secțiunea 7(b)) + codul sursă.
    expect(find.text('Bazat pe SeVinde'), findsOneWidget);
    expect(find.byKey(const Key('attribution-link')), findsOneWidget);
    expect(find.text('Cod sursă (AGPL-3.0)'), findsOneWidget);
    expect(find.text('SeVinde/mobile'), findsOneWidget);
    expect(find.text('Licențe'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 31));
  });
}
