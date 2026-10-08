import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/models/models.dart';
import '../../../core/providers/core_providers.dart';

class AccountRepository {
  AccountRepository(this.api);
  final ApiClient api;

  Future<MeStats> stats() async => MeStats.fromJson(await api.get('/users/me/stats'));

  Future<List<Transaction>> transactions() async =>
      asList(asJson(await api.get('/users/me/transactions'))['items'], Transaction.fromJson);
}

final accountRepositoryProvider = Provider<AccountRepository>((ref) => AccountRepository(ref.watch(apiClientProvider)));

/// Statisticile utilizatorului curent; se reîmprospătează la 30 s
/// (alimentează și badge-ul de mesaje necitite din bara de jos).
final meStatsProvider = FutureProvider<MeStats?>((ref) async {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return null;
  final timer = Timer(const Duration(seconds: 30), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return ref.watch(accountRepositoryProvider).stats();
});

final transactionsProvider = FutureProvider.autoDispose<List<Transaction>>((ref) async {
  // Depinde de utilizator: altfel rămân tranzacțiile contului anterior (tab-ul Cont rămâne montat).
  if (ref.watch(currentUserIdProvider) == null) return const [];
  return ref.watch(accountRepositoryProvider).transactions();
});
