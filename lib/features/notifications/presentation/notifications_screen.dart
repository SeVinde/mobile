import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/tokens.dart';
import '../../../core/format/format.dart';
import '../../../core/models/models.dart';
import '../../../core/ui/svg_icon.dart';
import '../../../core/ui/widgets.dart';
import '../data/notifications_repository.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  final List<AppNotification> _items = [];
  int _page = 0;
  int _total = 0;
  bool _loading = true;
  bool _more = false;
  Object? _error;

  NotificationsRepository get _repo => ref.read(notificationsRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await _repo.list(page: 1);
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(res.page.items);
        _page = 1;
        _total = res.page.total;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadMore() async {
    if (_more) return;
    setState(() => _more = true);
    try {
      final res = await _repo.list(page: _page + 1);
      if (!mounted) return;
      setState(() {
        _items.addAll(res.page.items);
        _page = res.page.page;
        _total = res.page.items.isEmpty ? _items.length : res.page.total;
      });
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _more = false);
    }
  }

  Future<void> _readAll() async {
    try {
      await _repo.markAllRead();
      if (!mounted) return;
      setState(() {
        for (var i = 0; i < _items.length; i++) {
          _items[i] = _items[i].markRead();
        }
      });
      ref.invalidate(unreadNotificationsProvider);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  void _open(int i) {
    final n = _items[i];
    if (!n.isRead) {
      setState(() => _items[i] = n.markRead());
      _repo.markRead(n.id).then((_) => ref.invalidate(unreadNotificationsProvider)).catchError((_) {});
    }
    final d = n.data;
    final conv = asIntOrNull(d['conversation_id']);
    final listing = asIntOrNull(d['listing_id']);
    if (conv != null) {
      context.push('/conv/$conv');
    } else if (n.type == 'saved_search' || d['saved_search_id'] != null) {
      context.go('/favs?tab=searches');
    } else if (listing != null) {
      context.push('/listing/$listing');
    }
  }

  List<String> _icon(String type) => switch (type) {
        'offer' => Ic.offers,
        'message' => Ic.chat,
        'saved_search' => Ic.bell,
        'listing' => Ic.listings,
        _ => Ic.help,
      };

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final hasUnread = _items.any((n) => !n.isRead);
    return Scaffold(
      backgroundColor: tk.bg,
      body: Column(children: [
        BackHeader(
          title: 'Notificări',
          trailing: hasUnread
              ? Tap(
                  onTap: _readAll,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text('Citește tot', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: tk.acc)),
                  ),
                )
              : null,
        ),
        ExpandedBelowHeader(
          child: RefreshIndicator(
            color: tk.acc,
            onRefresh: _load,
            child: Builder(builder: (context) {
              if (_loading && _items.isEmpty) return ListView(children: const [SkeletonList(count: 5, thumb: Size(36, 36))]);
              if (_error != null && _items.isEmpty) return ListView(children: [ErrorView(error: _error!, onRetry: _load)]);
              if (_items.isEmpty) {
                return ListView(children: const [
                  EmptyView(icon: Ic.bell, title: 'Nicio notificare', subtitle: 'Aici apar ofertele, mesajele și anunțurile noi din căutările salvate.'),
                ]);
              }
              return ListView.builder(
                itemCount: _items.length + 1,
                itemBuilder: (_, i) {
                  if (i == _items.length) {
                    return _items.length < _total
                        ? Padding(
                            padding: const EdgeInsets.all(16),
                            child: Center(
                              child: SizedBox(
                                width: 180,
                                child: PillButton(label: 'Încarcă mai multe', height: 40, fontSize: 14, kind: PillKind.outline, loading: _more, onTap: _loadMore),
                              ),
                            ),
                          )
                        : const SizedBox(height: 24);
                  }
                  final n = _items[i];
                  return Tap(
                    onTap: () => _open(i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(color: n.isRead ? tk.surf : tk.soft.withValues(alpha: 0.45), border: Border(bottom: BorderSide(color: tk.line))),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(
                          width: 36,
                          height: 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: tk.soft, shape: BoxShape.circle),
                          child: SvgIcon(_icon(n.type), size: 18, color: tk.acc),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(n.title, style: TextStyle(fontSize: 14, fontWeight: n.isRead ? FontWeight.w500 : FontWeight.w700, color: tk.ink)),
                            if (n.body.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(n.body, style: TextStyle(fontSize: 13, color: tk.mute, height: 1.35)),
                            ],
                            if (n.createdAt != null) ...[
                              const SizedBox(height: 4),
                              Text(relativeTime(n.createdAt!), style: TextStyle(fontSize: 11, color: tk.mute)),
                            ],
                          ]),
                        ),
                        if (!n.isRead) ...[
                          const SizedBox(width: 8),
                          Container(width: 8, height: 8, margin: const EdgeInsets.only(top: 6), decoration: BoxDecoration(color: tk.acc, shape: BoxShape.circle)),
                        ],
                      ]),
                    ),
                  );
                },
              );
            }),
          ),
        ),
      ]),
    );
  }
}
