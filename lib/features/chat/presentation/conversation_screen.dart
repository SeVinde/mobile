import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/tokens.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/format/format.dart';
import '../../../core/models/models.dart';
import '../../../core/ui/svg_icon.dart';
import '../../../core/ui/widgets.dart';
import '../../account/data/account_repository.dart';
import '../../listing/data/listing_providers.dart';
import '../../listing/presentation/mark_sold_sheet.dart';
import '../../listing/presentation/report_sheet.dart';
import '../../listing/presentation/widgets/listing_cards.dart';
import '../../seller/presentation/block_actions.dart';
import '../data/chat_repository.dart';
import 'chat_logic.dart';
import 'offer_sheet.dart';

/// Intervalul de polling pentru mesaje noi (cât timp ecranul e vizibil).
const chatPollInterval = Duration(seconds: 4);

class ConversationScreen extends ConsumerStatefulWidget {
  const ConversationScreen({super.key, required this.id, this.openOffer = false});
  final int id;
  final bool openOffer;

  @override
  ConsumerState<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends ConsumerState<ConversationScreen> with WidgetsBindingObserver {
  Conversation? _conv;
  List<Message> _msgs = [];
  bool _loading = true;
  Object? _error;
  bool _sending = false;
  bool _polling = false;
  bool _hasOlder = false;
  bool _loadingOlder = false;
  Timer? _timer;
  AppLifecycleState _life = AppLifecycleState.resumed;
  final _draft = TextEditingController();
  final Set<int> _busyOffers = {};
  late final ProviderContainer _container;

  ChatRepository get _repo => ref.read(chatRepositoryProvider);
  int? get _myId => ref.read(currentUserIdProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _container = ProviderScope.containerOf(context, listen: false);
    _draft.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _draft.dispose();
    // La ieșire: lista de conversații și badge-ul de necitite se actualizează.
    final container = _container;
    Future.microtask(() {
      container.invalidate(conversationsProvider);
      container.invalidate(meStatsProvider);
    });
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _life = state;
    if (state == AppLifecycleState.resumed) _poll();
  }

  bool get _visible => mounted && _life == AppLifecycleState.resumed && (ModalRoute.of(context)?.isCurrent ?? true);

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([_repo.get(widget.id), _repo.messagePage(widget.id)]);
      if (!mounted) return;
      final page = results[1] as ({List<Message> items, bool hasMore});
      setState(() {
        _conv = results[0] as Conversation;
        _msgs = applyCounterRule(_sorted(page.items));
        _hasOlder = page.hasMore;
        _loading = false;
      });
      _markRead();
      _timer?.cancel();
      _timer = Timer.periodic(chatPollInterval, (_) => _poll());
      if (widget.openOffer) WidgetsBinding.instance.addPostFrameCallback((_) => _makeOffer());
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  /// Mesajele mai vechi (`before_id` = primul mesaj încărcat).
  Future<void> _loadOlder() async {
    if (_loadingOlder || _msgs.isEmpty) return;
    setState(() => _loadingOlder = true);
    try {
      final page = await _repo.messagePage(widget.id, beforeId: _msgs.first.id);
      if (!mounted) return;
      setState(() {
        final known = {for (final m in _msgs) m.id};
        _msgs = _sorted([...page.items.where((m) => !known.contains(m.id)), ..._msgs]);
        _hasOlder = page.hasMore;
      });
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _loadingOlder = false);
    }
  }

  List<Message> _sorted(List<Message> m) => [...m]..sort((a, b) => a.id.compareTo(b.id));

  void _markRead() {
    _repo.markRead(widget.id).then((_) => ref.invalidate(meStatsProvider)).catchError((_) {});
  }

