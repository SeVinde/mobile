import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/models.dart';
import 'listings_repository.dart';

/// Detaliul unui anunț.
final listingProvider = FutureProvider.autoDispose.family<Listing, int>((ref, id) => ref.watch(listingsRepositoryProvider).get(id));

/// Anunțurile proprii (orice status).
final myListingsProvider = FutureProvider.autoDispose<List<Listing>>((ref) => ref.watch(listingsRepositoryProvider).mine());
