/// Date de test în formatul API-ului din SPEC §3.
library;

final _now = DateTime.now().toUtc();
String ago(Duration d) => _now.subtract(d).toIso8601String();

Map<String, dynamic> userJson(int id, String name, {bool private = false}) => {
      'id': id,
      'name': name,
      'city': 'Cluj-Napoca',
      'created_at': '2021-03-01T10:00:00Z',
      'email_verified': true,
      'phone_verified': id.isEven,
      'stats': {'active_listings': 3, 'sold': 41, 'rating': 4.9, 'reviews_count': 38, 'response_time_label': 'răspunde de obicei în 1 oră'},
      if (private) ...{'email': 'ioana@sevinde.ro', 'phone': '0722 000 111', 'role': 'user', 'status': 'active'},
    };

Map<String, dynamic> listingJson(int id, {String title = 'Bicicletă de oraș Pegas, cadru 52', double price = 850, String status = 'active', int sellerId = 2}) => {
      'id': id,
      'ref': 'SV-48210$id',
      'title': title,
      'description': 'Folosită două sezoane, revizie făcută în august. Schimbătoare Shimano, coș față inclus.',
      'price': price,
      'currency': 'RON',
      'condition': id.isEven ? 'like_new' : 'used',
      'accepts_offers': id != 4,
      'status': status,
      'category': {'id': 6, 'name': 'Sport & hobby', 'slug': 'sport', 'parent_id': null},
      'city': 'Cluj-Napoca',
      'area': 'Gheorgheni',
      'lat': 46.77 + id / 1000,
      'lng': 23.62 + id / 1000,
      'distance_km': 1.2 * id,
      'views_count': 312,
      'favorites_count': 4,
      'is_promoted': id == 1,
      'is_favorite': id == 2,
      'images': [],
      'specs': [
        {'key': 'Marcă', 'value': 'Pegas'},
        {'key': 'Mărime cadru', 'value': '52 cm'},
      ],
      'seller': userJson(sellerId, 'Ioana Mureșan'),
      'published_at': ago(Duration(hours: id * 5)),
      'created_at': ago(Duration(hours: id * 5)),
    };

Map<String, dynamic> page(List<Map<String, dynamic>> items, {int? total}) => {'items': items, 'total': total ?? items.length, 'page': 1, 'per_page': 20};

final categories = {
  'items': [
    for (final (i, n) in ['Auto', 'Imobiliare', 'Electronice', 'Casă & grădină', 'Modă', 'Sport & hobby', 'Locuri de muncă', 'Servicii'].indexed)
      {
        'id': i + 1,
        'name': n,
        'slug': 's$i',
        'icon': null,
        'sort_order': i,
        'children': [
          {'id': 100 + i, 'name': 'Sub $n', 'slug': 'sub$i', 'children': []},
        ],
      },
  ],
};

Map<String, dynamic> offerJson(int id, {int from = 1, int to = 2, String status = 'pending', double amount = 1900}) => {
      'id': id,
      'conversation_id': 1,
      'listing_id': 3,
      'from_user_id': from,
      'to_user_id': to,
      'amount': amount,
      'currency': 'RON',
      'status': status,
      'expires_at': _now.add(const Duration(hours: 47)).toIso8601String(),
      'created_at': ago(const Duration(minutes: 30)),
    };

Map<String, dynamic> conversationJson(int id, {String role = 'buy', int unread = 1}) => {
      'id': id,
      'listing': {'id': 3, 'title': 'iPhone 13, 128 GB, baterie 89%', 'price': 2100, 'price_label': '2 100 lei', 'currency': 'RON', 'image_url': null, 'status': 'active'},
      'buyer': userJson(1, 'Andrei Pop'),
      'seller': userJson(2, 'Radu Pop'),
      'other_user': role == 'buy' ? userJson(2, 'Radu Pop') : userJson(1, 'Andrei Pop'),
      'role': role,
      'status': 'open',
      'unread_count': unread,
      'last_message': {'id': 3, 'conversation_id': id, 'sender_id': 2, 'type': 'offer', 'offer': offerJson(2, from: 2, to: 1, amount: 2000), 'is_mine': false},
      'last_offer': offerJson(2, from: 2, to: 1, amount: 2000),
      'last_message_at': ago(const Duration(minutes: 10)),
    };