  /// Mesaje noi (`after_id`) + starea conversației (oferte acceptate/refuzate de celălalt).
  Future<void> _poll() async {
    if (_polling || _conv == null || !_visible) return;
    _polling = true;
    try {
      final lastId = _msgs.isEmpty ? null : _msgs.last.id;
      final results = await Future.wait([_repo.messages(widget.id, afterId: lastId), _repo.get(widget.id)]);
      if (!mounted) return;
      final fresh = (results[0] as List<Message>).where((m) => !_msgs.any((x) => x.id == m.id)).toList();
      final conv = results[1] as Conversation;
      // Ofertele mele/ale celuilalt încă „pending” local pot fi fost refuzate/acceptate
      // între timp (mesajul de sistem e nou, oferta e veche): reîncărcăm statusurile reale.
      Map<int, Offer> updated = const {};
      if (fresh.isNotEmpty && _msgs.any((m) => m.isOffer && m.offer!.isPending)) {
        final latest = await _repo.messages(widget.id);
        updated = {for (final m in latest) if (m.offer != null) m.offer!.id: m.offer!};
      }
      if (!mounted) return;
      setState(() {
        if (updated.isNotEmpty) {
          _msgs = [for (final m in _msgs) (m.offer != null && updated[m.offer!.id] != null) ? m.withOffer(updated[m.offer!.id]!) : m];
        }
        _conv = conv;
        if (fresh.isNotEmpty) _msgs = applyCounterRule(_sorted([..._msgs, ...fresh]));
        _patchOffer(conv.lastOffer);
      });
      if (fresh.any((m) => !isMineMsg(m, _myId))) _markRead();
    } catch (_) {
      // Polling silențios; următoarea încercare peste 4 s.
    } finally {
      _polling = false;
    }
  }

  /// Eroare la trimitere: toast; la `blocked` comută bara de jos pe banner.
  void _actionError(Object e) {
    if (!mounted) return;
    showError(context, e);
    final c = _conv;
    if (e is ApiException && e.isBlocked && c != null && !c.isContactBlocked) {
      setState(() => _conv = c.copyWith(blockedByOther: true));
    }
  }

  Future<void> _toggleBlock() async {
    final c = _conv;
    final other = c?.otherUser;
    if (c == null || other == null) return;
    final ok = c.isBlocked ? await unblockUserFlow(context, ref, other) : await blockUserFlow(context, ref, other);
    if (!ok || !mounted) return;
    setState(() => _conv = (_conv ?? c).copyWith(isBlocked: !c.isBlocked));
    // Starea reală (inclusiv `blocked_by_other`) vine de la server.
    try {
      final fresh = await _repo.get(widget.id);
      if (mounted) setState(() => _conv = fresh);
    } catch (_) {}
  }

  void _patchOffer(Offer? o) {
    if (o == null) return;
    _msgs = [for (final m in _msgs) (m.offer?.id == o.id) ? m.withOffer(o) : m];
  }

