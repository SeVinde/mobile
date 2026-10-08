import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sevinde/app/theme.dart';
import 'package:sevinde/app/tokens.dart';
import 'package:sevinde/core/auth/token_store.dart';
import 'package:sevinde/core/providers/core_providers.dart';
import 'package:sevinde/features/publish/presentation/publish_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_smoke_test.dart' show loggedInPrefs;
import 'support/fake_api.dart';
import 'support/fixtures.dart';

Map<String, dynamic> listingWithPhotos() => listingJson(5, sellerId: 1)
  ..['images'] = [
    {'id': 11, 'url': '', 'sort_order': 0},
    {'id': 12, 'url': '', 'sort_order': 1},
    {'id': 13, 'url': '', 'sort_order': 2},
  ];

Future<FakeApiClient> pumpEdit(WidgetTester tester) async {
  await setPhoneSize(tester);
  useGoogleFonts = false;
  SharedPreferences.setMockInitialValues(loggedInPrefs());
  final sp = await SharedPreferences.getInstance();
  final tokens = MemoryTokenStore(const AuthTokens(accessToken: 'a', refreshToken: 'r'));
  final api = FakeApiClient(
    tokens: tokens,
    handler: (m, p, b) async {
      if (p == '/listings/5' && m == 'GET') return listingWithPhotos();
      if (p == '/listings/5' && m == 'PUT') return listingWithPhotos();
      return fakeBackend(m, p, b);
    },
  );
  final container = ProviderContainer(
    overrides: [
      sharedPrefsProvider.overrideWithValue(sp),
      tokenStoreProvider.overrideWithValue(tokens),
      apiClientProvider.overrideWithValue(api),
    ],
    retry: (_, _) => null,
  );
  addTearDown(container.dispose);
  final router = GoRouter(initialLocation: '/home', routes: [
    GoRoute(path: '/home', builder: (_, _) => const Scaffold(body: Text('acasă'))),
    GoRoute(path: '/publish', builder: (_, _) => const PublishScreen(editId: 5)),
    GoRoute(path: '/listing/:id', builder: (_, s) => Scaffold(body: Text('anunț ${s.pathParameters['id']}'))),
  ]);
  addTearDown(router.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(theme: buildTheme(AppTokens.light), routerConfig: router),
  ));
  router.push('/publish');
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return api;
}

Finder photo(int id) => find.byKey(ValueKey('photo-$id'));

/// Ordinea vizuală a pozelor (stânga → dreapta pe un singur rând).
List<int> visualOrder(WidgetTester tester, List<int> ids) =>
    [...ids]..sort((a, b) => tester.getCenter(photo(a)).dx.compareTo(tester.getCenter(photo(b)).dx));

void main() {
  testWidgets('long-press + drag mută poza pe prima poziție (copertă) și salvează ordinea', (tester) async {
    final api = await pumpEdit(tester);
    expect(find.text('Editează anunțul'), findsOneWidget);
    expect(visualOrder(tester, [11, 12, 13]), [11, 12, 13]);
    expect(find.descendant(of: photo(11), matching: find.text('Copertă')), findsOneWidget);

    final from = tester.getCenter(photo(13));
    final to = tester.getCenter(photo(11));
    final g = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 600)); // long press
    // Poza ridicată: copia (fără „×”) urmărește degetul, locul ei devine placeholder.
    expect(photo(13), findsNothing);
    expect(find.bySemanticsLabel('Elimină fotografia'), findsNWidgets(2));
    await g.moveBy(const Offset(-10, 0));
    await tester.pump();
    final steps = 8;
    for (var i = 1; i <= steps; i++) {
      await g.moveTo(Offset.lerp(from, to, i / steps)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pump(const Duration(milliseconds: 300));

    expect(visualOrder(tester, [11, 12, 13]), [13, 11, 12]);
    expect(find.descendant(of: photo(13), matching: find.text('Copertă')), findsOneWidget);
    expect(find.descendant(of: photo(11), matching: find.text('Copertă')), findsNothing);
    expect(find.text('Fotografia a devenit coperta anunțului.'), findsOneWidget);

    await tester.tap(find.text('Salvează'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final order = api.calls.where((c) => c.method == 'PUT' && c.path == '/listings/5/images/order').toList();
    expect(order, hasLength(1));
    expect(order.single.body, {'image_ids': [13, 11, 12]});
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('meniul pozei: „Setează ca copertă” rămâne disponibil', (tester) async {
    await pumpEdit(tester);
    await tester.tap(photo(12));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Setează ca copertă'), findsOneWidget);
    expect(find.text('Elimină fotografia'), findsOneWidget);
    await tester.tap(find.text('Setează ca copertă'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(visualOrder(tester, [11, 12, 13]), [12, 11, 13]);
    expect(find.descendant(of: photo(12), matching: find.text('Copertă')), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });
}
