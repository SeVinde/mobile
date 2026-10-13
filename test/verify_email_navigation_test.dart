import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sevinde/app/router.dart';

Widget _done(String label, String? redirect) => Scaffold(
      body: Builder(builder: (ctx) => TextButton(onPressed: () => completeAuthNavigation(ctx, redirect), child: Text(label))),
    );

void main() {
  testWidgets('Login → Înregistrare → Verifică e-mailul: la final revine pe ecranul inițial', (tester) async {
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, _) => const Scaffold(body: Text('acasă'))),
      GoRoute(path: '/results', builder: (_, _) => const Scaffold(body: Text('rezultate'))),
      GoRoute(path: '/login', builder: (_, s) => const Scaffold(body: Text('login'))),
      GoRoute(path: '/register', builder: (_, s) => const Scaffold(body: Text('register'))),
      GoRoute(path: '/verify-email', builder: (_, s) => _done('mai târziu', s.uri.queryParameters['redirect'])),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    router.push('/results');
    await tester.pumpAndSettle();
    router.push('/login?redirect=/results');
    await tester.pumpAndSettle();
    router.push('/register?redirect=/results');
    await tester.pumpAndSettle();
    router.push('/verify-email?flow=register&redirect=/results');
    await tester.pumpAndSettle();

    await tester.tap(find.text('mai târziu'));
    await tester.pumpAndSettle();
    expect(find.text('rezultate'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('acasă'), findsOneWidget); // Login, Înregistrare și Verificare au ieșit din stivă
  });
}
