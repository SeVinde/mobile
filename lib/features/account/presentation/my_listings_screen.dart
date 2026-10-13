import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/tokens.dart';
import '../../../core/format/format.dart';
import '../../../core/models/models.dart';
import '../../../core/ui/svg_icon.dart';
import '../../../core/ui/widgets.dart';
import '../../listing/data/listing_providers.dart';
import '../../listing/data/listings_repository.dart';
import '../../listing/presentation/mark_sold_sheet.dart';
import '../../listing/presentation/widgets/listing_cards.dart';
import '../data/account_repository.dart';
import '../../publish/presentation/captcha_screen.dart';

const _filters = {'': 'Toate', 'active': 'Active', 'draft': 'Ciorne', 'reserved': 'Rezervate', 'sold': 'Vândute', 'expired': 'Expirate'};

class MyListingsScreen extends ConsumerStatefulWidget {
  const MyListingsScreen({super.key, this.initialStatus});
  final String? initialStatus;

  @override
  ConsumerState<MyListingsScreen> createState() => _MyListingsScreenState();
}

class _MyListingsScreenState extends ConsumerState<MyListingsScreen> {
  late String _status = _filters.containsKey(widget.initialStatus) ? widget.initialStatus! : '';

  void _refreshAll() {
    ref.invalidate(myListingsProvider);
    ref.invalidate(meStatsProvider);
  }

  Future<void> _setStatus(Listing l, String status, String done) async {
    try {
      String? token;
      if (status == 'active' && needsCaptchaToActivate(l)) {
        token = await requestCaptchaToken(context, ref);
        if (token == '') return;
      }
      await ref.read(listingsRepositoryProvider).setStatus(l.id, status, captchaToken: token);
      _refreshAll();
      ref.invalidate(listingProvider(l.id));
      if (mounted) showToast(context, done);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _delete(Listing l) async {
    final ok = await confirmDialog(context, title: 'Ștergi anunțul?', message: '„${l.title}” nu va mai fi vizibil.', confirm: 'Șterge', danger: true);
    if (!ok) return;
    try {
      await ref.read(listingsRepositoryProvider).delete(l.id);
      _refreshAll();
      if (mounted) showToast(context, 'Anunț șters.');
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  void _actions(Listing l) {
    final tk = context.tk;
    showSvSheet<void>(
      context,
      title: l.title,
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
                  Text(label, style: TextStyle(fontSize: 15, color: danger ? tk.danger : tk.ink)),
                ]),
              ),
            );
        return Column(children: [
          item('Vezi anunțul', Ic.eye, () => context.push('/listing/${l.id}')),
          if (l.status != 'sold') item('Editează', Ic.edit, () => context.push('/publish?id=${l.id}')),
          if (l.status == 'active' || l.status == 'reserved')
            item('Marchează vândut', Ic.tag, () async {
              if (await markListingSold(context, ref, l)) _refreshAll();
            }),
          if (l.status == 'active') item('Marchează rezervat', Ic.clock, () => _setStatus(l, 'reserved', 'Anunț marcat ca rezervat.')),
          if (l.status == 'reserved') item('Fă-l din nou disponibil', Ic.check, () => _setStatus(l, 'active', 'Anunțul este din nou disponibil.')),
          if (l.status == 'active') item('Dezactivează', Ic.lock, () => _setStatus(l, 'draft', 'Anunț dezactivat (mutat la ciorne).')),
          if (l.status == 'draft' || l.status == 'expired') item('Activează', Ic.check, () => _setStatus(l, 'active', 'Anunț activat.')),
          item('Șterge', Ic.trash, () => _delete(l), danger: true),
        ]);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final async = ref.watch(myListingsProvider);
    final all = async.value ?? const <Listing>[];
    final items = _status.isEmpty ? all : all.where((l) => l.status == _status).toList();
    return Scaffold(
      backgroundColor: tk.bg,
      body: Column(children: [
        BackHeader(
          title: 'Anunțurile mele',
          trailing: Tap(
            onTap: () => context.push('/publish'),
            semanticLabel: 'Anunț nou',
            child: SizedBox(width: 44, height: 44, child: Center(child: SvgIcon(Ic.plus, size: 20, strokeWidth: 2.2, color: tk.acc))),
          ),
          bottom: SizedBox(
            height: 50,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              children: [
                for (final e in _filters.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Tap(
                      onTap: () => setState(() => _status = e.key),
                      child: Container(
                        height: 30,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _status == e.key ? tk.soft : tk.surf,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(color: _status == e.key ? tk.acc : tk.line),
                        ),
                        child: Text(
                          async.hasValue ? '${e.value} (${e.key.isEmpty ? all.length : all.where((l) => l.status == e.key).length})' : e.value,
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _status == e.key ? tk.acc : tk.ink),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        ExpandedBelowHeader(
          child: RefreshIndicator(
            color: tk.acc,
            onRefresh: () => ref.refresh(myListingsProvider.future).catchError((_) => <Listing>[]),
            child: Builder(builder: (context) {
              if (async.isLoading && !async.hasValue) return ListView(children: const [SkeletonList(count: 4, thumb: Size(72, 60))]);
              if (async.hasError && !async.hasValue) {
                return ListView(children: [ErrorView(error: async.error!, onRetry: () => ref.invalidate(myListingsProvider))]);
              }
              if (items.isEmpty) {
                return ListView(children: [
                  EmptyView(
                    icon: Ic.listings,
                    title: _status.isEmpty ? 'Nu ai publicat niciun anunț' : 'Niciun anunț în „${_filters[_status]}”',
                    subtitle: _status.isEmpty ? 'Publică gratuit în mai puțin de două minute.' : null,
                    action: _status.isEmpty ? 'Publică un anunț' : null,
                    onAction: () => context.push('/publish'),
                  ),
                ]);
              }
              return ListView.builder(
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final l = items[i];
                  return Container(
                    decoration: BoxDecoration(color: tk.surf, border: Border(bottom: BorderSide(color: tk.line))),
                    child: CompactListingRow(
                      listing: l,
                      padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
                      status: ListingStatusTag(l.status),
                      onTap: () => context.push('/listing/${l.id}'),
                      trailing: Column(mainAxisSize: MainAxisSize.min, children: [
                        Tap(
                          onTap: () => _actions(l),
                          semanticLabel: 'Acțiuni',
                          child: SizedBox(width: 40, height: 36, child: Center(child: SvgIcon(Ic.moreDots, size: 20, strokeWidth: 2.4, color: tk.ink))),
                        ),
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          SvgIcon(Ic.eye, size: 12, color: tk.mute),
                          const SizedBox(width: 3),
                          Text(fmtCompact(l.viewsCount), style: TextStyle(fontSize: 11, color: tk.mute)),
                        ]),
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
