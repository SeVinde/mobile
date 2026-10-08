import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/auth/auth_controller.dart';
import '../features/account/presentation/account_screen.dart';
import '../features/account/presentation/help_screen.dart';
import '../features/account/presentation/my_listings_screen.dart';
import '../features/account/presentation/profile_screen.dart';
import '../features/account/presentation/transactions_screen.dart';
import '../features/auth/presentation/forgot_password_screen.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/register_screen.dart';
import '../features/chat/presentation/chats_screen.dart';
import '../features/chat/presentation/conversation_screen.dart';
import '../features/favorites/presentation/favorites_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/listing/presentation/listing_screen.dart';
import '../features/notifications/presentation/notifications_screen.dart';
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
];

/// Rutele de autentificare.
const authPaths = {'/login', '/register', '/forgot'};

/// Taburile (rădăcinile ramurilor din shell).
const tabPaths = {'/', '/favs', '/chats', '/account'};

bool isProtectedPath(String path) => protectedPrefixes.any((p) => path == p || path.startsWith('$p/'));

final routerProvider = Provider<GoRouter>((ref) {
  final loggedIn = ValueNotifier<bool>(ref.read(authControllerProvider).isLoggedIn);
  ref.listen(authControllerProvider, (_, next) => loggedIn.value = next.isLoggedIn);
  ref.onDispose(loggedIn.dispose);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: initialRoute,
    refreshListenable: loggedIn,
    redirect: (context, state) {
      if (!loggedIn.value && isProtectedPath(state.uri.path)) {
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
        builder: (_, _) => const HelpScreen(),
      ),
    ],
  );
});

/// După autentificare: închide ecranele de auth și continuă spre `redirect`.
void completeAuthNavigation(BuildContext context, String? redirect) {
  final router = GoRouter.of(context);
  String here() => router.routerDelegate.currentConfiguration.uri.path;
  var popped = false;
  while (authPaths.contains(here()) && router.canPop()) {
    router.pop();
    popped = true;
  }
  final target = (redirect == null || redirect.isEmpty) ? null : redirect;
  if (authPaths.contains(here())) {
    router.go(target ?? '/');
    return;
  }
  if (target == null) return;
  final current = router.routerDelegate.currentConfiguration.uri.toString();
  if (current == target) return;
  final targetPath = Uri.parse(target).path;
  if (tabPaths.contains(targetPath) || !popped) {
    router.go(target);
  } else {
    router.push(target);
  }
}
