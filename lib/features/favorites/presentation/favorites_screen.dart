import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/shell.dart';
import '../../../app/tokens.dart';
import '../../../core/format/format.dart';
import '../../../core/models/models.dart';
import '../../../core/ui/svg_icon.dart';
import '../../../core/ui/widgets.dart';
import '../../listing/presentation/widgets/listing_cards.dart';
import '../../search/data/saved_searches_repository.dart';
import '../../search/data/search_filters.dart';
import '../../search/presentation/results_screen.dart';
import '../data/favorites_repository.dart';
import 'fav_helpers.dart';

class FavoritesScreen extends ConsumerStatefulWidget {
  const FavoritesScreen({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  ConsumerState<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends ConsumerState<FavoritesScreen> {
  late int _tab = widget.initialTab;
  final Map<int, bool> _alerts = {};
  final Set<int> _deleted = {};

  @override
  void didUpdateWidget(covariant FavoritesScreen old) {
    super.didUpdateWidget(old);
    if (old.initialTab != widget.initialTab) _tab = widget.initialTab;
  }

  Future<void> _toggleAlerts(SavedSearch s, bool v) async {
    setState(() => _alerts[s.id] = v);
    try {
      await ref.read(savedSearchesRepositoryProvider).update(s.id, {'alerts_enabled': v});
      ref.invalidate(savedSearchesProvider);
    } catch (e) {
      if (!mounted) return;
      setState(() => _alerts[s.id] = !v);
      showError(context, e);
    }
  }

  Future<void> _deleteSearch(SavedSearch s) async {
    setState(() => _deleted.add(s.id));
    try {
      await ref.read(savedSearchesRepositoryProvider).delete(s.id);
      ref.invalidate(savedSearchesProvider);
      if (mounted) showToast(context, 'Căutare ștearsă.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _deleted.remove(s.id));
      showError(context, e);
    }
  }

  void _openSearch(SavedSearch s) {
    ref.read(savedSearchesRepositoryProvider).markSeen(s.id).then((_) => ref.invalidate(savedSearchesProvider)).catchError((_) {});
    openResults(context, SearchFilters.fromSaved(s));
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final favs = ref.watch(favoritesListProvider);
    final overrides = ref.watch(favoritesControllerProvider);
    final searches = ref.watch(savedSearchesProvider);
    final favItems = (favs.value ?? const <Listing>[]).where((l) => overrides[l.id] != false).toList();
    final searchItems = (searches.value ?? const <SavedSearch>[]).where((s) => !_deleted.contains(s.id)).toList();

    return Scaffold(
      backgroundColor: tk.bg,
      body: Column(children: [
        Container(
          padding: EdgeInsets.only(top: topInset(context)),
          decoration: BoxDecoration(color: tk.surf, border: Border(bottom: BorderSide(color: tk.line))),
          child: Column(children: [
            Container(height: 52, alignment: Alignment.centerLeft, padding: const EdgeInsets.symmetric(horizontal: 16), child: const LargeTitle('Salvate')),
            UnderlineTabs(
              labels: ['Anunțuri (${favs.hasValue ? favItems.length : '…'})', 'Căutări (${searches.hasValue ? searchItems.length : '…'})'],
              index: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
          ]),
        ),
        ExpandedBelowHeader(
          child: RefreshIndicator(
            color: tk.acc,
            onRefresh: () async {
              if (_tab == 0) {
                await ref.refresh(favoritesListProvider.future).catchError((_) => <Listing>[]);
              } else {
                _deleted.clear();
                await ref.refresh(savedSearchesProvider.future).catchError((_) => <SavedSearch>[]);
              }
            },
            child: _tab == 0 ? _favList(context, favs, favItems) : _searchList(context, searches, searchItems),
          ),
        ),
      ]),
    );
  }

  Widget _favList(BuildContext context, AsyncValue<List<Listing>> async, List<Listing> items) {
    final tk = context.tk;
    final pad = EdgeInsets.only(bottom: navBarClearance(context));
    if (async.isLoading && !async.hasValue) return ListView(padding: pad, children: const [SkeletonList(count: 4, thumb: Size(88, 76))]);
    if (async.hasError && !async.hasValue) {
      return ListView(padding: pad, children: [ErrorView(error: async.error!, onRetry: () => ref.invalidate(favoritesListProvider))]);
    }
    if (items.isEmpty) {
      return ListView(padding: pad, children: [
        EmptyView(
          icon: Ic.heart,
          title: 'Niciun anunț salvat',
          subtitle: 'Apasă pe inimă la un anunț ca să-l găsești rapid aici și să afli când scade prețul.',
          action: 'Caută anunțuri',
          onAction: () => context.go('/'),
        ),
      ]);
    }
    return ListView.builder(
      padding: pad,
      itemCount: items.length,
      itemBuilder: (_, i) {
        final l = items[i];
        final old = (l.oldPrice != null && l.oldPrice! > l.price) ? fmtPrice(l.oldPrice!, currency: l.currency) : null;
        final drop = l.priceDropLabel ??
            (l.oldPrice != null && l.oldPrice! > l.price ? 'Preț redus cu ${fmtPrice(l.oldPrice! - l.price, currency: l.currency)}' : null);
        return Tap(
          onTap: () => context.push('/listing/${l.id}'),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            decoration: BoxDecoration(color: tk.surf, border: Border(bottom: BorderSide(color: tk.line))),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ListingPhoto(url: l.coverUrl, seed: l.id, radius: 12, width: 88, height: 76),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, height: 1.3, color: tk.ink)),
                  const SizedBox(height: 3),
                  Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                    Flexible(
                      child: Text(priceLabelOf(l),
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, fontFeatures: tabular, color: tk.ink)),
                    ),
                    if (old != null) ...[
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(old,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: tk.mute, decoration: TextDecoration.lineThrough, decorationColor: tk.mute)),
                      ),
                    ],
                  ]),
                  if (drop != null) ...[const SizedBox(height: 3), Tag(drop, bg: tk.okSoft, fg: tk.ok)],
                  if (l.status != 'active') ...[const SizedBox(height: 3), ListingStatusTag(l.status)],
                  const SizedBox(height: 3),
                  Text(listingMeta(l), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: tk.mute)),
                ]),
              ),
              Tap(
                onTap: () => toggleFav(context, ref, l),
                semanticLabel: 'Elimină din salvate',
                child: SizedBox(width: 32, height: 32, child: Center(child: SvgIcon(Ic.heart, size: 18, fill: true, color: tk.acc))),
              ),
            ]),
          ),
        );
      },
    );
  }

  Widget _searchList(BuildContext context, AsyncValue<List<SavedSearch>> async, List<SavedSearch> items) {
    final tk = context.tk;
    final pad = EdgeInsets.only(bottom: navBarClearance(context));
    if (async.isLoading && !async.hasValue) return ListView(padding: pad, children: const [SkeletonList(count: 3, thumb: Size(0, 50))]);
    if (async.hasError && !async.hasValue) {
      return ListView(padding: pad, children: [ErrorView(error: async.error!, onRetry: () => ref.invalidate(savedSearchesProvider))]);
    }
    if (items.isEmpty) {
      return ListView(padding: pad, children: [
        EmptyView(
          icon: Ic.bell,
          title: 'Nicio căutare salvată',
          subtitle: 'Caută ceva și apasă „Salvează” – îți spunem când apar anunțuri noi.',
          action: 'Caută acum',
          onAction: () => openResults(context, const SearchFilters()),
        ),
      ]);
    }
    return ListView.builder(
      padding: pad,
      itemCount: items.length,
      itemBuilder: (_, i) {
        final s = items[i];
        final on = _alerts[s.id] ?? s.alertsEnabled;
        return Dismissible(
          key: ValueKey('ss-${s.id}'),
          direction: DismissDirection.endToStart,
          background: Container(
            color: tk.danger,
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 20),
            child: Text('Șterge', style: TextStyle(color: tk.onDanger, fontWeight: FontWeight.w600)),
          ),
          onDismissed: (_) => _deleteSearch(s),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(color: tk.surf, border: Border(bottom: BorderSide(color: tk.line))),
            child: Row(children: [
              Expanded(
                child: Tap(
                  onTap: () => _openSearch(s),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(
                        child: Text(s.query.isEmpty ? 'Toate anunțurile' : s.query,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: tk.ink)),
                      ),
                      if (s.newCount > 0) ...[
                        const SizedBox(width: 8),
                        Tag(s.newCount == 1 ? '1 nou' : '${s.newCount} noi', bg: tk.okSoft, fg: tk.ok),
                      ],
                    ]),
                    const SizedBox(height: 2),
                    if (s.filtersLabel.isNotEmpty) Text(s.filtersLabel, style: TextStyle(fontSize: 12, color: tk.mute)),
                    const SizedBox(height: 2),
                    Text(on ? 'Notificări: imediat' : 'Notificări oprite', style: TextStyle(fontSize: 12, color: tk.mute)),
                  ]),
                ),
              ),
              const SizedBox(width: 12),
              SvSwitch(value: on, onChanged: (v) => _toggleAlerts(s, v)),
            ]),
          ),
        );
      },
    );
  }
}
