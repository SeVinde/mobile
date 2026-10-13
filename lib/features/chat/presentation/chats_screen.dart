import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/shell.dart';
import '../../../app/tokens.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/format/format.dart';
import '../../../core/models/models.dart';
import '../../../core/ui/svg_icon.dart';
import '../../../core/ui/widgets.dart';
import '../../listing/presentation/widgets/listing_cards.dart';
import '../data/chat_repository.dart';
import 'chat_logic.dart';

class ChatsScreen extends ConsumerStatefulWidget {
  const ChatsScreen({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  ConsumerState<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends ConsumerState<ChatsScreen> {
  late int _tab = widget.initialTab;
  bool _searching = false;
  final _q = TextEditingController();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && TickerMode.valuesOf(context).enabled) ref.invalidate(conversationsProvider);
    });
  }

  @override
  void didUpdateWidget(covariant ChatsScreen old) {
    super.didUpdateWidget(old);
    if (old.initialTab != widget.initialTab) _tab = widget.initialTab;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final myId = ref.watch(currentUserIdProvider);
    final async = ref.watch(conversationsProvider);
    final all = async.value ?? const <Conversation>[];
    final buy = all.where((c) => c.role == 'buy').toList();
    final sell = all.where((c) => c.role == 'sell').toList();
    final q = _q.text.trim().toLowerCase();
    final list = (_tab == 0 ? buy : sell)
        .where((c) => q.isEmpty || (c.otherUser?.name.toLowerCase().contains(q) ?? false) || c.listing.title.toLowerCase().contains(q))
        .toList();

    return Scaffold(
      backgroundColor: tk.bg,
      body: Column(children: [
        Container(
          padding: EdgeInsets.only(top: topInset(context)),
          decoration: BoxDecoration(color: tk.surf, border: Border(bottom: BorderSide(color: tk.line))),
          child: Column(children: [
            SizedBox(
              height: 48,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
                child: Row(children: [
                  Expanded(
                    child: _searching
                        ? TextField(
                            controller: _q,
                            autofocus: true,
                            onChanged: (_) => setState(() {}),
                            style: TextStyle(fontSize: 17, color: tk.ink),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              hintText: 'Caută după nume sau anunț',
                              hintStyle: TextStyle(color: tk.mute, fontSize: 17),
                            ),
                          )
                        : const LargeTitle('Mesaje'),
                  ),
                  Tap(
                    onTap: () => setState(() {
                      _searching = !_searching;
                      if (!_searching) _q.clear();
                    }),
                    semanticLabel: _searching ? 'Închide căutarea' : 'Caută în mesaje',
                    child: SizedBox(
                      width: 40,
                      height: 40,
                      child: Center(child: SvgIcon(_searching ? Ic.close : Ic.search, size: 20, color: tk.ink)),
                    ),
                  ),
                ]),
              ),
            ),
            UnderlineTabs(
              labels: ['Cumpăr (${buy.length})', 'Vând (${sell.length})'],
              index: _tab,
              dots: {if (buy.any((c) => c.unreadCount > 0)) 0, if (sell.any((c) => c.unreadCount > 0)) 1},
              onChanged: (i) => setState(() => _tab = i),
            ),
          ]),
        ),
        ExpandedBelowHeader(
          child: RefreshIndicator(
            color: tk.acc,
            onRefresh: () => ref.refresh(conversationsProvider.future).catchError((_) => <Conversation>[]),
            child: Builder(builder: (context) {
              final pad = EdgeInsets.only(bottom: navBarClearance(context));
              if (async.isLoading && !async.hasValue) {
                return ListView(padding: pad, children: const [SkeletonList(count: 4, thumb: Size(52, 52))]);
              }
              if (async.hasError && !async.hasValue) {
                return ListView(padding: pad, children: [ErrorView(error: async.error!, onRetry: () => ref.invalidate(conversationsProvider))]);
              }
              if (list.isEmpty) {
                return ListView(padding: pad, children: [
                  EmptyView(
                    icon: Ic.chat,
                    title: q.isNotEmpty ? 'Nicio conversație găsită' : (_tab == 0 ? 'Nicio conversație de cumpărare' : 'Nicio conversație de vânzare'),
                    subtitle: q.isNotEmpty
                        ? null
                        : _tab == 0
                            ? 'Scrie unui vânzător sau fă o ofertă de pe pagina unui anunț.'
                            : 'Când cineva îți scrie despre un anunț, conversația apare aici.',
                  ),
                ]);
              }
              return ListView.builder(
                padding: pad,
                itemCount: list.length,
                itemBuilder: (_, i) => _ChatRow(conv: list[i], myId: myId),
              );
            }),
          ),
        ),
      ]),
    );
  }
}

class _ChatRow extends StatelessWidget {
  const _ChatRow({required this.conv, required this.myId});
  final Conversation conv;
  final int? myId;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final c = conv;
    final badge = chatBadgeOf(c, myId);
    final unread = c.unreadCount > 0;
    final weight = unread || (badge?.hot ?? false) ? FontWeight.w600 : FontWeight.w400;
    final time = c.lastMessageAt ?? c.lastMessage?.createdAt;
    return Tap(
      onTap: () => context.push('/conv/${c.id}'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(color: tk.surf, border: Border(bottom: BorderSide(color: tk.line))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ListingPhoto(url: c.listing.coverUrl, seed: c.listing.id, radius: 12, width: 52, height: 52),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text(c.otherUser?.name ?? 'Utilizator',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: weight, color: tk.ink)),
                ),
                const SizedBox(width: 8),
                if (time != null) Text(shortTime(time), style: TextStyle(fontSize: 12, color: tk.mute)),
              ]),
              const SizedBox(height: 2),
              Text('${c.listing.title} · ${priceLabelOf(c.listing)}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: tk.mute)),
              const SizedBox(height: 2),
              Row(children: [
                if (badge != null) ...[
                  Tag(badge.label, bg: badge.hot ? tk.soft : tk.okSoft, fg: badge.hot ? tk.acc : tk.ok),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(lastLineOf(c, myId),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: weight, color: tk.ink)),
                ),
                if (unread) ...[
                  const SizedBox(width: 6),
                  Container(
                    constraints: const BoxConstraints(minWidth: 18),
                    height: 18,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: tk.acc, borderRadius: BorderRadius.circular(9)),
                    child: Text('${c.unreadCount}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: tk.accInk)),
                  ),
                ],
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
