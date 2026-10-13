import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/tokens.dart';
import '../../../core/models/models.dart';
import '../../../core/ui/widgets.dart';
import '../../home/data/catalog_repository.dart';
import '../data/search_filters.dart';

/// Sheet-ul complet de filtre: categorie, preț, stare, distanță, oferte, sortare.
Future<SearchFilters?> showFilterSheet(BuildContext context, SearchFilters current) {
  return showSvSheet<SearchFilters>(context, title: 'Filtre', builder: (_) => _FilterSheet(current: current));
}

class _FilterSheet extends ConsumerStatefulWidget {
  const _FilterSheet({required this.current});
  final SearchFilters current;

  @override
  ConsumerState<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<_FilterSheet> {
  late SearchFilters f = widget.current;
  late final _min = TextEditingController(text: _num(widget.current.minPrice));
  late final _max = TextEditingController(text: _num(widget.current.maxPrice));
  int? _root;

  static String _num(double? v) => v == null ? '' : (v == v.roundToDouble() ? v.round().toString() : v.toString());

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 8),
        child: Text(t, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.tk.ink)),
      );

  Widget _chip(String label, bool active, VoidCallback onTap) {
    final tk = context.tk;
    return Tap(
      onTap: onTap,
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: active ? tk.soft : tk.surf,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: active ? tk.acc : tk.line),
        ),
        // widthFactor: 1 – chip-ul ia lățimea textului (în Wrap altfel se întinde pe tot rândul).
        child: Center(
          widthFactor: 1,
          child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: active ? tk.acc : tk.ink)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final cats = ref.watch(categoriesProvider).value ?? const <Category>[];
    if (_root == null && f.categoryId != null && cats.isNotEmpty) {
      final path = categoryPath(cats, f.categoryId!);
      if (path.isNotEmpty) _root = path.first.id;
    }
    final root = cats.where((c) => c.id == _root).firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label('Categorie'),
        Wrap(spacing: 6, runSpacing: 6, children: [
          _chip('Toate', f.categoryId == null, () => setState(() {
                _root = null;
                f = f.copyWith(categoryId: () => null, categoryName: () => null);
              })),
          for (final c in cats)
            _chip(c.name, _root == c.id, () => setState(() {
                  _root = c.id;
                  f = f.copyWith(categoryId: () => c.id, categoryName: () => c.name);
                })),
        ]),
        if (root != null && root.children.isNotEmpty) ...[
          _label('Subcategorie · ${root.name}'),
          Wrap(spacing: 6, runSpacing: 6, children: [
            _chip('Toate din ${root.name}', f.categoryId == root.id,
                () => setState(() => f = f.copyWith(categoryId: () => root.id, categoryName: () => root.name))),
            for (final c in root.children)
              _chip(c.name, f.categoryId == c.id, () => setState(() => f = f.copyWith(categoryId: () => c.id, categoryName: () => c.name))),
          ]),
        ],
        _label('Preț (lei)'),
        Row(children: [
          Expanded(child: AppField(controller: _min, hint: 'Minim', keyboardType: TextInputType.number)),
          const SizedBox(width: 8),
          Text('–', style: TextStyle(color: tk.mute)),
          const SizedBox(width: 8),
          Expanded(child: AppField(controller: _max, hint: 'Maxim', keyboardType: TextInputType.number)),
        ]),
        _label('Stare'),
        Segmented<String>(
          options: const {'': 'Oricare', 'new': 'Nou', 'like_new': 'Ca nou', 'used': 'Utilizat'},
          selected: f.condition ?? '',
          onSelect: (v) => setState(() => f = f.copyWith(condition: () => v.isEmpty ? null : v)),
          height: 38,
          fontSize: 13,
          padding: const EdgeInsets.symmetric(horizontal: 4),
        ),
        _label('Distanță'),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final r in const [1.0, 3.0, 5.0, 10.0, 25.0, 50.0])
            _chip('până la ${r.round()} km', f.hasGeo && f.radiusKm == r, f.hasGeo ? () => setState(() => f = f.copyWith(radiusKm: () => r)) : () {}),
          _chip('Toată țara', !f.hasGeo, () => setState(() => f = f.copyWith(lat: () => null, lng: () => null, radiusKm: () => null, city: () => null))),
        ]),
        if (!f.hasGeo)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Alege orașul de pe ecranul Acasă pentru a filtra după distanță.', style: TextStyle(fontSize: 12, color: tk.mute)),
          ),
        const SizedBox(height: 14),
        Tap(
          onTap: () => setState(() => f = f.copyWith(acceptsOffers: () => f.acceptsOffers == true ? null : true)),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: tk.line), bottom: BorderSide(color: tk.line))),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Acceptă oferte', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: tk.ink)),
                  Text('Doar anunțuri unde poți propune un preț', style: TextStyle(fontSize: 12, color: tk.mute)),
                ]),
              ),
              SvSwitch(
                value: f.acceptsOffers == true,
                onChanged: (v) => setState(() => f = f.copyWith(acceptsOffers: () => v ? true : null)),
              ),
            ]),
          ),
        ),
        _label('Sortare'),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final e in sortLabels.entries)
            _chip(e.value, f.sort == e.key, () => setState(() => f = f.copyWith(sort: e.key))),
        ]),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(
            child: PillButton(
              label: 'Resetează',
              kind: PillKind.outline,
              onTap: () => Navigator.of(context).pop(SearchFilters(
                q: f.q,
                city: widget.current.city,
                lat: widget.current.lat,
                lng: widget.current.lng,
                radiusKm: widget.current.radiusKm,
              )),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: PillButton(
              label: 'Aplică',
              onTap: () {
                final min = double.tryParse(_min.text.replaceAll(',', '.').replaceAll(' ', ''));
                final max = double.tryParse(_max.text.replaceAll(',', '.').replaceAll(' ', ''));
                Navigator.of(context).pop(f.copyWith(minPrice: () => min, maxPrice: () => max));
              },
            ),
          ),
        ]),
      ],
    );
  }
}
