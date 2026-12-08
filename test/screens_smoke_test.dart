import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevinde/core/auth/token_store.dart';
import 'package:sevinde/features/account/presentation/account_screen.dart';
import 'package:sevinde/features/account/presentation/my_listings_screen.dart';
import 'package:sevinde/features/account/presentation/profile_screen.dart';
import 'package:sevinde/features/chat/presentation/chats_screen.dart';
import 'package:sevinde/features/chat/presentation/conversation_screen.dart';
import 'package:sevinde/features/favorites/presentation/favorites_screen.dart';
import 'package:sevinde/features/home/presentation/home_screen.dart';
import 'package:sevinde/features/notifications/presentation/notifications_screen.dart';
import 'package:sevinde/features/publish/presentation/publish_screen.dart';
import 'package:sevinde/features/search/presentation/results_screen.dart';
import 'package:sevinde/features/seller/presentation/seller_screen.dart';

import 'support/fake_api.dart';
import 'support/fixtures.dart';

/// Utilizator autentificat (profil în prefs + tokenuri în memorie).
Map<String, Object> loggedInPrefs() => {'auth_user': jsonEncode(userJson(1, 'Andrei Pop', private: true))};

Future<void> render(WidgetTester tester, Widget screen, {bool loggedIn = true, bool dark = false}) async {
  await setPhoneSize(tester);
  final tokens = MemoryTokenStore(loggedIn ? const AuthTokens(accessToken: 'a', refreshToken: 'r') : null);
  final api = FakeApiClient(tokens: tokens, handler: fakeBackend);
  await pumpApp(tester, screen, api: api, tokens: tokens, dark: dark, prefs: loggedIn ? loggedInPrefs() : const {});
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 31));
}

void main() {
  for (final dark in [false, true]) {
    final mode = dark ? 'întunecat' : 'luminos';

    testWidgets('Acasă ($mode)', (tester) async {
      await render(tester, const HomeScreen(), dark: dark);
      expect(find.text('sevinde'), findsOneWidget);
      expect(find.text('s'), findsOneWidget);
      expect(find.text('Caută în 48 210 anunțuri'), findsOneWidget);
      expect(find.text('Cluj-Napoca · 5 km'), findsOneWidget);
      expect(find.text('Electronice'), findsOneWidget);
      expect(find.text('Căutări salvate'), findsOneWidget);
      expect(find.text('3 noi'), findsOneWidget);
      expect(find.text('Aproape de tine'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('Rezultate – listă și grilă ($mode)', (tester) async {
      await render(tester, const ResultsScreen(), dark: dark);
      expect(find.textContaining('48 210 REZULTATE'), findsOneWidget);
      expect(find.text('Cele mai noi'), findsOneWidget);
      expect(find.text('Sub 1 500 lei'), findsOneWidget);
      expect(find.text('850 lei'), findsOneWidget);
      await tester.tap(find.text('Cele mai noi'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Preț crescător'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Grilă'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('Salvate ($mode)', (tester) async {
      await render(tester, const FavoritesScreen(), dark: dark);
      expect(find.text('Anunțuri (2)'), findsOneWidget);
      expect(find.text('Preț redus cu 500 lei'), findsOneWidget);
      await tester.tap(find.text('Căutări (2)'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Notificări: imediat'), findsOneWidget);
      expect(find.text('Notificări oprite'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('Mesaje ($mode)', (tester) async {
      await render(tester, const ChatsScreen(), dark: dark);
      expect(find.text('Cumpăr (1)'), findsOneWidget);
      expect(find.text('Vând (1)'), findsOneWidget);
      expect(find.text('Radu Pop'), findsOneWidget);
      expect(find.text('Contraofertă'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('Conversație cu oferte ($mode)', (tester) async {
      await render(tester, const ConversationScreen(id: 1), dark: dark);
      expect(find.text('Contraofertă primită'), findsOneWidget);
      expect(find.text('OFERTA TA'), findsOneWidget);
      expect(find.text('CONTRAOFERTĂ VÂNZĂTOR'), findsOneWidget);
      expect(find.text('Înlocuită de o contraofertă'), findsOneWidget);
      expect(find.text('Acceptă'), findsOneWidget);
      expect(find.text('Refuză'), findsOneWidget);
      expect(find.text('AZI'), findsOneWidget);
      expect(find.text('IERI'), findsOneWidget);
      expect(find.text('Conversație începută'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('Cont ($mode)', (tester) async {
      await render(tester, const AccountScreen(), dark: dark);
      expect(find.text('Cont'), findsOneWidget);
      expect(find.text('Andrei Pop'), findsOneWidget);
      expect(find.text('1,2k'), findsOneWidget);
      expect(find.text('ANUNȚURI'), findsOneWidget);
      expect(find.text('Luminoasă'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Deconectare'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('Deconectare'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Bazat pe SeVinde'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('github.com/SeVinde'), findsOneWidget);
      expect(find.text('Cod sursă (AGPL-3.0)'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('Profil vânzător ($mode)', (tester) async {
      await render(tester, const SellerScreen(id: 2), dark: dark);
      expect(find.text('Profil vânzător'), findsOneWidget);
      expect(find.text('★ 4,9'), findsOneWidget);
      expect(find.text('Evaluări recente'), findsOneWidget);
      expect(find.textContaining('Mihai D.'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('Publică ($mode)', (tester) async {
      await render(tester, const PublishScreen(), dark: dark);
      expect(find.text('Anunț nou'), findsOneWidget);
      expect(find.text('Salvează ciorna'), findsOneWidget);
      expect(find.text('Adaugă'), findsOneWidget);
      expect(find.text('0 / 10'), findsOneWidget);
      expect(find.textContaining('% completat'), findsOneWidget);
      // Validare locală la „Publică” fără date.
      await tester.tap(find.text('Publică'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Titlul trebuie să aibă minim 16 caractere'), findsWidgets);
      await unmount(tester);
    });

    testWidgets('Anunțurile mele, Notificări, Date personale ($mode)', (tester) async {
      await render(tester, const MyListingsScreen(), dark: dark);
      expect(find.text('Toate (3)'), findsOneWidget);
      expect(find.text('Ciornă'), findsOneWidget);
      await unmount(tester);

      await render(tester, const NotificationsScreen(), dark: dark);
      expect(find.text('Ofertă nouă · 1 900 lei'), findsOneWidget);
      await unmount(tester);

      await render(tester, const ProfileScreen(), dark: dark);
      expect(find.text('Schimbă parola'), findsWidgets);
      await unmount(tester);
    });
  }
}
