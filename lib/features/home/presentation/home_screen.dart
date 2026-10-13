import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../app/shell.dart';
import '../../../app/tokens.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/auth_guard.dart';
import '../../../core/format/format.dart';
import '../../../core/location/location_controller.dart';
import '../../../core/map/map_widgets.dart';
import '../../../core/models/models.dart';
import '../../../core/ui/svg_icon.dart';
import '../../../core/ui/widgets.dart';
import '../../favorites/presentation/fav_helpers.dart';
import '../../listing/presentation/widgets/listing_cards.dart';
import '../../search/data/saved_searches_repository.dart';
import '../../search/data/search_filters.dart';
import '../data/catalog_repository.dart';
import '../data/home_providers.dart';
import 'location_sheet.dart';

/// Logo SeVinde: pătrat verde rotunjit cu „s” + „sevinde”.
class SeVindeLogo extends StatelessWidget {
  const SeVindeLogo({super.key, this.size = 28});
  final double size;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: tk.acc, borderRadius: BorderRadius.circular(size * 9 / 28)),
        child: Text('s', style: TextStyle(color: tk.accInk, fontWeight: FontWeight.w700, fontSize: size * 16 / 28, height: 1)),
      ),
      SizedBox(width: size * 8 / 28),
      Text('sevinde', style: TextStyle(fontWeight: FontWeight.w700, fontSize: size * 20 / 28, letterSpacing: -0.6, color: tk.ink)),
    ]);
  }
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(categoriesProvider);
    ref.invalidate(savedSearchesProvider);
    ref.invalidate(nearbyProvider);
    await ref.refresh(recommendedProvider.future).catchError((_) => const PageResult<Listing>(items: [], total: 0, page: 1, perPage: 10));
  }

  void _openResults(BuildContext context, SearchFilters f, {Map<String, String> extra = const {}}) {
    final params = {...f.toRouteParams(), ...extra};
    context.push(Uri(path: '/results', queryParameters: params.isEmpty ? null : params).toString());
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tk = context.tk;
    final loc = ref.watch(locationControllerProvider);
    final rec = ref.watch(recommendedProvider);
    final searches = ref.watch(savedSearchesProvider).value ?? const <SavedSearch>[];
    final loggedIn = ref.watch(authControllerProvider.select((s) => s.isLoggedIn));
    final withNew = searches.where((s) => s.newCount > 0).toList();
    final bellCount = searches.fold<int>(0, (a, s) => a + s.newCount);
    final total = rec.value?.total;

    void goSearches() {
      if (!requireAuth(context, ref, redirect: '/favs?tab=searches')) return;
      context.go('/favs?tab=searches');
    }

    return Scaffold(
      body: Stack(children: [
        RefreshIndicator(
          color: tk.acc,
          edgeOffset: topInset(context),
          onRefresh: () => _refresh(ref),
          child: ListView(
            padding: EdgeInsets.only(bottom: navBarClearance(context)),
            children: [
              // Antet: logo, oraș/rază, clopoțel; căutare pastilă.
              Container(
                color: tk.bg,
                padding: EdgeInsets.fromLTRB(16, topInset(context) + 3, 16, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      const SeVindeLogo(),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Tap(
                            onTap: () async {
                              final p = await showLocationSheet(context, loc);
                              if (p != null) await ref.read(locationControllerProvider.notifier).set(p);
                            },
                            semanticLabel: 'Schimbă locația',
                            child: Container(
                              height: 36,
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                SvgIcon(Ic.pin, size: 16, color: tk.ink),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(loc.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: tk.ink)),
                                ),
                                const SizedBox(width: 6),
                                SvgIcon(Ic.chevronDown, size: 12, strokeWidth: 2.2, color: tk.ink),
                              ]),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Tap(
                        onTap: goSearches,
                        semanticLabel: 'Căutări salvate',
                        child: SizedBox(
                          width: 40,
                          height: 40,
                          child: Stack(children: [
                            Center(child: SvgIcon(Ic.bell, size: 22, strokeWidth: 1.7, color: tk.ink)),
                            if (bellCount > 0)
                              Positioned(
                                top: 5,
                                right: 4,
                                child: Container(
                                  constraints: const BoxConstraints(minWidth: 16),
                                  height: 16,
                                  padding: const EdgeInsets.symmetric(horizontal: 4),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(color: tk.acc, borderRadius: BorderRadius.circular(14)),
                                  child: Text('$bellCount', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: tk.accInk)),
                                ),
                              ),
                          ]),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    Tap(
                      onTap: () => _openResults(context, const SearchFilters(), extra: {'focus': '1'}),
                      child: Container(
                        height: 50,
                        padding: const EdgeInsets.fromLTRB(16, 0, 6, 0),
                        decoration: BoxDecoration(
                          color: tk.surf,
                          borderRadius: BorderRadius.circular(25),
                          border: Border.all(color: tk.line),
                          boxShadow: tk.searchShadow,
                        ),
                        child: Row(children: [
                          SvgIcon(Ic.search, size: 18, color: tk.mute),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              total == null ? 'Caută anunțuri' : 'Caută în ${plural(total, 'anunț', 'anunțuri')}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 15, color: tk.mute),
                            ),
                          ),
                          Tap(
                            onTap: () => _openResults(context, const SearchFilters(), extra: {'filters': '1'}),
                            semanticLabel: 'Filtre',
                            child: Container(
                              width: 38,
                              height: 38,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(color: tk.acc, shape: BoxShape.circle),
                              child: SvgIcon(Ic.sliders, size: 16, color: tk.accInk),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _CategoriesCard(onOpen: (c) => _openResults(context, SearchFilters(categoryId: c.id, categoryName: c.name))),
              if (loggedIn && withNew.isNotEmpty) ...[
                const SizedBox(height: 12),
                Section(
                  child: Column(children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: SectionHeader('Căutări salvate', action: 'Toate (${searches.length})', onAction: goSearches),
                    ),
                    for (final s in withNew.take(3))
                      Tap(
                        onTap: () {
                          ref.read(savedSearchesRepositoryProvider).markSeen(s.id).then((_) => ref.invalidate(savedSearchesProvider)).ignore();
                          _openResults(context, SearchFilters.fromSaved(s));
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(border: Border(top: BorderSide(color: tk.line))),
                          child: Row(children: [
                            SvgIcon(Ic.bell, size: 18, strokeWidth: 1.7, color: tk.mute),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(s.query.isEmpty ? 'Toate anunțurile' : s.query,
                                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: tk.ink)),
                                const SizedBox(height: 1),
                                Text(s.filtersLabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: tk.mute)),
                              ]),
                            ),
                            const SizedBox(width: 12),
                            Tag(s.newCount == 1 ? '1 nou' : '${s.newCount} noi',
                                bg: tk.okSoft, fg: tk.ok, fontSize: 12, radius: 8, padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2)),
                          ]),
                        ),
                      ),
                  ]),
                ),
              ],
              const SizedBox(height: 12),
              _NearbyCard(loc: loc, onOpenMap: () => _openResults(context, const SearchFilters(sort: 'nearest'), extra: {'view': 'map'})),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                decoration: BoxDecoration(color: tk.surf, border: Border(top: BorderSide(color: tk.line))),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionHeader('Recomandate pentru tine',
                        action: 'Vezi tot', onAction: () => _openResults(context, const SearchFilters(sort: 'popular'))),
                    const SizedBox(height: 10),
                    rec.when(
                      loading: () => const SkeletonGrid(),
                      error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(recommendedProvider)),
                      data: (page) => page.items.isEmpty
                          ? EmptyView(
                              icon: Ic.listings,
                              title: 'Încă nu sunt anunțuri',
                              subtitle: 'Fii primul care publică un anunț.',
                              action: 'Publică un anunț',
                              onAction: () => context.push('/publish'),
                            )
                          : _ListingGrid(items: page.items),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // Android edge-to-edge: header-ul derulează, deci acoperim zona de status.
        StatusBarScrim(color: tk.bg),
      ]),
    );
  }
}

