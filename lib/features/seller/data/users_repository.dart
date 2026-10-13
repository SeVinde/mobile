import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/models/models.dart';
import '../../../core/providers/core_providers.dart';

class UsersRepository {
  UsersRepository(this.api);
  final ApiClient api;

  Future<User> user(int id) async {
    final j = asJson(await api.get('/users/$id'));
    return User.fromJson(j['user'] is Map ? asJson(j['user']) : j);
  }

  Future<PageResult<Listing>> listings(int id, {int page = 1}) async =>
      PageResult.fromJson(await api.get('/users/$id/listings', query: {'page': page, 'per_page': 50}), Listing.fromJson);

  Future<ReviewsPage> reviews(int id) async => ReviewsPage.fromJson(await api.get('/users/$id/reviews'));

  /// `POST /users/:id/block`.
  Future<void> block(int id) => api.post('/users/$id/block');

  /// `DELETE /users/:id/block`.
  Future<void> unblock(int id) => api.delete('/users/$id/block');

  /// `GET /users/me/blocks` → `{items:[User]}`.
  Future<List<User>> blocks() async {
    final raw = await api.get('/users/me/blocks');
    if (raw is List) return raw.whereType<Map>().map((e) => User.fromJson(asJson(e))).toList();
    return asList(asJson(raw)['items'], User.fromJson);
  }

  /// Raportarea unui utilizator (`POST /users/:id/report {reason, details}`).
  Future<void> report(int id, {required String reason, String details = ''}) =>
      api.post('/users/$id/report', data: {'reason': reason, if (details.isNotEmpty) 'details': details});

  Future<void> addReview(int id, {required int rating, required String comment, int? listingId}) =>
      api.post('/users/$id/reviews', data: {'rating': rating, 'comment': comment, 'listing_id': ?listingId});
}

final usersRepositoryProvider = Provider<UsersRepository>((ref) => UsersRepository(ref.watch(apiClientProvider)));

final userProvider = FutureProvider.autoDispose.family<User, int>((ref, id) => ref.watch(usersRepositoryProvider).user(id));

final userListingsProvider =
    FutureProvider.autoDispose.family<PageResult<Listing>, int>((ref, id) => ref.watch(usersRepositoryProvider).listings(id));

final userReviewsProvider = FutureProvider.autoDispose.family<ReviewsPage, int>((ref, id) => ref.watch(usersRepositoryProvider).reviews(id));

/// Utilizatorii blocați de mine (`GET /users/me/blocks`).
final blockedUsersProvider = FutureProvider.autoDispose<List<User>>((ref) async {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return const [];
  return ref.watch(usersRepositoryProvider).blocks();
});
