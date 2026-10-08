import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/location/location_controller.dart';
import '../../../core/models/models.dart';
import 'listings_repository.dart';
import '../../../core/auth/auth_controller.dart';

/// Detaliul unui anunț.
final listingProvider = FutureProvider.autoDispose.family<Listing, int>((ref, id) {
  ref.watch(currentUserIdProvider); // is_favorite, telefonul vânzătorului
  // Doar la deschidere: schimbarea zonei nu reîncarcă (și nu re-numără vizualizarea).
  final loc = ref.read(locationControllerProvider);
  return ref.watch(listingsRepositoryProvider).get(id, lat: loc.isNationwide ? null : loc.lat, lng: loc.isNationwide ? null : loc.lng);
});

/// Anunțurile proprii (orice status).
final myListingsProvider = FutureProvider.autoDispose<List<Listing>>((ref) async {
  if (ref.watch(currentUserIdProvider) == null) return const [];
  return ref.watch(listingsRepositoryProvider).mine();
});
