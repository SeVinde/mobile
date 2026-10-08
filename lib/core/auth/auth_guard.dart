import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'auth_controller.dart';

/// Locația curentă a router-ului (pentru `redirect` după login).
String currentLocation(BuildContext context) {
  try {
    return GoRouterState.of(context).uri.toString();
  } catch (_) {
    try {
      return GoRouter.of(context).routerDelegate.currentConfiguration.uri.toString();
    } catch (_) {
      return '/';
    }
  }
}

/// Dacă utilizatorul nu e autentificat, deschide Login (cu revenire) și întoarce `false`.
bool requireAuth(BuildContext context, WidgetRef ref, {String? redirect}) {
  if (ref.read(authControllerProvider).isLoggedIn) return true;
  final back = redirect ?? currentLocation(context);
  context.push('/login?redirect=${Uri.encodeComponent(back)}');
  return false;
}
