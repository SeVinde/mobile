import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevinde/core/api/api_exception.dart';
import 'package:sevinde/core/auth/auth_controller.dart';
import 'package:sevinde/core/auth/token_store.dart';
import 'package:sevinde/features/account/presentation/account_screen.dart';
import 'package:sevinde/features/auth/presentation/verify_email_screen.dart';

import 'support/fake_api.dart';
import 'support/fixtures.dart';

Map<String, dynamic> unverified() => userJson(1, 'Andrei Pop', private: true)..['email_verified'] = false;
Map<String, dynamic> verified() => userJson(1, 'Andrei Pop', private: true)..['email_verified'] = true;

Future<void> flush(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  testWidgets('cod greșit → eroare pe câmp; cod corect → user actualizat din /auth/me', (tester) async {
    await setPhoneSize(tester);
    final tokens = MemoryTokenStore(const AuthTokens(accessToken: 'a', refreshToken: 'r'));
    var meVerified = false;
    final api = FakeApiClient(
      tokens: tokens,
      handler: (m, p, b) async {
        if (p == '/auth/verify-email') {
          if ((b as Map)['code'] != '123456') {
            throw const ApiException(code: 'validation_error', message: 'Date invalide.', statusCode: 422, fields: {'code': 'Codul nu este corect'});
          }
          meVerified = true;
          return {'email_verified': true, 'user': verified()};
        }
        if (p == '/auth/me') return meVerified ? verified() : unverified();
        return <String, dynamic>{};
      },
    );
    var done = 0;
    final container = await pumpApp(
      tester,
      VerifyEmailScreen(onDone: () => done++),
      api: api,
      tokens: tokens,
      prefs: {'auth_user': jsonEncode(unverified())},
    );
    await flush(tester);
    expect(find.text('Verifică e-mailul'), findsOneWidget);
    expect(find.textContaining('ioana@sevinde.ro'), findsOneWidget);
    expect(find.text('Retrimite codul în 60s'), findsOneWidget);

    // Auto-avans: cifrele apar în căsuțe una câte una.
    await tester.enterText(find.byKey(const Key('verify-code')), '12');
    await tester.pump();
    expect(find.descendant(of: find.byKey(const ValueKey('verify-box-0')), matching: find.text('1')), findsNothing);
    expect(find.byKey(const ValueKey('verify-box-0')), findsOneWidget);
    expect((tester.widget<Text>(find.byKey(const ValueKey('verify-box-0')))).data, '1');
    expect((tester.widget<Text>(find.byKey(const ValueKey('verify-box-1')))).data, '2');
    expect((tester.widget<Text>(find.byKey(const ValueKey('verify-box-2')))).data, '');

    // A 6-a cifră trimite automat.
    await tester.enterText(find.byKey(const Key('verify-code')), '111111');
    await flush(tester);
    expect(api.calls.where((c) => c.path == '/auth/verify-email'), hasLength(1));
    expect(find.text('Codul nu este corect'), findsOneWidget);
    expect(done, 0);

    await tester.enterText(find.byKey(const Key('verify-code')), '123456');
    await flush(tester);
    expect(api.calls.last.path, '/auth/me');
    expect(api.calls.where((c) => c.path == '/auth/verify-email').last.body, {'code': '123456'});
    expect(container.read(authControllerProvider).user?.emailVerified, isTrue);
    expect(done, 1);
    expect(find.text('E-mailul a fost verificat.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('„Retrimite codul” după countdown; 429 → toast; „Mai târziu” sare peste', (tester) async {
    await setPhoneSize(tester);
    final tokens = MemoryTokenStore(const AuthTokens(accessToken: 'a', refreshToken: 'r'));
    var resends = 0;
    final api = FakeApiClient(
      tokens: tokens,
      handler: (m, p, b) async {
        if (p == '/auth/resend-verification') {
          resends++;
          if (resends > 1) throw const ApiException(code: 'rate_limited', message: 'Prea multe încercări. Mai încearcă peste un minut.', statusCode: 429);
          return <String, dynamic>{};
        }
        if (p == '/auth/me') return unverified();
        return <String, dynamic>{};
      },
    );
    var done = 0;
    await pumpApp(tester, VerifyEmailScreen(onDone: () => done++), api: api, tokens: tokens, prefs: {'auth_user': jsonEncode(unverified())});
    await flush(tester);

    await tester.tap(find.byKey(const Key('verify-resend')));
    await tester.pump();
    expect(resends, 0); // încă în countdown

    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('Retrimite codul'), findsOneWidget);
    await tester.tap(find.byKey(const Key('verify-resend')));
    await flush(tester);
    expect(resends, 1);
    expect(find.text('Ți-am trimis un cod nou.'), findsOneWidget);
    expect(find.text('Retrimite codul în 60s'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));

    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.tap(find.byKey(const Key('verify-resend')));
    await flush(tester);
    expect(resends, 2);
    expect(find.text('Prea multe încercări. Mai încearcă peste un minut.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));

    await tester.tap(find.byKey(const Key('verify-later')));
    await tester.pump();
    expect(done, 1);
    expect(api.calls.where((c) => c.path == '/auth/verify-email'), isEmpty);
  });

  testWidgets('Cont: cardul „E-mailul nu este verificat” apare doar pentru e-mail neverificat', (tester) async {
    await setPhoneSize(tester);
    final tokens = MemoryTokenStore(const AuthTokens(accessToken: 'a', refreshToken: 'r'));
    final api = FakeApiClient(tokens: tokens, handler: (m, p, b) async => p == '/auth/me' ? unverified() : fakeBackend(m, p, b));
    await pumpApp(tester, const AccountScreen(), api: api, tokens: tokens, prefs: {'auth_user': jsonEncode(unverified())});
    await flush(tester);
    expect(find.byKey(const Key('email-verify-card')), findsOneWidget);
    expect(find.textContaining('Verifică acum', findRichText: true), findsOneWidget);
    expect(find.text('Utilizatori blocați'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 31));
  });
}
