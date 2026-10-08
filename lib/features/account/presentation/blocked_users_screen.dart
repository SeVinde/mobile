import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/tokens.dart';
import '../../../core/models/models.dart';
import '../../../core/ui/svg_icon.dart';
import '../../../core/ui/widgets.dart';
import '../../seller/data/users_repository.dart';
import '../../seller/presentation/block_actions.dart';

/// Cont › Setări › Utilizatori blocați (`GET /users/me/blocks`).
class BlockedUsersScreen extends ConsumerStatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  ConsumerState<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends ConsumerState<BlockedUsersScreen> {
  final Set<int> _busy = {};

  Future<void> _unblock(User u) async {
    setState(() => _busy.add(u.id));
    await unblockUserFlow(context, ref, u);
    if (mounted) setState(() => _busy.remove(u.id));
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final blocks = ref.watch(blockedUsersProvider);
    return Scaffold(
      backgroundColor: tk.bg,
      body: Column(children: [
        const BackHeader(title: 'Utilizatori blocați'),
        ExpandedBelowHeader(
          child: RefreshIndicator(
            color: tk.acc,
            onRefresh: () => ref.refresh(blockedUsersProvider.future).catchError((_) => <User>[]),
            child: blocks.when(
              loading: () => ListView(padding: const EdgeInsets.all(16), children: const [SkeletonList(count: 3, thumb: Size(40, 40))]),
              error: (e, _) => ListView(children: [ErrorView(error: e, onRetry: () => ref.invalidate(blockedUsersProvider))]),
              data: (items) => items.isEmpty
                  ? ListView(children: const [
                      EmptyView(
                        icon: Ic.lock,
                        title: 'Niciun utilizator blocat',
                        subtitle: 'Poți bloca pe cineva din conversație sau din profilul lui. '
                            'Utilizatorii blocați nu îți pot trimite mesaje sau oferte.',
                      ),
                    ])
                  : ListView(
                      padding: EdgeInsets.fromLTRB(0, 8, 0, bottomPad(context) + 16),
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                          child: Text(
                            'Utilizatorii blocați nu îți pot trimite mesaje sau oferte, iar tu nu îi poți contacta.',
                            style: TextStyle(fontSize: 13, color: tk.mute, height: 1.4),
                          ),
                        ),
                        Section(
                          child: Column(children: [
                            for (final (i, u) in items.indexed)
                              Container(
                                key: ValueKey('blocked-${u.id}'),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: tk.line))),
                                child: Row(children: [
                                  Tap(
                                    onTap: () => context.push('/seller/${u.id}'),
                                    child: Avatar(name: u.name, url: u.avatarUrl, size: 40),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text(u.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: tk.ink)),
                                      if (u.city != null)
                                        Text(u.city!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: tk.mute)),
                                    ]),
                                  ),
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    width: 118,
                                    child: PillButton(
                                      label: 'Deblochează',
                                      height: 36,
                                      fontSize: 13,
                                      kind: PillKind.accentOutline,
                                      loading: _busy.contains(u.id),
                                      onTap: _busy.contains(u.id) ? null : () => _unblock(u),
                                    ),
                                  ),
                                ]),
                              ),
                          ]),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ]),
    );
  }
}
