import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/models.dart';
import '../../../core/ui/widgets.dart';
import '../../listing/presentation/report_sheet.dart';
import '../data/users_repository.dart';

/// Confirmare + `POST /users/:id/block` + toast. Întoarce `true` la succes.
Future<bool> blockUserFlow(BuildContext context, WidgetRef ref, User user) async {
  final ok = await confirmDialog(
    context,
    title: 'Blochezi utilizatorul?',
    message: '${user.name} nu îți va mai putea trimite mesaje sau oferte și nici tu nu îl vei putea contacta. '
        'Poți debloca oricând din Cont › Utilizatori blocați.',
    confirm: 'Blochează',
    danger: true,
  );
  if (!ok || !context.mounted) return false;
  try {
    await ref.read(usersRepositoryProvider).block(user.id);
    ref.invalidate(blockedUsersProvider);
    if (context.mounted) showToast(context, 'L-ai blocat pe ${user.name}.');
    return true;
  } catch (e) {
    if (context.mounted) showError(context, e);
    return false;
  }
}

/// Confirmare + `DELETE /users/:id/block` + toast. Întoarce `true` la succes.
Future<bool> unblockUserFlow(BuildContext context, WidgetRef ref, User user, {bool confirm = true}) async {
  if (confirm) {
    final ok = await confirmDialog(
      context,
      title: 'Deblochezi utilizatorul?',
      message: '${user.name} îți va putea trimite din nou mesaje și oferte.',
      confirm: 'Deblochează',
    );
    if (!ok || !context.mounted) return false;
  }
  try {
    await ref.read(usersRepositoryProvider).unblock(user.id);
    ref.invalidate(blockedUsersProvider);
    if (context.mounted) showToast(context, 'L-ai deblocat pe ${user.name}.');
    return true;
  } catch (e) {
    if (context.mounted) showError(context, e);
    return false;
  }
}

/// Sheet „Raportează utilizatorul” (`POST /users/:id/report`).
Future<void> showUserReportSheet(BuildContext context, int userId) => showGenericReportSheet(
      context,
      title: 'Raportează utilizatorul',
      reasons: userReportReasons,
      submit: (ref, reason, details) => ref.read(usersRepositoryProvider).report(userId, reason: reason, details: details),
    );
