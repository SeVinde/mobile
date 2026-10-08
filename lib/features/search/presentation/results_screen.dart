import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../app/tokens.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/auth/auth_guard.dart';
import '../../../core/location/location_controller.dart';
import '../../../core/map/map_widgets.dart';
import '../../../core/models/models.dart';
import '../../../core/ui/svg_icon.dart';
import '../../../core/ui/widgets.dart';
import '../../favorites/presentation/fav_helpers.dart';
import '../../listing/data/listings_repository.dart';
import '../../listing/presentation/widgets/listing_cards.dart';
import '../data/saved_searches_repository.dart';
import '../data/search_filters.dart';
import 'filter_sheet.dart';

/// Filtrele rapide (chips) din design.
class _Quick {
  const _Quick(this.label, this.isOn, this.toggle);
  final String label;
  final bool Function(SearchFilters) isOn;
  final SearchFilters Function(SearchFilters, bool on) toggle;
}

final _quick = [
  _Quick('Sub 1 500 lei', (f) => f.maxPrice == 1500, (f, on) => f.copyWith(maxPrice: () => on ? null : 1500)),
  _Quick('Utilizat', (f) => f.condition == 'used', (f, on) => f.copyWith(condition: () => on ? null : 'used')),
  _Quick('Până la 3 km', (f) => f.hasGeo && f.radiusKm == 3, (f, on) => f.copyWith(radiusKm: () => on ? 5 : 3)),
  _Quick('Acceptă oferte', (f) => f.acceptsOffers == true, (f, on) => f.copyWith(acceptsOffers: () => on ? null : true)),
];

class ResultsScreen extends ConsumerStatefulWidget {
  const ResultsScreen({
    super.key,
    this.initial = const SearchFilters(),
    this.initialView = 'list',
    this.focusSearch = false,
    this.openFilters = false,
  });

  final SearchFilters initial;

  /// `list` | `grid` | `map`
  final String initialView;
  final bool focusSearch;
  final bool openFilters;

