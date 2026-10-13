import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/models/models.dart';
import '../../../core/providers/core_providers.dart';

class FavoritesRepository {
  FavoritesRepository(this.api);
  final ApiClient api;

  Future<List<Listing>> list() async {
    final raw = await api.get('/favorites', query: {'per_page': 100});
    if (raw is List) return raw.whereType<Map>().map((e) => Listing.fromJson(asJson(e))).toList();
    return PageResult.fromJson(raw, Listing.fromJson).items;
  }

  Future<void> add(int listingId) => api.post('/favorites/$listingId');

  Future<void> remove(int listingId) => api.delete('/favorites/$listingId');
}

final favoritesRepositoryProvider = Provider<FavoritesRepository>((ref) => FavoritesRepository(ref.watch(apiClientProvider)));

/// Lista anunțurilor salvate.
final favoritesListProvider = FutureProvider<List<Listing>>((ref) async {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return const [];
  return ref.watch(favoritesRepositoryProvider).list();
});

/// Suprascrieri locale ale stării „favorit” (optimistic UI), comune tuturor ecranelor.
class FavoritesController extends Notifier<Map<int, bool>> {
  @override
  Map<int, bool> build() {
    ref.watch(currentUserIdProvider);
    return const {};
  }

  bool isFavorite(Listing l) => state[l.id] ?? l.isFavorite;

  /// Comută starea; la eroare revine și aruncă excepția mai departe.
  Future<bool> toggle(Listing l) async {
    final now = !(state[l.id] ?? l.isFavorite);
    state = {...state, l.id: now};
    final repo = ref.read(favoritesRepositoryProvider);
    try {
      if (now) {
        await repo.add(l.id);
      } else {
        await repo.remove(l.id);
      }
      ref.invalidate(favoritesListProvider);
      return now;
    } catch (_) {
      state = {...state, l.id: !now};
      rethrow;
    }
  }
}

final favoritesControllerProvider = NotifierProvider<FavoritesController, Map<int, bool>>(FavoritesController.new);
