import 'json.dart';

class Category {
  const Category({
    required this.id,
    required this.name,
    this.slug = '',
    this.icon,
    this.sortOrder = 0,
    this.parentId,
    this.children = const [],
  });

  final int id;
  final String name;
  final String slug;
  final String? icon;
  final int sortOrder;
  final int? parentId;
  final List<Category> children;

  factory Category.fromJson(Json j) => Category(
        id: asInt(j['id']),
        name: asString(j['name']),
        slug: asString(j['slug']),
        icon: asStringOrNull(j['icon']),
        sortOrder: asInt(j['sort_order']),
        parentId: asIntOrNull(j['parent_id']),
        children: asList(j['children'], Category.fromJson),
      );
}

/// Caută o categorie (oriunde în arbore) și întoarce calea rădăcină › sub.
List<Category> categoryPath(List<Category> roots, int id) {
  for (final r in roots) {
    if (r.id == id) return [r];
    final sub = categoryPath(r.children, id);
    if (sub.isNotEmpty) return [r, ...sub];
  }
  return const [];
}
