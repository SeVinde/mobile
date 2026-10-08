import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/api/api_client.dart';
import '../../../core/models/json.dart';
import '../../../core/providers/core_providers.dart';

/// O pagină de conținut administrată din backend (termeni, confidențialitate,
/// ajutor, despre) – `GET /pages/:slug`.
class StaticPage {
  const StaticPage({required this.slug, required this.title, required this.body, this.updatedAt});

  final String slug;
  final String title;

  /// Conținut markdown.
  final String body;
  final DateTime? updatedAt;

  factory StaticPage.fromJson(Map<String, dynamic> j) => StaticPage(
        slug: asString(j['slug']),
        title: asString(j['title']),
        body: asString(j['body']),
        updatedAt: asDate(j['updated_at']),
      );
}

/// Intrare din lista de pagini (`GET /pages`).
class PageLink {
  const PageLink({required this.slug, required this.title, this.sortOrder = 0});
  final String slug;
  final String title;
  final int sortOrder;

  factory PageLink.fromJson(Map<String, dynamic> j) => PageLink(
        slug: asString(j['slug']),
        title: asString(j['title']),
        sortOrder: asInt(j['sort_order']),
      );
}

/// Slug-urile cunoscute și titlurile de rezervă (afișate cât se încarcă pagina).
abstract final class PageSlugs {
  static const terms = 'terms';
  static const privacy = 'privacy';
  static const help = 'help';
  static const about = 'about';

  static const fallbackTitles = {
    terms: 'Termeni și condiții',
    privacy: 'Politica de confidențialitate',
    help: 'Ajutor',
    about: 'Despre SeVinde',
  };

  static String titleFor(String slug) => fallbackTitles[slug] ?? '';
}

/// Repository cu cache în memorie (paginile se schimbă rar; „trage în jos”
/// pe ecran forțează reîncărcarea).
class PagesRepository {
  PagesRepository(this.api);
  final ApiClient api;

  final _cache = <String, StaticPage>{};

  StaticPage? cached(String slug) => _cache[slug];

  Future<StaticPage> page(String slug, {bool force = false}) async {
    final hit = _cache[slug];
    if (hit != null && !force) return hit;
    final p = StaticPage.fromJson(asJson(await api.get('/pages/${Uri.encodeComponent(slug)}')));
    return _cache[slug] = p;
  }

  Future<List<PageLink>> list() async {
    final items = asList(asJson(await api.get('/pages'))['items'], PageLink.fromJson);
    return items..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  }
}

final pagesRepositoryProvider = Provider<PagesRepository>((ref) => PagesRepository(ref.watch(apiClientProvider)));

final pageProvider = FutureProvider.autoDispose.family<StaticPage, String>(
  (ref, slug) => ref.watch(pagesRepositoryProvider).page(slug),
);

/// Versiunea aplicației: `1.0.0 (1)`.
final appVersionProvider = FutureProvider<String>((ref) async {
  final info = await PackageInfo.fromPlatform();
  return info.buildNumber.isEmpty ? info.version : '${info.version} (${info.buildNumber})';
});