class _ListingGrid extends ConsumerWidget {
  const _ListingGrid({required this.items});
  final List<Listing> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return TwoColumnGrid(
      itemCount: items.length,
      spacing: 10,
      itemBuilder: (_, i) {
        final l = items[i];
        return ListingGridCard(
          listing: l,
          favorite: watchIsFav(ref, l),
          onTap: () => context.push('/listing/${l.id}'),
          onToggleFav: () => toggleFav(context, ref, l),
        );
      },
    );
  }
}

class _CategoriesCard extends ConsumerWidget {
  const _CategoriesCard({required this.onOpen});
  final ValueChanged<Category> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tk = context.tk;
    final cats = ref.watch(categoriesProvider);
    Widget cell({required Widget icon, required Widget label, VoidCallback? onTap}) => Tap(
          onTap: onTap,
          child: Column(mainAxisSize: MainAxisSize.min, children: [icon, const SizedBox(height: 6), label]),
        );
    return Section(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: cats.when(
        loading: () => _grid(List.generate(
          8,
          (_) => cell(icon: const Skeleton(width: 52, height: 52, radius: 16), label: const Skeleton(width: 48, height: 10)),
        )),
        error: (e, _) => ErrorView(error: e, compact: true, onRetry: () => ref.invalidate(categoriesProvider)),
        data: (list) => _grid([
          for (final c in list.take(8))
            cell(
              onTap: () => onOpen(c),
              icon: Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: tk.soft, borderRadius: BorderRadius.circular(16)),
                child: SvgIcon([categoryIconPath(c.name, c.icon)], size: 22, strokeWidth: 1.7, color: tk.acc),
              ),
              label: Text(c.name,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: TextStyle(fontSize: 12, height: 1.2, fontWeight: FontWeight.w500, color: tk.ink)),
            ),
        ]),
      ),
    );
  }

  Widget _grid(List<Widget> cells) {
    final rows = <Widget>[];
    for (var i = 0; i < cells.length; i += 4) {
      if (i > 0) rows.add(const SizedBox(height: 12));
      rows.add(Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var j = i; j < i + 4; j++)
            Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: j < cells.length ? cells[j] : const SizedBox())),
        ],
      ));
    }
    return Column(children: rows);
  }
}