  @override
  ConsumerState<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends ConsumerState<ResultsScreen> {
  late SearchFilters _f;
  late String _view = widget.initialView;
  late final _q = TextEditingController(text: widget.initial.q);
  final _focus = FocusNode();
  final _scroll = ScrollController();
  final _mapCtl = MapController();

  final List<Listing> _items = [];
  int _page = 0;
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;
  int _req = 0;
  int? _pin;
  int? _savedId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _f = widget.initial.withLocation(ref.read(locationControllerProvider));
    _scroll.addListener(_onScroll);
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.focusSearch) _focus.requestFocus();
      if (widget.openFilters) _openFilters();
    });
  }

  @override
  void dispose() {
    _q.dispose();
    _focus.dispose();
    _scroll.dispose();
    _mapCtl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 600) _loadMore();
  }

  bool get _hasMore => _items.length < _total;

  Future<void> _load() async {
    final req = ++_req;
    // Harta există deja doar dacă era afișată înainte de reîncărcare.
    final wasShowingMap = _view == 'map' && _items.isNotEmpty;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await ref.read(listingsRepositoryProvider).search(_f, page: 1);
      if (!mounted || req != _req) return;
      setState(() {
        _items
          ..clear()
          ..addAll(page.items);
        _page = 1;
        _total = page.total;
        _loading = false;
        _pin = page.items.where((l) => l.lat != null).firstOrNull?.id;
      });
      if (wasShowingMap) _fitMap();
    } catch (e) {
      if (!mounted || req != _req) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_hasMore || _error != null) return;
    final req = _req;
    setState(() => _loadingMore = true);
    try {
      final page = await ref.read(listingsRepositoryProvider).search(_f, page: _page + 1);
      if (!mounted || req != _req) return;
      setState(() {
        final seen = _items.map((l) => l.id).toSet();
        _items.addAll(page.items.where((l) => !seen.contains(l.id)));
        _page = page.page;
        _total = page.items.isEmpty ? _items.length : page.total;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
      showError(context, e);
    }
  }

  void _apply(SearchFilters f) {
    setState(() {
      _f = f;
      _savedId = null;
    });
    _load();
  }

  /// Deschide anunțul; închidem întâi tastatura, altfel la revenire focusul
  /// readuce tastatura peste rezultate.
  void _openListing(int id) {
    FocusManager.instance.primaryFocus?.unfocus();
    context.push('/listing/$id');
  }

  Future<void> _openFilters() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final res = await showFilterSheet(context, _f);
    if (res != null && mounted) _apply(res.copyWith(q: _q.text));
  }

  void _cycleSort() {
    final i = sortCycle.indexOf(_f.sort);
    var next = sortCycle[(i + 1) % sortCycle.length];
    if (next == 'nearest' && !_f.hasGeo) next = sortCycle[(sortCycle.indexOf(next) + 1) % sortCycle.length];
    _apply(_f.copyWith(sort: next));
  }

  Future<void> _toggleSave() async {
    if (!requireAuth(context, ref)) return;
    if (_saving) return;
    setState(() => _saving = true);
    final repo = ref.read(savedSearchesRepositoryProvider);
    try {
      if (_savedId != null) {
        await repo.delete(_savedId!);
        if (mounted) setState(() => _savedId = null);
      } else {
        final s = await repo.create(_f.copyWith(q: _q.text).toSavedSearch());
        if (mounted) setState(() => _savedId = s.id == 0 ? -1 : s.id);
      }
      ref.invalidate(savedSearchesProvider);
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _fitMap() {
    if (_view != 'map') return;
    final pts = _items.where((l) => l.lat != null && l.lng != null).map((l) => LatLng(l.lat!, l.lng!)).toList();
    if (pts.isEmpty) return;
    try {
      if (pts.length == 1) {
        _mapCtl.move(pts.first, 13);
      } else {
        _mapCtl.fitCamera(CameraFit.bounds(bounds: LatLngBounds.fromPoints(pts), padding: const EdgeInsets.fromLTRB(40, 60, 60, 140), maxZoom: 16));
      }
    } catch (_) {
      // Harta nu e încă montată.
    }
  }

  String get _filterLabel => _f.activeCount > 0 ? 'Filtre · ${_f.activeCount}' : 'Filtre';

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final saved = _savedId != null;
    return Scaffold(
      backgroundColor: tk.bg,
      body: Column(
        children: [
          Container(
            padding: EdgeInsets.only(top: topInset(context) + 3),
            decoration: BoxDecoration(color: tk.surf, border: Border(bottom: BorderSide(color: tk.line))),
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 12, 0),
                child: Row(children: [
                  Tap(
                    onTap: () => context.canPop() ? context.pop() : context.go('/'),
                    semanticLabel: 'Înapoi',
                    child: SizedBox(width: 44, height: 44, child: Center(child: SvgIcon(Ic.back, size: 22, strokeWidth: 2, color: tk.ink))),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(color: tk.surf2, borderRadius: BorderRadius.circular(14), border: Border.all(color: tk.line)),
                      child: Row(children: [
                        SvgIcon(Ic.search, size: 16, color: tk.mute),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _q,
                            focusNode: _focus,
                            textInputAction: TextInputAction.search,
                            onSubmitted: (v) => _apply(_f.copyWith(q: v)),
                            onChanged: (_) => setState(() {}),
                            style: TextStyle(fontSize: 15, color: tk.ink),
                            decoration: InputDecoration(
                              isCollapsed: true,
                              border: InputBorder.none,
                              hintText: _f.categoryName ?? 'Ce cauți?',
                              hintStyle: TextStyle(fontSize: 15, color: tk.mute),
                            ),
                          ),
                        ),
                        if (_q.text.isNotEmpty)
                          Tap(
                            onTap: () {
                              _q.clear();
                              _apply(_f.copyWith(q: ''));
                            },
                            semanticLabel: 'Șterge textul',
                            child: Padding(padding: const EdgeInsets.all(4), child: SvgIcon(Ic.close, size: 14, strokeWidth: 2, color: tk.mute)),
                          ),
                      ]),
                    ),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                child: Row(children: [
                  Expanded(flex: 10, child: _ActionPill(icon: Ic.filter, label: _filterLabel, onTap: _openFilters)),
                  const SizedBox(width: 8),
                  Expanded(flex: 13, child: _ActionPill(icon: Ic.sort, label: sortLabels[_f.sort] ?? 'Sortare', onTap: _cycleSort)),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 12,
                    child: _ActionPill(icon: Ic.bell, label: saved ? 'Salvată' : 'Salvează', active: saved, onTap: _toggleSave, loading: _saving),
                  ),
                ]),
              ),
              SizedBox(
                height: 50,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  children: [
                    for (final q in _quick)
                      if (q.label != 'Până la 3 km' || _f.hasGeo)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: _QuickChip(
                            label: q.label,
                            active: q.isOn(_f),
                            onTap: () => _apply(q.toggle(_f, q.isOn(_f))),
                          ),
                        ),
                  ],
                ),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
            child: Row(children: [
              Expanded(
                child: Text(
                  _loading ? 'SE CAUTĂ…' : resultsSummary(_total, _f),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: tk.mute, fontWeight: FontWeight.w500),
                ),
              ),
              _ViewToggle(
                view: _view,
                onChanged: (v) => setState(() => _view = v),
              ),
            ]),
          ),
          if (saved)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(color: tk.okSoft, borderRadius: BorderRadius.circular(12)),
              child: Text('Căutare salvată. Primești notificare la fiecare anunț nou.',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: tk.ok)),
            ),
          // Lista nu e la marginea de sus: fără padding-ul automat pentru zona sigură.
          ExpandedBelowHeader(child: _body(context)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
    final tk = context.tk;
    if (_loading && _items.isEmpty) {
      return _view == 'grid'
          ? const SingleChildScrollView(padding: EdgeInsets.symmetric(horizontal: 12), child: SkeletonGrid(count: 6))
          : Container(color: tk.surf, child: const SingleChildScrollView(child: SkeletonList()));
    }
    if (_error != null && _items.isEmpty) {
      return Center(child: SingleChildScrollView(child: ErrorView(error: _error!, onRetry: _load)));
    }
    switch (_view) {
      case 'map':
        return _mapView(context);
      case 'grid':
        final rows = (_items.length / 2).ceil();
        return RefreshIndicator(
          color: tk.acc,
          onRefresh: _load,
          child: _items.isEmpty
              ? ListView(children: [_empty(context)])
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
                  itemCount: rows + 1,
                  itemBuilder: (ctx, r) {
                    if (r == rows) return _footer();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: gridRow(ctx, r * 2, _items.length, (c, i) {
                        final l = _items[i];
                        return ListingGridCard(listing: l, compact: true, onTap: () => _openListing(l.id));
                      }, 8),
                    );
                  },
                ),
        );
      default:
        return Container(
          decoration: BoxDecoration(color: tk.surf, border: Border(top: BorderSide(color: tk.line))),
          child: RefreshIndicator(
            color: tk.acc,
            onRefresh: _load,
            child: _items.isEmpty
                ? ListView(children: [_empty(context)])
                : ListView.builder(
                    controller: _scroll,
                    itemCount: _items.length + 1,
                    itemBuilder: (ctx, i) {
                      if (i == _items.length) return _footer();
                      final l = _items[i];
                      return ListingRow(
                        listing: l,
                        favorite: watchIsFav(ref, l),
                        onTap: () => _openListing(l.id),
                        onToggleFav: () => toggleFav(context, ref, l),
                      );
                    },
                  ),
          ),
        );
    }
  }

  Widget _empty(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        child: Text(
          'Niciun rezultat pentru filtrele selectate. Elimină un filtru sau salvează căutarea.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, color: context.tk.mute, height: 1.4),
        ),
      );

  Widget _footer() {
    if (_loadingMore) {
      return const Padding(padding: EdgeInsets.all(20), child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))));
    }
    if (_hasMore) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Center(child: SizedBox(width: 180, child: PillButton(label: 'Încarcă mai multe', height: 40, fontSize: 14, kind: PillKind.outline, onTap: _loadMore))),
      );
    }
    return const SizedBox(height: 24);
  }

  Widget _mapView(BuildContext context) {
    final tk = context.tk;
    final pins = _items.where((l) => l.lat != null && l.lng != null).toList();
    final sel = pins.where((l) => l.id == _pin).firstOrNull ?? pins.firstOrNull;
    final center = _f.hasGeo
        ? LatLng(_f.lat!, _f.lng!)
        : (pins.isNotEmpty ? LatLng(pins.first.lat!, pins.first.lng!) : const LatLng(45.9432, 24.9668));
    return Container(
      decoration: BoxDecoration(color: tk.map, border: Border(top: BorderSide(color: tk.line))),
      child: Stack(children: [
        FlutterMap(
          mapController: _mapCtl,
          options: MapOptions(
            initialCenter: center,
            initialZoom: _f.hasGeo ? 13 : 6,
            initialCameraFit: pins.length > 1
                ? CameraFit.bounds(
                    bounds: LatLngBounds.fromPoints([for (final l in pins) LatLng(l.lat!, l.lng!)]),
                    padding: const EdgeInsets.fromLTRB(40, 60, 60, 140),
                    maxZoom: 16,
                  )
                : null,
            backgroundColor: tk.map,
            interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
          ),
          children: [
            osmTiles(),
            MarkerLayer(markers: [
              if (_f.hasGeo) meMarker(LatLng(_f.lat!, _f.lng!), size: 14, ring: 8),
              for (final l in pins)
                Marker(
                  point: LatLng(l.lat!, l.lng!),
                  width: pinWidth(priceLabelOf(l)),
                  height: 30,
                  child: PricePin(label: priceLabelOf(l), selected: l.id == sel?.id, onTap: () => setState(() => _pin = l.id)),
                ),
            ]),
            osmAttribution(context, alignment: Alignment.topLeft),
          ],
        ),
        Positioned(
          right: 12,
          top: 12,
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: tk.surf, borderRadius: BorderRadius.circular(12), border: Border.all(color: tk.line)),
            child: Column(children: [
              _zoomBtn('+', () => _mapCtl.move(_mapCtl.camera.center, _mapCtl.camera.zoom + 1)),
              Container(width: 36, height: 1, color: tk.line),
              _zoomBtn('−', () => _mapCtl.move(_mapCtl.camera.center, _mapCtl.camera.zoom - 1)),
            ]),
          ),
        ),
        if (pins.isEmpty)
          Positioned(
            left: 12,
            right: 12,
            bottom: 16,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: tk.surf, borderRadius: BorderRadius.circular(14), border: Border.all(color: tk.line)),
              child: Text('Niciun anunț cu locație pentru filtrele selectate.', style: TextStyle(fontSize: 13, color: tk.mute)),
            ),
          ),
        if (sel != null)
          Positioned(
            left: 12,
            right: 12,
            bottom: 16 + MediaQuery.paddingOf(context).bottom,
            child: Tap(
              onTap: () => _openListing(sel.id),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: tk.surf,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: tk.line),
                  boxShadow: tk.cardShadow,
                ),
                child: Row(children: [
                  ListingPhoto(url: sel.coverUrl, seed: sel.id, radius: 12, width: 72, height: 60),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(sel.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: tk.ink)),
                      const SizedBox(height: 2),
                      Text(priceLabelOf(sel), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: tk.ink, fontFeatures: tabular)),
                      const SizedBox(height: 2),
                      Text(listingMeta(sel), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: tk.mute)),
                    ]),
                  ),
                  SvgIcon(Ic.chevronRight, size: 16, strokeWidth: 2, color: tk.mute),
                ]),
              ),
            ),
          ),
      ]),
    );
  }

  Widget _zoomBtn(String label, VoidCallback onTap) => Tap(
        onTap: onTap,
        child: SizedBox(width: 36, height: 36, child: Center(child: Text(label, style: TextStyle(fontSize: 18, color: context.tk.ink)))),
      );
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({required this.icon, required this.label, required this.onTap, this.active = false, this.loading = false});
  final List<String> icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final fg = active ? tk.accInk : tk.ink;
    return Tap(
      onTap: loading ? null : onTap,
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: active ? tk.acc : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: active ? tk.acc : tk.line),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          loading
              ? SizedBox(width: 13, height: 13, child: CircularProgressIndicator(strokeWidth: 1.8, color: fg))
              : SvgIcon(icon, size: 15, color: fg),
          const SizedBox(width: 6),
          Flexible(
            child: Text(label,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg)),
          ),
        ]),
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({required this.label, required this.active, required this.onTap});
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Tap(
      onTap: onTap,
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? tk.soft : tk.surf,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: active ? tk.acc : tk.line),
        ),
        child: Text(active ? '$label  ×' : label,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: active ? tk.acc : tk.ink)),
      ),
    );
  }
}

