import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/models/models.dart';
import '../../../core/providers/core_providers.dart';

class SavedSearchesRepository {
  SavedSearchesRepository(this.api);
  final ApiClient api;

  Future<List<SavedSearch>> list() async => asList(asJson(await api.get('/saved-searches'))['items'], SavedSearch.fromJson);

  Future<SavedSearch> create(Map<String, dynamic> body) async {
    final j = asJson(await api.post('/saved-searches', data: body));
    return SavedSearch.fromJson(j['saved_search'] is Map ? asJson(j['saved_search']) : j);
  }

  Future<void> update(int id, Map<String, dynamic> body) => api.patch('/saved-searches/$id', data: body);

  Future<void> delete(int id) => api.delete('/saved-searches/$id');

  Future<void> markSeen(int id) => api.post('/saved-searches/$id/seen');
}

final savedSearchesRepositoryProvider =
    Provider<SavedSearchesRepository>((ref) => SavedSearchesRepository(ref.watch(apiClientProvider)));

/// Căutările salvate ale utilizatorului (gol pentru vizitatori).
final savedSearchesProvider = FutureProvider<List<SavedSearch>>((ref) async {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return const [];
  return ref.watch(savedSearchesRepositoryProvider).list();
});
