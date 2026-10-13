import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sevinde/app/router.dart';
import 'package:sevinde/core/models/models.dart';
import 'package:sevinde/features/publish/presentation/captcha_screen.dart';

/// Ecran cu stare locală (ca Rezultatele: textul căutat nu e în URL).
class _Stateful extends StatefulWidget {
  const _Stateful();
  @override
  State<_Stateful> createState() => _StatefulState();
}

class _StatefulState extends State<_Stateful> {
  String query = '';
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(children: [
          Text('rezultate:$query'),
          TextButton(onPressed: () => setState(() => query = 'chitara'), child: const Text('caută')),
          TextButton(onPressed: () => context.push('/login?redirect=/results'), child: const Text('salvează')),
        ]),
      );
}

GoRouter _router() => GoRouter(routes: [
      GoRoute(path: '/', builder: (_, _) => const Scaffold(body: Text('acasă'))),
      GoRoute(path: '/results', builder: (_, _) => const _Stateful()),
      GoRoute(path: '/conv/:id', builder: (_, s) => Scaffold(body: Text('conv ${s.pathParameters['id']}'))),
      GoRoute(
        path: '/login',
        builder: (ctx, s) => Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => completeAuthNavigation(ctx, s.uri.queryParameters['redirect']),
              child: const Text('login ok'),
            ),
          ),
        ),
      ),
      GoRoute(path: '/register', builder: (_, _) => const Scaffold(body: Text('register'))),
    ]);

void main() {
  testWidgets('după login revine pe ecranul care l-a cerut, cu starea păstrată', (tester) async {
    final router = _router();
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    router.push('/results');
    await tester.pumpAndSettle();
    await tester.tap(find.text('caută'));
    await tester.pump();
    await tester.tap(find.text('salvează'));
    await tester.pumpAndSettle();
    expect(find.text('login ok'), findsOneWidget);

    await tester.tap(find.text('login ok'));
    await tester.pumpAndSettle();
    expect(find.text('login ok'), findsNothing);
    expect(find.text('rezultate:chitara'), findsOneWidget);
  });

  testWidgets('Login deschis de gardă (go) continuă spre destinație', (tester) async {
    final router = _router();
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    router.go('/login?redirect=/conv/2');
    await tester.pumpAndSettle();
    await tester.tap(find.text('login ok'));
    await tester.pumpAndSettle();
    expect(find.text('conv 2'), findsOneWidget);
  });

  test('captcha la activare doar pentru ciornele nepublicate niciodată', () {
    expect(needsCaptchaToActivate(const Listing(id: 1, title: 't', status: 'draft')), isTrue);
    expect(needsCaptchaToActivate(Listing(id: 1, title: 't', status: 'draft', publishedAt: DateTime(2026))), isFalse);
    expect(needsCaptchaToActivate(const Listing(id: 1, title: 't', status: 'expired')), isFalse);
  });
}