class _NearbyCard extends ConsumerWidget {
  const _NearbyCard({required this.loc, required this.onOpenMap});
  final LocationPref loc;
  final VoidCallback onOpenMap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tk = context.tk;
    final nearby = ref.watch(nearbyProvider);
    final center = loc.isNationwide ? const LatLng(45.9432, 24.9668) : LatLng(loc.lat!, loc.lng!);
    final items = nearby.value ?? const <Listing>[];
    return Section(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader('Aproape de tine', action: 'Deschide harta', onAction: onOpenMap),
          const SizedBox(height: 10),
          Tap(
            onTap: onOpenMap,
            child: Container(
              height: 128,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: tk.map,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: tk.line),
              ),
              child: Stack(children: [
                IgnorePointer(
                  child: FlutterMap(
                    key: ValueKey('${center.latitude},${center.longitude},${loc.radiusKm}'),
                    options: MapOptions(
                      initialCenter: center,
                      initialZoom: loc.isNationwide ? 5.6 : 12.5,
                      backgroundColor: tk.map,
                      interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                    ),
                    children: [
                      osmTiles(),
                      MarkerLayer(markers: [
                        for (final l in items.take(5))
                          Marker(
                            point: LatLng(l.lat!, l.lng!),
                            width: pinWidth(fmtNumber(l.price), small: true),
                            height: 24,
                            child: PricePin(label: fmtNumber(l.price), small: true),
                          ),
                        if (!loc.isNationwide) meMarker(center),
                      ]),
                    ],
                  ),
                ),
                if (nearby.isLoading) const Positioned.fill(child: Skeleton(radius: 0)),
                Positioned(
                  right: 4,
                  bottom: 2,
                  child: Text('© OpenStreetMap', style: TextStyle(fontSize: 9, color: tk.mute)),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
