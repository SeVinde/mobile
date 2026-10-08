import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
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

  Future<void> addReview(int id, {required int rating, required String comment, int? listingId}) =>
      api.post('/users/$id/reviews', data: {'rating': rating, 'comment': comment, 'listing_id': ?listingId});
}

final usersRepositoryProvider = Provider<UsersRepository>((ref) => UsersRepository(ref.watch(apiClientProvider)));

final userProvider = FutureProvider.autoDispose.family<User, int>((ref, id) => ref.watch(usersRepositoryProvider).user(id));

final userListingsProvider =
    FutureProvider.autoDispose.family<PageResult<Listing>, int>((ref, id) => ref.watch(usersRepositoryProvider).listings(id));

final userReviewsProvider = FutureProvider.autoDispose.family<ReviewsPage, int>((ref, id) => ref.watch(usersRepositoryProvider).reviews(id));
