import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevinde/core/api/api_exception.dart';
import 'package:sevinde/core/auth/token_store.dart';
import 'package:sevinde/features/account/presentation/blocked_users_screen.dart';
import 'package:sevinde/features/chat/presentation/conversation_screen.dart';

import 'support/fake_api.dart';
import 'support/fixtures.dart';

Map<String, Object> me() => {'auth_user': jsonEncode(userJson(1, 'Andrei Pop', private: true))};
final _tokens = MemoryTokenStore(const AuthTokens(accessToken: 'a', refreshToken: 'r'));

Future<void> flush(WidgetTester tester, [int n = 5]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 31));
}

void main() {
  testWidgets('Utilizatori blocați: listă, Deblochează (confirmare + toast), stare goală', (tester) async {
    await setPhoneSize(tester);
    final blocked = <Map<String, dynamic>>[userJson(4, 'Mihai Dobre'), userJson(6, 'Elena Ionescu')];
    final api = FakeApiClient(
      tokens: _tokens,
      handler: (m, p, b) async {
        if (p == '/users/me/blocks') return {'items': blocked};
        final del = RegExp(r'^/users/(\d+)/block$').firstMatch(p);
        if (del != null && m == 'DELETE') {
          blocked.removeWhere((u) => u['id'] == int.parse(del.group(1)!));
          return <String, dynamic>{};
        }
        return fakeBackend(m, p, b);
      },
    );
    await pumpApp(tester, const BlockedUsersScreen(), api: api, tokens: _tokens, prefs: me());
    await flush(tester);
    expect(find.text('Utilizatori blocați'), findsOneWidget);
    expect(find.text('Mihai Dobre'), findsOneWidget);
    expect(find.text('Elena Ionescu'), findsOneWidget);
    expect(find.text('Deblochează'), findsNWidgets(2));

    await tester.tap(find.descendant(of: find.byKey(const ValueKey('blocked-4')), matching: find.text('Deblochează')));
    await flush(tester, 3);
    expect(find.text('Deblochezi utilizatorul?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Deblochează'));
    await flush(tester);
    expect(api.calls.where((c) => c.method == 'DELETE' && c.path == '/users/4/block'), hasLength(1));
    expect(find.text('L-ai deblocat pe Mihai Dobre.'), findsOneWidget);
    expect(find.text('Mihai Dobre'), findsNothing);
    expect(find.text('Elena Ionescu'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));

    await tester.tap(find.text('Deblochează'));
    await flush(tester, 3);
    await tester.tap(find.widgetWithText(TextButton, 'Deblochează'));
    await flush(tester);
    expect(find.text('Niciun utilizator blocat'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await unmount(tester);
  });

  testWidgets('Conversație: Blochează din meniu → banner; eroare `blocked` → toast + banner', (tester) async {
    await setPhoneSize(tester);
    var isBlocked = false;
    final api = FakeApiClient(
      tokens: _tokens,
      handler: (m, p, b) async {
        if (p == '/conversations/1') return conversationJson(1)..['is_blocked'] = isBlocked;
        if (p == '/users/2/block' && m == 'POST') {
          isBlocked = true;
          return <String, dynamic>{};
        }
        if (p == '/users/2/block' && m == 'DELETE') {
          isBlocked = false;
          return <String, dynamic>{};
        }
        return fakeBackend(m, p, b);
      },
    );
    await pumpApp(tester, const ConversationScreen(id: 1), api: api, tokens: _tokens, prefs: me());
    await flush(tester);
    expect(find.text('Scrie un mesaj'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Mai multe opțiuni'));
    await flush(tester, 4);
    await tester.tap(find.text('Blochează utilizatorul'));
    await flush(tester, 4);
    expect(find.text('Blochezi utilizatorul?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Blochează'));
    await flush(tester);
    expect(api.calls.where((c) => c.method == 'POST' && c.path == '/users/2/block'), hasLength(1));
    expect(find.text('L-ai blocat pe Radu Pop.'), findsOneWidget);
    expect(find.byKey(const Key('blocked-banner')), findsOneWidget);
    expect(find.text('Ai blocat acest utilizator'), findsOneWidget);
    expect(find.text('Scrie un mesaj'), findsNothing);
    await tester.pump(const Duration(seconds: 3));

    // Deblochează din banner.
    await tester.tap(find.descendant(of: find.byKey(const Key('blocked-banner')), matching: find.text('Deblochează')));
    await flush(tester, 3);
    await tester.tap(find.widgetWithText(TextButton, 'Deblochează'));
    await flush(tester);
    expect(find.byKey(const Key('blocked-banner')), findsNothing);
    expect(find.text('Scrie un mesaj'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await unmount(tester);
  });

  testWidgets('Conversație blocată de celălalt: banner „Nu poți contacta…”; 403 blocked la trimitere → toast', (tester) async {
    await setPhoneSize(tester);
    var byOther = false;
    final api = FakeApiClient(
      tokens: _tokens,
      handler: (m, p, b) async {
        if (p == '/conversations/1') return conversationJson(1)..['blocked_by_other'] = byOther;
        if (p == '/conversations/1/messages' && m == 'POST') {
          byOther = true;
          throw const ApiException(code: 'blocked', message: 'Nu poți contacta acest utilizator', statusCode: 403);
        }
        return fakeBackend(m, p, b);
      },
    );
    await pumpApp(tester, const ConversationScreen(id: 1), api: api, tokens: _tokens, prefs: me());
    await flush(tester);
    await tester.enterText(find.byType(TextField), 'Mai este disponibil?');
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Trimite'));
    await flush(tester, 3);
    expect(find.text('Nu poți contacta acest utilizator'), findsNWidgets(2)); // toast + banner
    expect(find.byKey(const Key('blocked-banner')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('blocked-banner')), matching: find.text('Deblochează')), findsNothing);
    await tester.pump(const Duration(seconds: 3));
    await unmount(tester);
  });
}
