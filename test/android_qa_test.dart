import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sevinde/app/shell.dart';
import 'package:sevinde/app/theme.dart';
import 'package:sevinde/app/tokens.dart';
import 'package:sevinde/core/api/asset_url.dart';
import 'package:sevinde/core/auth/token_store.dart';
import 'package:sevinde/core/providers/core_providers.dart';
import 'package:sevinde/features/publish/presentation/publish_screen.dart';
import 'package:sevinde/features/search/data/search_filters.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_smoke_test.dart' show loggedInPrefs, unmount;
import 'support/fake_api.dart';
import 'support/fixtures.dart';

/// Aplicație minimă cu router; întoarce routerul.
Future<GoRouter> pumpRouter(WidgetTester tester, GoRouter router) async {
  await setPhoneSize(tester);
  useGoogleFonts = false;
  SharedPreferences.setMockInitialValues(loggedInPrefs());
  final sp = await SharedPreferences.getInstance();
  final tokens = MemoryTokenStore(const AuthTokens(accessToken: 'a', refreshToken: 'r'));
  final api = FakeApiClient(tokens: tokens, handler: fakeBackend);
  final container = ProviderContainer(
    overrides: [
      sharedPrefsProvider.overrideWithValue(sp),
      tokenStoreProvider.overrideWithValue(tokens),
      apiClientProvider.overrideWithValue(api),
    ],
    retry: (_, _) => null,
  );
  addTearDown(container.dispose);
  addTearDown(router.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(theme: buildTheme(AppTokens.light), routerConfig: router),
  ));
  await settle(tester);
  return router;
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Back hardware / gest pe Android.
Future<bool> systemBack(WidgetTester tester) async {
  final handled = await tester.binding.handlePopRoute();
  await settle(tester);
  return handled;
}

GoRouter publishRouter() => GoRouter(initialLocation: '/home', routes: [
      GoRoute(path: '/home', builder: (_, _) => const Scaffold(body: Text('acasă'))),
      GoRoute(path: '/publish', builder: (_, _) => const PublishScreen()),
    ]);

