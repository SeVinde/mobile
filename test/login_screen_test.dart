import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevinde/core/api/api_exception.dart';
import 'package:sevinde/core/auth/auth_controller.dart';
import 'package:sevinde/core/auth/token_store.dart';
import 'package:sevinde/features/auth/presentation/login_screen.dart';

import 'support/fake_api.dart';

Map<String, dynamic> session() => {
      'user': {'id': 7, 'name': 'Ioana Mureșan', 'email': 'ioana@sevinde.ro', 'role': 'user', 'stats': {'sold': 41}},
      'access_token': 'acc-1',
      'refresh_token': 'ref-1',
    };

Future<void> settleToast(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('login reușit: trimite datele, salvează tokenurile și sesiunea', (tester) async {
    await setPhoneSize(tester);
    final tokens = MemoryTokenStore();
    final api = FakeApiClient(tokens: tokens, handler: (m, p, b) async => session());
    var done = 0;
    final container = await pumpApp(tester, LoginScreen(onSuccess: () => done++), api: api, tokens: tokens);

    expect(find.text('Intră în cont'), findsWidgets);
    await tester.enterText(find.byKey(const Key('login-email')), '  Ioana@SeVinde.ro ');
    await tester.enterText(find.byKey(const Key('login-password')), 'Parola123!');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(api.calls.single.method, 'POST');
    expect(api.calls.single.path, '/auth/login');
    expect(api.calls.single.body, {'email': 'ioana@sevinde.ro', 'password': 'Parola123!'});
    expect(container.read(authControllerProvider).user?.name, 'Ioana Mureșan');
    expect((await tokens.read())?.accessToken, 'acc-1');
    expect(done, 1);
    expect(find.text('Bine ai revenit, Ioana!'), findsOneWidget);
    await settleToast(tester);
  });

  testWidgets('login eșuat: afișează mesajul și erorile pe câmpuri din API', (tester) async {
    await setPhoneSize(tester);
    final api = FakeApiClient(
      handler: (m, p, b) async => throw const ApiException(
        code: 'unauthorized',
        message: 'E-mail sau parolă greșită.',
        statusCode: 401,
        fields: {'password': 'Parola nu se potrivește'},
      ),
    );
    final container = await pumpApp(tester, const LoginScreen(), api: api);

    await tester.enterText(find.byKey(const Key('login-email')), 'ioana@sevinde.ro');
    await tester.enterText(find.byKey(const Key('login-password')), 'gresit');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('form-error')), findsOneWidget);
    expect(find.text('E-mail sau parolă greșită.'), findsOneWidget);
    expect(find.text('Parola nu se potrivește'), findsOneWidget);
    expect(container.read(authControllerProvider).isLoggedIn, isFalse);
  });

  testWidgets('validare locală: nu apelează API-ul cu date invalide', (tester) async {
    await setPhoneSize(tester);
    final api = FakeApiClient(handler: (m, p, b) async => session());
    await pumpApp(tester, const LoginScreen(), api: api);

    await tester.enterText(find.byKey(const Key('login-email')), 'nu-e-email');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pump();

    expect(api.calls, isEmpty);
    expect(find.text('Introdu o adresă de e-mail validă'), findsOneWidget);
    expect(find.text('Introdu parola'), findsOneWidget);
  });
}
