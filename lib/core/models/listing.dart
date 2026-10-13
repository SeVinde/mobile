import 'json.dart';
import 'user.dart';

class ListingImage {
  const ListingImage({required this.id, required this.url, this.sortOrder = 0, this.localPath});

  final int id;
  final String url;
  final int sortOrder;

  /// Pentru previzualizare: fișier local încă neîncărcat.
  final String? localPath;

  factory ListingImage.fromJson(Json j) => ListingImage(
        id: asInt(j['id']),
        url: asString(j['url']),
        sortOrder: asInt(j['sort_order']),
      );
}

class ListingSpec {
  const ListingSpec({required this.key, required this.value});
  final String key;
  final String value;

  factory ListingSpec.fromJson(Json j) => ListingSpec(key: asString(j['key']), value: asString(j['value']));
  Json toJson() => {'key': key, 'value': value};
}

class CategoryRef {
  const CategoryRef({required this.id, required this.name, this.slug = '', this.parentId});
  final int id;
  final String name;
  final String slug;
  final int? parentId;

  factory CategoryRef.fromJson(Json j) => CategoryRef(
        id: asInt(j['id']),
        name: asString(j['name']),
        slug: asString(j['slug']),
        parentId: asIntOrNull(j['parent_id']),
      );
}

/// Starea produsului: `new` | `like_new` | `used`.
const conditionLabels = {'new': 'Nou', 'like_new': 'Ca nou', 'used': 'Utilizat'};

/// Statusul anunțului.
const listingStatusLabels = {
  'draft': 'Ciornă',
  'pending': 'În verificare',
  'active': 'Activ',
  'reserved': 'Rezervat',
  'sold': 'Vândut',
  'expired': 'Expirat',
  'removed': 'Eliminat',
};

class Listing {
  const Listing({
    required this.id,
    required this.title,
    this.ref = '',
    this.description = '',
    this.price = 0,
    this.currency = 'RON',
    this.priceLabel,
    this.condition = 'used',
    this.acceptsOffers = false,
    this.status = 'active',
    this.category,
    this.city = '',
    this.area,
    this.lat,
    this.lng,
    this.distanceKm,
    this.viewsCount = 0,
    this.favoritesCount = 0,
    this.isPromoted = false,
    this.isFavorite = false,
    this.images = const [],
    this.specs = const [],
    this.seller,
    this.publishedAt,
    this.expiresAt,
    this.createdAt,
    this.updatedAt,
    this.imageUrl,
    this.oldPrice,
    this.priceDropLabel,
  });

  final int id;
  final String ref;
  final String title;
  final String description;
  final double price;
  final String currency;
  final String? priceLabel;
  final String condition;
  final bool acceptsOffers;
  final String status;
  final CategoryRef? category;
  final String city;
  final String? area;
  final double? lat;
  final double? lng;
  final double? distanceKm;
  final int viewsCount;
  final int favoritesCount;
  final bool isPromoted;
  final bool isFavorite;
  final List<ListingImage> images;
  final List<ListingSpec> specs;
  final User? seller;
  final DateTime? publishedAt;
  final DateTime? expiresAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// În forma scurtă (conversații) – coperta.
  final String? imageUrl;

  /// Favorite: prețul de la momentul salvării (dacă a scăzut).
  final double? oldPrice;
  final String? priceDropLabel;

  String? get coverUrl => images.isNotEmpty ? images.first.url : imageUrl;
  String get conditionLabel => conditionLabels[condition] ?? condition;
  String get statusLabel => listingStatusLabels[status] ?? status;
  DateTime? get when => publishedAt ?? createdAt;

  factory Listing.fromJson(Json j) {
    final imgs = asList(j['images'], ListingImage.fromJson)..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final seller = j['seller'] is Map ? User.fromJson(asJson(j['seller'])) : null;
    return Listing(
      id: asInt(j['id']),
      ref: asString(j['ref']),
      title: asString(j['title']),
      description: asString(j['description']),
      price: asDouble(j['price']),
      currency: asString(j['currency'], 'RON'),
      priceLabel: asStringOrNull(j['price_label']),
      condition: asString(j['condition'], 'used'),
      acceptsOffers: asBool(j['accepts_offers']),
      status: asString(j['status'], 'active'),
      category: j['category'] is Map ? CategoryRef.fromJson(asJson(j['category'])) : null,
      city: asString(j['city']),
      area: asStringOrNull(j['area']),
      lat: asDoubleOrNull(j['lat']),
      lng: asDoubleOrNull(j['lng']),
      distanceKm: asDoubleOrNull(j['distance_km']),
      viewsCount: asInt(j['views_count']),
      favoritesCount: asInt(j['favorites_count']),
      isPromoted: asBool(j['is_promoted']),
      isFavorite: asBool(j['is_favorite']),
      images: imgs,
      specs: asList(j['specs'], ListingSpec.fromJson),
      seller: seller,
      publishedAt: asDate(j['published_at']),
      expiresAt: asDate(j['expires_at']),
      createdAt: asDate(j['created_at']),
      updatedAt: asDate(j['updated_at']),
      imageUrl: asStringOrNull(j['image_url']),
      oldPrice: asDoubleOrNull(j['old_price'] ?? j['price_at_save'] ?? j['saved_price']),
      priceDropLabel: asStringOrNull(j['price_drop_label']),
    );
  }

  Listing copyWith({bool? isFavorite, String? status}) => Listing(
        id: id,
        ref: ref,
        title: title,
        description: description,
        price: price,
        currency: currency,
        priceLabel: priceLabel,
        condition: condition,
        acceptsOffers: acceptsOffers,
        status: status ?? this.status,
        category: category,
        city: city,
        area: area,
        lat: lat,
        lng: lng,
        distanceKm: distanceKm,
        viewsCount: viewsCount,
        favoritesCount: favoritesCount,
        isPromoted: isPromoted,
        isFavorite: isFavorite ?? this.isFavorite,
        images: images,
        specs: specs,
        seller: seller,
        publishedAt: publishedAt,
        expiresAt: expiresAt,
        createdAt: createdAt,
        updatedAt: updatedAt,
        imageUrl: imageUrl,
        oldPrice: oldPrice,
        priceDropLabel: priceDropLabel,
      );
}