void main() {
  group('rewriteAssetUrl', () {
    test('rescrie localhost la host-ul API-ului (emulator Android)', () {
      expect(
        rewriteAssetUrl('http://localhost:8080/uploads/a.jpg?v=2', 'http://10.0.2.2:8080'),
        'http://10.0.2.2:8080/uploads/a.jpg?v=2',
      );
      expect(rewriteAssetUrl('http://127.0.0.1:8080/u/b.png', 'http://192.168.1.5:9000'), 'http://192.168.1.5:9000/u/b.png');
      expect(rewriteAssetUrl('http://localhost/u/c.png', 'https://api.sevinde.ro'), 'https://api.sevinde.ro/u/c.png');
    });

    test('lasă neschimbate URL-urile care nu sunt pe loopback sau au deja host-ul API', () {
      expect(rewriteAssetUrl('https://cdn.sevinde.ro/a.jpg', 'http://10.0.2.2:8080'), 'https://cdn.sevinde.ro/a.jpg');
      expect(rewriteAssetUrl('http://localhost:8080/a.jpg', 'http://localhost:8080'), 'http://localhost:8080/a.jpg');
      expect(rewriteAssetUrl('/uploads/a.jpg', 'http://10.0.2.2:8080'), '/uploads/a.jpg');
      expect(rewriteAssetUrl('', 'http://10.0.2.2:8080'), '');
    });
  });

  group('resultsSummary', () {
    test('„de” intră și el la majuscule, cu diacritice', () {
      const f = SearchFilters(city: 'Cluj-Napoca', lat: 46.77, lng: 23.6, radiusKm: 5);
      expect(resultsSummary(21, f), '21 DE REZULTATE · CLUJ-NAPOCA, 5 KM');
      expect(resultsSummary(1, f), '1 REZULTAT · CLUJ-NAPOCA, 5 KM');
      expect(resultsSummary(7, const SearchFilters()), '7 REZULTATE · TOATĂ ȚARA');
      expect(resultsSummary(20, const SearchFilters(city: 'Brașov')), '20 DE REZULTATE · BRAȘOV');
      expect(resultsSummary(21, f), isNot(contains(' de ')));
    });
  });

  group('photoAccessError', () {
    test('mesaje în română, cu acces la Setări pentru permisiuni refuzate', () {
      final cam = photoAccessError(PlatformException(code: 'camera_access_denied', message: 'The user did not allow camera access.'));
      expect(cam.message, 'Accesul la cameră a fost refuzat. Poți permite accesul din Setări.');
      expect(cam.settings, isTrue);
      final photos = photoAccessError(PlatformException(code: 'photo_access_denied'));
      expect(photos.message, startsWith('Accesul la fotografii a fost refuzat'));
      expect(photos.settings, isTrue);
      final other = photoAccessError(PlatformException(code: 'x', message: 'Something in English'));
      expect(other.message, isNot(contains('English')));
      expect(other.settings, isFalse);
    });
  });

  testWidgets('Publică: Back cu ciornă nesalvată cere confirmare', (tester) async {
    final router = await pumpRouter(tester, publishRouter());
    router.push('/publish');
    await settle(tester);
    expect(find.text('Anunț nou'), findsOneWidget);

    await tester.enterText(find.byType(EditableText).first, 'Bicicletă de oraș Pegas');
    await settle(tester);

    await systemBack(tester);
    expect(find.text('Renunți la anunț?'), findsOneWidget);
    expect(find.text('Anunț nou'), findsOneWidget);

    await tester.tap(find.text('Renunță').last);
    await settle(tester);
    expect(find.text('acasă'), findsOneWidget);
    expect(find.text('Anunț nou'), findsNothing);
  });

  testWidgets('Publică: Back cu formular gol închide direct', (tester) async {
    final router = await pumpRouter(tester, publishRouter());
    router.push('/publish');
    await settle(tester);
    await systemBack(tester);
    expect(find.text('Renunți la anunț?'), findsNothing);
    expect(find.text('acasă'), findsOneWidget);
  });

  testWidgets('Categorie: Back din subcategorii revine la rădăcină, apoi închide sheet-ul', (tester) async {
    final router = await pumpRouter(tester, publishRouter());
    router.push('/publish');
    await settle(tester);
    await tester.tap(find.text('Alege categoria'));
    await settle(tester);
    await tester.tap(find.text('Electronice'));
    await settle(tester);
    expect(find.text('Altele din Electronice'), findsOneWidget);

    await systemBack(tester);
    expect(find.text('Altele din Electronice'), findsNothing);
    expect(find.text('Imobiliare'), findsOneWidget);

    await systemBack(tester);
    expect(find.text('Imobiliare'), findsNothing);
    expect(find.text('Anunț nou'), findsOneWidget);
  });

  testWidgets('Shell: Back de pe un tab secundar revine pe Acasă, de pe Acasă iese', (tester) async {
    Widget page(String t) => Scaffold(body: Center(child: Text(t)));
    final router = GoRouter(initialLocation: '/chats', routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell: shell),
        branches: [
          for (final (path, label) in [('/', 'pagina acasă'), ('/favs', 'pagina salvate'), ('/chats', 'pagina mesaje'), ('/account', 'pagina cont')])
            StatefulShellBranch(routes: [GoRoute(path: path, builder: (_, _) => page(label))]),
        ],
      ),
    ]);
    await pumpRouter(tester, router);
    expect(find.text('pagina mesaje'), findsOneWidget);

    expect(await systemBack(tester), isTrue);
    expect(find.text('pagina acasă'), findsOneWidget);
    expect(find.text('pagina mesaje'), findsNothing);

    // De pe Acasă, Back nu mai e consumat → sistemul închide aplicația.
    expect(await systemBack(tester), isFalse);
    await unmount(tester);
  });
}
