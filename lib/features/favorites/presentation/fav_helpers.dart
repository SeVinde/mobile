import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_guard.dart';
import '../../../core/models/models.dart';
import '../../../core/ui/widgets.dart';
import '../data/favorites_repository.dart';

/// Starea „favorit” curentă a unui anunț (cu suprascrierile optimiste).
bool watchIsFav(WidgetRef ref, Listing l) => ref.watch(favoritesControllerProvider)[l.id] ?? l.isFavorite;

/// Comută favoritul (cere autentificare, afișează erorile API).
Future<void> toggleFav(BuildContext context, WidgetRef ref, Listing l) async {
  if (!requireAuth(context, ref)) return;
  try {
    final now = await ref.read(favoritesControllerProvider.notifier).toggle(l);
    if (context.mounted) showToast(context, now ? 'Anunț salvat.' : 'Anunț eliminat din salvate.');
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}
