import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/auth/auth_controller.dart';
import '../features/account/presentation/account_screen.dart';
import '../features/account/presentation/blocked_users_screen.dart';
import '../features/account/presentation/my_listings_screen.dart';
import '../features/account/presentation/profile_screen.dart';
import '../features/account/presentation/transactions_screen.dart';
import '../features/auth/presentation/forgot_password_screen.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/register_screen.dart';
import '../features/auth/presentation/verify_email_screen.dart';
import '../features/chat/presentation/chats_screen.dart';
import '../features/chat/presentation/conversation_screen.dart';
import '../features/favorites/presentation/favorites_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/listing/presentation/listing_screen.dart';
import '../features/notifications/presentation/notifications_screen.dart';
import '../features/pages/data/pages_repository.dart';
import '../features/pages/presentation/page_screen.dart';
import '../features/publish/presentation/captcha_screen.dart';
import '../features/publish/presentation/publish_screen.dart';
import '../features/search/data/search_filters.dart';
import '../features/search/presentation/results_screen.dart';
import '../features/seller/presentation/reviews_screen.dart';
import '../features/seller/presentation/seller_screen.dart';
import 'config.dart';
import 'shell.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Rutele care cer autentificare (redirect la Login cu întoarcere).
const protectedPrefixes = [
  '/favs',
  '/chats',
  '/account',
  '/publish',
  '/conv',
  '/notifications',
  '/my-listings',
  '/profile',
  '/transactions',
  '/blocked',
  '/verify-email',
];

/// Rutele de autentificare.
const authPaths = {'/login', '/register', '/forgot', '/verify-email'};

/// Taburile (rădăcinile ramurilor din shell).
const tabPaths = {'/', '/favs', '/chats', '/account'};

bool isProtectedPath(String path) => protectedPrefixes.any((p) => path == p || path.startsWith('$p/'));

final routerProvider = Provider<GoRouter>((ref) {
  bool loggedIn() => ref.read(authControllerProvider).isLoggedIn;
  // Re-evaluează gărzile doar la delogare. La login nu e nevoie (nimic nu se
  // deblochează automat) și un refresh al router-ului ar re-aplica configurația
  // veche peste `pop`-ul din [completeAuthNavigation] (Login ar reapărea).
  final loggedOut = ValueNotifier<int>(0);
  late final GoRouter router;
  ref.listen(authControllerProvider, (prev, next) {
    if (prev?.isLoggedIn != true || next.isLoggedIn) return;
    // Sesiune expirată pe un ecran protejat deschis cu push (conversație,
    // anunțurile mele…): `redirect` vede doar ruta de bază a shell-ului (ex.
    // `/chats`), deci reținem ecranul din vârful stivei *înainte* de redirect
    // și trimitem la Login cu revenire exact acolo.
    final t = router.state.uri;
    final top = isProtectedPath(t.path) && !tabPaths.contains(t.path) ? t : null;
    loggedOut.value++;
    if (top != null) {
      Future.microtask(() => router.go('/login?redirect=${Uri.encodeComponent(top.toString())}'));
    }
  });
  ref.onDispose(loggedOut.dispose);

  return router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: initialRoute,
    refreshListenable: loggedOut,
    redirect: (context, state) {
      if (!loggedIn() && isProtectedPath(state.uri.path)) {
        return '/login?redirect=${Uri.encodeComponent(state.uri.toString())}';
      }
      return null;
    },
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/favs',
              builder: (_, s) => FavoritesScreen(initialTab: s.uri.queryParameters['tab'] == 'searches' ? 1 : 0),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/chats',
              builder: (_, s) => ChatsScreen(initialTab: s.uri.queryParameters['tab'] == 'sell' ? 1 : 0),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/account', builder: (_, _) => const AccountScreen()),
          ]),
        ],
      ),
      GoRoute(
        path: '/results',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, s) => ResultsScreen(
          initial: SearchFilters.fromRouteParams(s.uri.queryParameters),
          initialView: s.uri.queryParameters['view'] ?? 'list',
          focusSearch: s.uri.queryParameters['focus'] == '1',
          openFilters: s.uri.queryParameters['filters'] == '1',
        ),
      ),
      GoRoute(
        path: '/listing/preview',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, s) => ListingScreen.preview(preview: s.extra as ListingPreview?),
      ),
      GoRoute(
        path: '/listing/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, s) => ListingScreen(id: int.tryParse(s.pathParameters['id'] ?? '') ?? 0),
      ),
      GoRoute(
        path: '/publish',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, s) => PublishScreen(editId: int.tryParse(s.uri.queryParameters['id'] ?? '')),
      ),
      GoRoute(
        path: '/captcha',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const CaptchaScreen(),
      ),
      GoRoute(
        path: '/conv/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, s) => ConversationScreen(
          id: int.tryParse(s.pathParameters['id'] ?? '') ?? 0,
          openOffer: s.uri.queryParameters['offer'] == '1',
        ),
      ),
      GoRoute(
        path: '/seller/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, s) => SellerScreen(id: int.tryParse(s.pathParameters['id'] ?? '') ?? 0),
      ),
      GoRoute(
        path: '/seller/:id/reviews',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, s) => ReviewsScreen(
          userId: int.tryParse(s.pathParameters['id'] ?? '') ?? 0,
          openReview: s.uri.queryParameters['review'] == '1',
          listingId: int.tryParse(s.uri.queryParameters['listing'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/login',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, s) => LoginScreen(redirect: s.uri.queryParameters['redirect']),
      ),
      GoRoute(
        path: '/register',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, s) => RegisterScreen(redirect: s.uri.queryParameters['redirect']),
      ),
      GoRoute(
        path: '/forgot',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/notifications',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/my-listings',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, s) => MyListingsScreen(initialStatus: s.uri.queryParameters['status']),
      ),
      GoRoute(
        path: '/profile',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const ProfileScreen(),
      ),
      GoRoute(
        path: '/transactions',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const TransactionsScreen(),
      ),
      GoRoute(
        path: '/help',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const PageScreen(slug: PageSlugs.help),
      ),
      GoRoute(
        path: '/blocked',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const BlockedUsersScreen(),
      ),
      GoRoute(
        path: '/verify-email',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, s) => VerifyEmailScreen(
          afterRegister: s.uri.queryParameters['flow'] == 'register',
          redirect: s.uri.queryParameters['redirect'],
        ),
      ),
      GoRoute(
        path: '/pages/:slug',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, s) => PageScreen(slug: s.pathParameters['slug'] ?? PageSlugs.help),
      ),
    ],
  );
});

