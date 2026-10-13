import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/models/models.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/auth/auth_controller.dart';

class NotificationsPage {
  const NotificationsPage({required this.page, required this.unreadCount});
  final PageResult<AppNotification> page;
  final int unreadCount;
}

class NotificationsRepository {
  NotificationsRepository(this.api);
  final ApiClient api;

  Future<NotificationsPage> list({int page = 1}) async {
    final raw = await api.get('/notifications', query: {'page': page, 'per_page': 50});
    final p = PageResult.fromJson(raw, AppNotification.fromJson);
    return NotificationsPage(page: p, unreadCount: asInt(asJson(raw)['unread_count'], p.items.where((n) => !n.isRead).length));
  }

  Future<void> markRead(int id) => api.post('/notifications/$id/read');

  Future<void> markAllRead() => api.post('/notifications/read-all');
}

final notificationsRepositoryProvider =
    Provider<NotificationsRepository>((ref) => NotificationsRepository(ref.watch(apiClientProvider)));

/// Numărul notificărilor necitite (pentru Cont).
final unreadNotificationsProvider = FutureProvider.autoDispose<int>((ref) async {
  if (ref.watch(currentUserIdProvider) == null) return 0;
  final page = await ref.watch(notificationsRepositoryProvider).list();
  return page.unreadCount;
});
