import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/location/location_controller.dart';
import '../../../core/models/models.dart';
import '../../listing/data/listings_repository.dart';
import '../../search/data/search_filters.dart';

/// „Recomandate pentru tine”: cele mai populare anunțuri (toată țara).
/// `total` alimentează și textul „Caută în N anunțuri”.
final recommendedProvider = FutureProvider<PageResult<Listing>>((ref) {
  ref.watch(currentUserIdProvider); // is_favorite depinde de utilizator
  return ref.watch(listingsRepositoryProvider).search(const SearchFilters(sort: 'popular'), perPage: 10);
});

/// „Aproape de tine”: cele mai apropiate anunțuri din zona selectată.
final nearbyProvider = FutureProvider<List<Listing>>((ref) async {
  ref.watch(currentUserIdProvider);
  final loc = ref.watch(locationControllerProvider);
  final f = const SearchFilters(sort: 'nearest').withLocation(loc);
  if (!f.hasGeo) return const [];
  final page = await ref.watch(listingsRepositoryProvider).search(f, perPage: 8);
  return page.items.where((l) => l.lat != null && l.lng != null).toList();
});