  Future<void> _send() async {
    final text = _draft.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final m = await _repo.send(widget.id, text);
      if (!mounted) return;
      _draft.clear();
      setState(() {
        if (!_msgs.any((x) => x.id == m.id)) _msgs = _sorted([..._msgs, m]);
      });
    } catch (e) {
      _actionError(e);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _makeOffer() async {
    final c = _conv;
    if (c == null) return;
    final amount = await showOfferSheet(context, askPrice: c.listing.price, currency: c.listing.currency, toSeller: !c.isSeller);
    if (amount == null || !mounted) return;
    try {
      await _repo.makeOffer(c.id, amount);
      await _poll();
    } catch (e) {
      _actionError(e);
    }
  }

  Future<void> _offerAction(Offer o, String action) async {
    if (_busyOffers.contains(o.id)) return;
    double? amount;
    if (action == 'counter') {
      amount = await showOfferSheet(
        context,
        title: 'Contraofertă',
        askLabel: 'Oferta primită',
        askPrice: o.amount,
        currency: o.currency,
        start: _conv == null ? null : ((o.amount + _conv!.listing.price) / 2 / 10).round() * 10.0,
        toSeller: !(_conv?.isSeller ?? false),
      );
      if (amount == null) return;
    }
    setState(() => _busyOffers.add(o.id));
    try {
      final updated = switch (action) {
        'accept' => await _repo.accept(o.id),
        'decline' => await _repo.decline(o.id),
        _ => await _repo.counter(o.id, amount!),
      };
      if (!mounted) return;
      setState(() => _patchOffer(updated.id == o.id ? updated : o.copyWith(status: 'countered')));
      if (action == 'accept') ref.invalidate(listingProvider(o.listingId));
      await _poll();
    } catch (e) {
      _actionError(e);
    } finally {
      if (mounted) setState(() => _busyOffers.remove(o.id));
    }
  }

  void _menu() {
    final c = _conv;
    if (c == null) return;
    final tk = context.tk;
    showSvSheet<void>(
      context,
      builder: (ctx) {
        Widget item(String label, List<String> icon, VoidCallback onTap, {bool danger = false}) => Tap(
              onTap: () {
                Navigator.of(ctx).pop();
                onTap();
              },
              child: Container(
                height: 52,
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: tk.line))),
                child: Row(children: [
                  SvgIcon(icon, size: 20, color: danger ? tk.danger : tk.mute),
                  const SizedBox(width: 12),
                  Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, color: danger ? tk.danger : tk.ink))),
                ]),
              ),
            );
        return Column(children: [
          item('Vezi anunțul', Ic.listings, () => context.push('/listing/${c.listing.id}')),
          if (c.otherUser != null) item('Vezi profilul', Ic.user, () => context.push('/seller/${c.otherUser!.id}')),
          if (c.isSeller && c.status != 'sold')
            item('Marchează vândut', Ic.tag, () async {
              if (await markListingSold(context, ref, c.listing)) _poll();
            }),
          if (c.otherUser != null)
            c.isBlocked
                ? item('Deblochează utilizatorul', Ic.lock, _toggleBlock)
                : item('Blochează utilizatorul', Ic.lock, _toggleBlock, danger: true),
          // Nu îți poți raporta propriul anunț (backend: 403).
          if (!c.isSeller) item('Raportează', Ic.flag, () => showReportSheet(context, c.listing.id), danger: true),
        ]);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final c = _conv;
    return Scaffold(
      backgroundColor: tk.bg,
      body: Column(children: [
        _header(context, c),
        Expanded(
          child: _loading
              ? const Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4)))
              : _error != null
                  ? Center(child: ErrorView(error: _error!, onRetry: _load))
                  : _messages(context, c!),
        ),
        if (c != null) c.isContactBlocked ? _blockedBanner(context, c) : _composer(context, c),
      ]),
    );
  }

  Widget _header(BuildContext context, Conversation? c) {
    final tk = context.tk;
    final other = c?.otherUser;
    final resp = responseLabels(other?.stats.responseTimeLabel);
    final st = c == null
        ? null
        : convStatusOf(
            conversationStatus: c.status,
            role: c.role,
            listingStatus: c.listing.status,
            lastOffer: _lastOffer ?? c.lastOffer,
            myId: _myId,
          );
    return Container(
      padding: EdgeInsets.only(top: topInset(context)),
      decoration: BoxDecoration(color: tk.surf, border: Border(bottom: BorderSide(color: tk.line))),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 8, 8),
          child: Row(children: [
            Tap(
              onTap: () => context.canPop() ? context.pop() : context.go('/chats'),
              semanticLabel: 'Înapoi',
              child: SizedBox(width: 40, height: 44, child: Center(child: SvgIcon(Ic.back, size: 22, strokeWidth: 2, color: tk.ink))),
            ),
            const SizedBox(width: 8),
            if (other != null)
              Tap(
                onTap: () => context.push('/seller/${other.id}'),
                child: Avatar(name: other.name, url: other.avatarUrl, size: 36),
              ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(other?.name ?? 'Conversație', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: tk.ink)),
                if (other != null)
                  Text(
                    '★ ${other.stats.reviewsCount == 0 ? '–' : fmtDecimal(other.stats.rating)} · ${resp.long}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: tk.mute),
                  ),
              ]),
            ),
            Tap(
              onTap: _menu,
              semanticLabel: 'Mai multe opțiuni',
              child: SizedBox(width: 40, height: 40, child: Center(child: SvgIcon(Ic.moreDots, size: 22, strokeWidth: 2.4, color: tk.ink))),
            ),
          ]),
        ),
        if (c != null)
          Tap(
            onTap: () => context.push('/listing/${c.listing.id}'),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(color: tk.surf2, border: Border(top: BorderSide(color: tk.line))),
              child: Row(children: [
                ListingPhoto(url: c.listing.coverUrl, seed: c.listing.id, radius: 8, width: 40, height: 40),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c.listing.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: tk.ink)),
                    Text(priceLabelOf(c.listing), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: tk.ink, fontFeatures: tabular)),
                  ]),
                ),
                const SizedBox(width: 8),
                if (st != null)
                  Tag(st.label,
                      bg: st.positive ? tk.okSoft : tk.soft,
                      fg: st.positive ? tk.ok : tk.acc,
                      radius: 8,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2)),
              ]),
            ),
          ),
      ]),
    );
  }

  Offer? get _lastOffer {
    for (var i = _msgs.length - 1; i >= 0; i--) {
      if (_msgs[i].isOffer) return _msgs[i].offer;
    }
    return null;
  }

  Widget _messages(BuildContext context, Conversation c) {
    final tk = context.tk;
    final myId = _myId;
    // Construim lista cu separatoare de zi, apoi o inversăm (ListView reverse = lipit jos).
    final items = <Widget>[];
    String? lastDay;
    for (final m in _msgs) {
      final t = m.createdAt ?? DateTime.now();
      final day = dayLabel(t);
      if (day != lastDay) {
        items.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Center(child: Text(day, style: TextStyle(fontSize: 11, color: tk.mute, fontWeight: FontWeight.w500))),
        ));
        lastDay = day;
      }
      items.add(_bubble(context, c, m, isMineMsg(m, myId)));
    }
    if (_msgs.isEmpty) {
      return ListView(padding: const EdgeInsets.all(16), children: [
        EmptyView(
          icon: Ic.chat,
          title: 'Începe conversația',
          subtitle: c.isSeller ? 'Răspunde cumpărătorului.' : 'Întreabă de disponibilitate sau fă o ofertă.',
        ),
      ]);
    }
    if (_hasOlder) {
      items.insert(
        0,
        Center(
          child: _loadingOlder
              ? const Padding(padding: EdgeInsets.all(8), child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))
              : TextButton(
                  onPressed: _loadOlder,
                  child: Text('Mesaje mai vechi', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: tk.acc)),
                ),
        ),
      );
    }
    final rev = items.reversed.toList();
    return ListView.separated(
      reverse: true,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      itemCount: rev.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) => rev[i],
    );
  }

  Widget _bubble(BuildContext context, Conversation c, Message m, bool mine) {
    final tk = context.tk;
    final time = m.createdAt == null ? '' : hhmm(m.createdAt!);
    if (m.type == 'system' || (m.senderId == null && !m.isOffer)) {
      return Column(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: tk.okSoft, borderRadius: BorderRadius.circular(8)),
          child: Text(m.text, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: tk.ok)),
        ),
        const SizedBox(height: 2),
        Text(time, style: TextStyle(fontSize: 10, color: tk.mute)),
      ]);
    }
    Widget body;
    if (m.isOffer) {
      final o = m.offer!;
      final pendingForMe = !mine && o.isPending;
      final border = o.status == 'accepted' ? tk.ok : (pendingForMe ? tk.acc : tk.line);
      final stColor = o.status == 'accepted' ? tk.ok : (o.status == 'declined' ? tk.danger : tk.mute);
      final busy = _busyOffers.contains(o.id);
      body = Container(
        width: 240,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: tk.surf, borderRadius: BorderRadius.circular(14), border: Border.all(color: border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(offerKindLabel(mine: mine, role: c.role),
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.4, color: tk.mute)),
              const SizedBox(height: 2),
              Text(offerAmountLabel(o), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, fontFeatures: tabular, color: tk.ink)),
              const SizedBox(height: 2),
              Text(offerStatusLabel(o, mine: mine), style: TextStyle(fontSize: 12, color: stColor, fontWeight: FontWeight.w500)),
            ]),
          ),
          if (pendingForMe) ...[
            Container(
              decoration: BoxDecoration(border: Border(top: BorderSide(color: tk.line))),
              child: Row(children: [
                Expanded(
                  child: Tap(
                    onTap: busy ? null : () => _offerAction(o, 'decline'),
                    child: Container(
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(border: Border(right: BorderSide(color: tk.line))),
                      child: Text('Refuză', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: tk.ink)),
                    ),
                  ),
                ),
                Expanded(
                  child: Tap(
                    onTap: busy ? null : () => _offerAction(o, 'accept'),
                    child: Container(
                      height: 40,
                      alignment: Alignment.center,
                      color: tk.acc,
                      child: busy
                          ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: tk.accInk))
                          : Text('Acceptă', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: tk.accInk)),
                    ),
                  ),
                ),
              ]),
            ),
            Tap(
              onTap: busy ? null : () => _offerAction(o, 'counter'),
              child: Container(
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(border: Border(top: BorderSide(color: tk.line))),
                child: Text('Contraofertă', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: tk.acc)),
              ),
            ),
          ],
        ]),
      );
    } else {
      body = ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: mine ? tk.acc : tk.surf,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: mine ? tk.acc : tk.line),
          ),
          child: Text(m.text, style: TextStyle(fontSize: 14, height: 1.4, color: mine ? tk.accInk : tk.ink)),
        ),
      );
    }
    return Column(
      crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        body,
        const SizedBox(height: 2),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: Text(time, style: TextStyle(fontSize: 10, color: tk.mute))),
      ],
    );
  }

  /// Înlocuiește bara de scriere când unul dintre participanți l-a blocat pe celălalt.
  Widget _blockedBanner(BuildContext context, Conversation c) {
    final tk = context.tk;
    final mine = c.isBlocked;
    return Container(
      key: const Key('blocked-banner'),
      padding: EdgeInsets.fromLTRB(16, 12, 12, bottomPad(context)),
      decoration: BoxDecoration(color: tk.surf2, border: Border(top: BorderSide(color: tk.line))),
      child: Row(children: [
        SvgIcon(Ic.lock, size: 18, color: tk.mute),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(mine ? 'Ai blocat acest utilizator' : 'Nu poți contacta acest utilizator',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: tk.ink)),
            const SizedBox(height: 2),
            Text(mine ? 'Nu mai puteți schimba mesaje sau oferte.' : 'Mesajele și ofertele nu mai pot fi trimise.',
                style: TextStyle(fontSize: 12, color: tk.mute)),
          ]),
        ),
        if (mine) ...[
          const SizedBox(width: 8),
          SizedBox(
            width: 120,
            child: PillButton(label: 'Deblochează', height: 38, fontSize: 13, kind: PillKind.accentOutline, onTap: _toggleBlock),
          ),
        ],
      ]),
    );
  }

  Widget _composer(BuildContext context, Conversation c) {
    final tk = context.tk;
    final canSend = _draft.text.trim().isNotEmpty && !_sending;
    return Container(
      padding: EdgeInsets.fromLTRB(10, 8, 10, MediaQuery.viewInsetsOf(context).bottom > 0 ? 8 : bottomPad(context)),
      decoration: BoxDecoration(color: tk.surf, border: Border(top: BorderSide(color: tk.line))),
      child: Row(children: [
        Tap(
          onTap: c.status == 'sold' ? null : _makeOffer,
          child: Opacity(
            opacity: c.status == 'sold' ? 0.4 : 1,
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: tk.acc)),
              child: Text('Ofertă', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: tk.acc)),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: SizedBox(
            height: 40,
            child: TextField(
              controller: _draft,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              style: TextStyle(fontSize: 14, color: tk.ink),
              decoration: InputDecoration(
                hintText: 'Scrie un mesaj',
                hintStyle: TextStyle(fontSize: 14, color: tk.mute),
                filled: true,
                fillColor: tk.surf2,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: tk.line)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: tk.line)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: tk.acc)),
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Tap(
          onTap: canSend ? _send : null,
          semanticLabel: 'Trimite',
          child: Opacity(
            opacity: canSend || _sending ? 1 : 0.6,
            child: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: tk.acc, borderRadius: BorderRadius.circular(12)),
              child: _sending
                  ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: tk.accInk))
                  : SvgIcon(Ic.send, size: 18, strokeWidth: 2, color: tk.accInk),
            ),
          ),
        ),
      ]),
    );
  }
}
