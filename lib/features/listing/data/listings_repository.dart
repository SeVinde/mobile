import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/models/models.dart';
import '../../../core/providers/core_providers.dart';
import '../../search/data/search_filters.dart';

/// `/listings`, `/users/me/listings`.
class ListingsRepository {
  ListingsRepository(this.api);
  final ApiClient api;

  Future<PageResult<Listing>> search(SearchFilters f, {int page = 1, int perPage = 20, bool? promoted}) async {
    final raw = await api.get('/listings', query: {
      ...f.toQuery(),
      'page': page,
      'per_page': perPage,
      'promoted': promoted,
    });
    return PageResult.fromJson(raw, Listing.fromJson);
  }

  /// `lat,lng` (zona aleasă) → backend-ul întoarce `distance_km`.
  Future<Listing> get(int id, {double? lat, double? lng}) async =>
      Listing.fromJson(_unwrap(await api.get('/listings/$id', query: {'lat': lat, 'lng': lng})));

  Future<List<Listing>> similar(int id) async => asList(asJson(await api.get('/listings/$id/similar'))['items'], Listing.fromJson);

  Future<Listing> create(Map<String, dynamic> body) async => Listing.fromJson(_unwrap(await api.post('/listings', data: body)));

  Future<Listing> update(int id, Map<String, dynamic> body) async =>
      Listing.fromJson(_unwrap(await api.put('/listings/$id', data: body)));

  Future<void> delete(int id) => api.delete('/listings/$id');

  Future<List<ListingImage>> uploadImages(int id, List<UploadFile> files) async {
    final raw = asJson(await api.upload('/listings/$id/images', field: 'files[]', files: files));
    return asList(raw['images'], ListingImage.fromJson);
  }

  Future<void> deleteImage(int id, int imageId) => api.delete('/listings/$id/images/$imageId');

  Future<void> reorderImages(int id, List<int> imageIds) => api.put('/listings/$id/images/order', data: {'image_ids': imageIds});

  Future<Listing?> setStatus(int id, String status, {int? buyerId, String? captchaToken}) async {
    final raw = await api.patch('/listings/$id/status', data: {'status': status, 'buyer_id': ?buyerId, 'captcha_token': ?captchaToken});
    final j = asJson(raw);
    return j.containsKey('id') ? Listing.fromJson(j) : null;
  }

  Future<void> report(int id, {required String reason, String? details}) =>
      api.post('/listings/$id/report', data: {'reason': reason, if (details != null && details.isNotEmpty) 'details': details});

  Future<List<Listing>> mine({String? status}) async {
    final raw = await api.get('/users/me/listings', query: {'status': status, 'per_page': 100});
    return PageResult.fromJson(raw, Listing.fromJson).items;
  }

  static Json _unwrap(Object? raw) {
    final j = asJson(raw);
    return j['listing'] is Map ? asJson(j['listing']) : j;
  }
}

final listingsRepositoryProvider = Provider<ListingsRepository>((ref) => ListingsRepository(ref.watch(apiClientProvider)));
