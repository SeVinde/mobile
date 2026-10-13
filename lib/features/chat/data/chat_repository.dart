import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/models/models.dart';
import '../../../core/providers/core_providers.dart';

class ChatRepository {
  ChatRepository(this.api);
  final ApiClient api;

  Future<List<Conversation>> conversations({String? role}) async {
    final raw = await api.get('/conversations', query: {'role': role, 'per_page': 100});
    if (raw is List) return raw.whereType<Map>().map((e) => Conversation.fromJson(asJson(e))).toList();
    return PageResult.fromJson(raw, Conversation.fromJson).items;
  }

  /// Găsește sau creează conversația pentru un anunț.
  Future<Conversation> open(int listingId) async =>
      Conversation.fromJson(_unwrap(await api.post('/conversations', data: {'listing_id': listingId}), 'conversation'));

  Future<Conversation> get(int id) async => Conversation.fromJson(_unwrap(await api.get('/conversations/$id'), 'conversation'));

  Future<List<Message>> messages(int id, {int? afterId, int? beforeId, int limit = 50}) async =>
      (await messagePage(id, afterId: afterId, beforeId: beforeId, limit: limit)).items;

  /// `GET /conversations/:id/messages` → `{items (crescător după id), has_more}`.
  /// Fără `after_id` întoarce ultimele `limit` mesaje; `has_more` = există mai vechi.
  Future<({List<Message> items, bool hasMore})> messagePage(int id, {int? afterId, int? beforeId, int limit = 50}) async {
    final raw = await api.get('/conversations/$id/messages', query: {'after_id': afterId, 'before_id': beforeId, 'limit': limit});
    if (raw is List) return (items: raw.whereType<Map>().map((e) => Message.fromJson(asJson(e))).toList(), hasMore: false);
    final j = asJson(raw);
    return (items: asList(j['items'], Message.fromJson), hasMore: asBool(j['has_more']));
  }

  Future<Message> send(int id, String text) async =>
      Message.fromJson(_unwrap(await api.post('/conversations/$id/messages', data: {'text': text}), 'message'));

  Future<void> markRead(int id) => api.post('/conversations/$id/read');

  Future<Offer> makeOffer(int conversationId, double amount) async =>
      Offer.fromJson(_unwrap(await api.post('/conversations/$conversationId/offers', data: {'amount': amount}), 'offer'));

  Future<Offer> accept(int offerId) async => Offer.fromJson(_unwrap(await api.post('/offers/$offerId/accept'), 'offer'));

  Future<Offer> decline(int offerId) async => Offer.fromJson(_unwrap(await api.post('/offers/$offerId/decline'), 'offer'));

  Future<Offer> counter(int offerId, double amount) async =>
      Offer.fromJson(_unwrap(await api.post('/offers/$offerId/counter', data: {'amount': amount}), 'offer'));

  static Json _unwrap(Object? raw, String key) {
    final j = asJson(raw);
    return j[key] is Map ? asJson(j[key]) : j;
  }
}

final chatRepositoryProvider = Provider<ChatRepository>((ref) => ChatRepository(ref.watch(apiClientProvider)));

/// Toate conversațiile utilizatorului (cumpăr + vând).
final conversationsProvider = FutureProvider<List<Conversation>>((ref) async {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return const [];
  return ref.watch(chatRepositoryProvider).conversations();
});