class _ViewToggle extends StatelessWidget {
  const _ViewToggle({required this.view, required this.onChanged});
  final String view;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    Widget cell(String v, List<String> icon, double size, {Border? border, String? label}) {
      final a = view == v;
      return Tap(
        onTap: () => onChanged(v),
        semanticLabel: label,
        child: Container(
          width: 36,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: a ? tk.acc : tk.surf, border: border),
          child: SvgIcon(icon, size: size, color: a ? tk.accInk : tk.mute),
        ),
      );
    }

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: tk.surf, borderRadius: BorderRadius.circular(12), border: Border.all(color: tk.line)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        cell('list', Ic.list, 16, label: 'Listă'),
        cell('grid', Ic.grid, 15, border: Border.symmetric(vertical: BorderSide(color: tk.line)), label: 'Grilă'),
        cell('map', Ic.map, 16, label: 'Hartă'),
      ]),
    );
  }
}

/// Folosit de alte ecrane pentru a deschide Rezultate cu filtre.
void openResults(BuildContext context, SearchFilters f, {String? view}) {
  FocusManager.instance.primaryFocus?.unfocus();
  final params = {...f.toRouteParams(), 'view': ?view};
  context.push(Uri(path: '/results', queryParameters: params.isEmpty ? null : params).toString());
}