/// După autentificare: închide ecranele de auth și continuă spre `redirect`.
///
/// Ecranele de auth deschise cu `push` (Login, apoi eventual Înregistrare) se
/// scot exact o dată fiecare: după `pop`, `router.state` nu se actualizează
/// sincron, deci numărăm ecranele din `currentConfiguration.matches`.
void completeAuthNavigation(BuildContext context, String? redirect) {
  final router = GoRouter.of(context);
  final target = (redirect == null || redirect.isEmpty) ? null : redirect;
  final matches = router.routerDelegate.currentConfiguration.matches;
  Uri uriOf(RouteMatchBase m) => m is ImperativeRouteMatch ? m.matches.uri : Uri(path: m.matchedLocation);

  var authCount = 0;
  for (final m in matches.reversed) {
    if (m is ImperativeRouteMatch && authPaths.contains(uriOf(m).path)) {
      authCount++;
    } else {
      break;
    }
  }
  if (authCount == 0 || authCount >= matches.length) {
    // Login a înlocuit destinația (redirect de gardă) sau nu există nimic dedesubt.
    router.go(target ?? '/');
    return;
  }
  // Ecranul de sub Login (de unde s-a cerut autentificarea).
  final below = matches[matches.length - 1 - authCount];
  final belowUri = below is ImperativeRouteMatch ? below.matches.uri : router.routerDelegate.currentConfiguration.uri;
  if (authPaths.contains(belowUri.path)) {
    // Login deschis de gardă (go), apoi Înregistrare (push) peste el.
    router.go(target ?? '/');
    return;
  }
  for (var i = 0; i < authCount; i++) {
    router.pop();
  }
  if (target == null) return;
  final targetUri = Uri.parse(target);
  // Am revenit pe ecranul care a cerut login-ul: își păstrează starea (căutare, filtre…).
  if (belowUri.path == targetUri.path) return;
  if (tabPaths.contains(targetUri.path)) {
    router.go(target);
  } else {
    router.push(target);
  }
}
