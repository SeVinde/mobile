import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/models/models.dart';
import '../../../core/providers/core_providers.dart';

/// Date de referință: categorii, orașe, configurare captcha.
class CatalogRepository {
  CatalogRepository(this.api);
  final ApiClient api;

  Future<List<Category>> categories() async {
    final items = asList(asJson(await api.get('/categories'))['items'], Category.fromJson)
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return items;
  }

  Future<List<City>> cities() async => asList(asJson(await api.get('/cities'))['items'], City.fromJson);

  Future<({bool enabled, String siteKey})> captchaConfig() async {
    final j = asJson(await api.get('/captcha/config'));
    return (enabled: asBool(j['enabled']), siteKey: asString(j['site_key']));
  }
}

final catalogRepositoryProvider = Provider<CatalogRepository>((ref) => CatalogRepository(ref.watch(apiClientProvider)));

/// Arborele de categorii (păstrat în memorie).
final categoriesProvider = FutureProvider<List<Category>>((ref) => ref.watch(catalogRepositoryProvider).categories());

/// Lista de orașe (păstrată în memorie).
final citiesProvider = FutureProvider<List<City>>((ref) => ref.watch(catalogRepositoryProvider).cities());