final messages = [
  {'id': 1, 'conversation_id': 1, 'sender_id': 1, 'type': 'text', 'text': 'Bună ziua, mai este disponibil?', 'is_mine': true, 'created_at': ago(const Duration(hours: 26))},
  {'id': 2, 'conversation_id': 1, 'sender_id': 1, 'type': 'offer', 'offer': offerJson(1, amount: 1900), 'is_mine': true, 'created_at': ago(const Duration(minutes: 40))},
  {'id': 3, 'conversation_id': 1, 'sender_id': 2, 'type': 'offer', 'offer': offerJson(2, from: 2, to: 1, amount: 2000), 'is_mine': false, 'created_at': ago(const Duration(minutes: 10))},
  {'id': 4, 'conversation_id': 1, 'sender_id': null, 'type': 'system', 'text': 'Conversație începută', 'is_mine': false, 'created_at': ago(const Duration(minutes: 5))},
];

/// Răspunde ca backend-ul SeVinde pentru rutele folosite de ecrane.
Future<dynamic> fakeBackend(String method, String path, Object? body) async {
  if (path == '/categories') return categories;
  if (path == '/cities') return {'items': [{'name': 'Cluj-Napoca', 'county': 'Cluj', 'lat': 46.77, 'lng': 23.62}]};
  if (path == '/captcha/config') return {'enabled': false, 'site_key': ''};
  if (path == '/listings' && method == 'GET') {
    return page([for (var i = 1; i <= 6; i++) listingJson(i, price: 850.0 * i)], total: 48210);
  }
  if (RegExp(r'^/listings/\d+$').hasMatch(path)) return listingJson(int.parse(path.split('/').last));
  if (path == '/saved-searches') {
    return {
      'items': [
        {'id': 1, 'query': 'bicicletă', 'filters_label': 'Sub 1 500 lei · până la 5 km · Cluj-Napoca', 'new_count': 3, 'alerts_enabled': true},
        {'id': 2, 'query': 'Canon AE-1', 'filters_label': 'Toată țara · orice preț', 'new_count': 0, 'alerts_enabled': false},
      ],
    };
  }
  if (path == '/favorites') return page([listingJson(2)..['old_price'] = 1350, listingJson(5)]);
  if (path == '/conversations') return page([conversationJson(1), conversationJson(2, role: 'sell', unread: 0)]);
  if (RegExp(r'^/conversations/\d+$').hasMatch(path)) return conversationJson(1);
  if (path.endsWith('/messages') && method == 'GET') {
    final after = body is Map ? body['after_id'] : null;
    return {'items': after == null ? messages : []};
  }
  if (path.endsWith('/read')) return {};
  if (path == '/users/me/stats') {
    return {'active_listings': 3, 'sold': 12, 'rating': 4.8, 'reviews_count': 9, 'total_views': 1200, 'offers_received_pending': 2, 'unread_messages': 2};
  }
  if (path == '/users/me/transactions') return {'items': []};
  if (path == '/users/me/listings') return page([listingJson(1, sellerId: 1), listingJson(2, status: 'draft', sellerId: 1), listingJson(3, status: 'sold', sellerId: 1)]);
  if (path == '/notifications') {
    return {
      ...page([
        {'id': 1, 'type': 'offer', 'title': 'Ofertă nouă · 1 900 lei', 'body': 'Andrei ți-a trimis o ofertă.', 'data': '{"conversation_id":1}', 'created_at': ago(const Duration(minutes: 3))},
      ]),
      'unread_count': 1,
    };
  }
  if (RegExp(r'^/users/\d+$').hasMatch(path)) return userJson(int.parse(path.split('/').last), 'Ioana Mureșan');
  if (RegExp(r'^/users/\d+/listings$').hasMatch(path)) return page([listingJson(1), listingJson(5)]);
  if (RegExp(r'^/users/\d+/reviews$').hasMatch(path)) {
    return {
      'items': [
        {'id': 1, 'rating': 5, 'comment': 'Produsul corespundea descrierii. Predare rapidă, comunicare clară.', 'reviewer': userJson(3, 'Mihai D.'), 'created_at': '2026-08-12T10:00:00Z'},
      ],
      'average': 4.9,
      'total': 38,
    };
  }
  if (path == '/auth/me') return userJson(1, 'Andrei Pop', private: true);
  return <String, dynamic>{};
}
