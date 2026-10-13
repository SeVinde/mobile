import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/tokens.dart';
import '../../../core/models/models.dart';
import '../../../core/ui/svg_icon.dart';
import '../../../core/ui/widgets.dart';
import '../../home/data/catalog_repository.dart';

/// Categoria aleasă (id + „Rădăcină › Sub”).
class PickedCategory {
  const PickedCategory(this.id, this.label);
  final int id;
  final String label;
}

/// Picker în 2 pași: rădăcină › subcategorie.
Future<PickedCategory?> showCategoryPicker(BuildContext context) =>
    showSvSheet<PickedCategory>(context, title: 'Categorie', scrollable: false, builder: (_) => const _CategoryPicker());

class _CategoryPicker extends ConsumerStatefulWidget {
  const _CategoryPicker();

  @override
  ConsumerState<_CategoryPicker> createState() => _CategoryPickerState();
}

class _CategoryPickerState extends ConsumerState<_CategoryPicker> {
  Category? _root;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final cats = ref.watch(categoriesProvider);
    Widget row(String label, {List<String>? icon, bool chevron = false, VoidCallback? onTap}) => Tap(
          onTap: onTap,
          child: Container(
            height: 50,
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: tk.line))),
            child: Row(children: [
              if (icon != null) ...[
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: tk.soft, borderRadius: BorderRadius.circular(10)),
                  child: SvgIcon(icon, size: 18, strokeWidth: 1.7, color: tk.acc),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(child: Text(label, style: TextStyle(fontSize: 14, color: tk.ink))),
              if (chevron) SvgIcon(Ic.chevronRight, size: 14, strokeWidth: 2, color: tk.mute),
            ]),
          ),
        );
    // Back (Android) la nivelul subcategoriei revine la categoriile rădăcină
    // în loc să închidă sheet-ul.
    return PopScope(
      canPop: _root == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _root != null) setState(() => _root = null);
      },
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.66,
        child: cats.when(
          loading: () => const SkeletonList(count: 5, thumb: Size(34, 34)),
          error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(categoriesProvider)),
          data: (roots) {
            final root = _root;
            if (root == null) {
              return ListView(children: [
                for (final c in roots)
                  row(c.name,
                      icon: [categoryIconPath(c.name, c.icon)],
                      chevron: c.children.isNotEmpty,
                      onTap: () => c.children.isEmpty
                          ? Navigator.of(context).pop(PickedCategory(c.id, c.name))
                          : setState(() => _root = c)),
              ]);
            }
            return ListView(children: [
              Tap(
                onTap: () => setState(() => _root = null),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(children: [
                    SvgIcon(Ic.back, size: 16, strokeWidth: 2, color: tk.acc),
                    const SizedBox(width: 6),
                    Text(root.name, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: tk.acc)),
                  ]),
                ),
              ),
              for (final c in root.children)
                row(c.name, onTap: () => Navigator.of(context).pop(PickedCategory(c.id, '${root.name} › ${c.name}'))),
              row('Altele din ${root.name}', onTap: () => Navigator.of(context).pop(PickedCategory(root.id, root.name))),
            ]);
          },
        ),
      ),
    );
  }
}

/// Locația anunțului: oraș + zonă.
class PickedPlace {
  const PickedPlace({required this.city, this.area, this.lat, this.lng});
  final String city;
  final String? area;
  final double? lat;
  final double? lng;
}

Future<PickedPlace?> showPlacePicker(BuildContext context, PickedPlace? current) => showSvSheet<PickedPlace>(
      context,
      title: 'Locație',
      scrollable: false,
      builder: (_) => _PlacePicker(current: current),
    );

class _PlacePicker extends ConsumerStatefulWidget {
  const _PlacePicker({this.current});
  final PickedPlace? current;

  @override
  ConsumerState<_PlacePicker> createState() => _PlacePickerState();
}

class _PlacePickerState extends ConsumerState<_PlacePicker> {
  late final _area = TextEditingController(text: widget.current?.area ?? '');
  final _q = TextEditingController();

  @override
  void dispose() {
    _area.dispose();
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final cities = ref.watch(citiesProvider);
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.7,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppField(label: 'Zonă / cartier (opțional)', controller: _area, hint: 'ex: Gheorgheni'),
        const SizedBox(height: 12),
        AppField(label: 'Oraș', controller: _q, hint: 'Caută orașul', onChanged: (_) => setState(() {})),
        const SizedBox(height: 4),
        Expanded(
          child: cities.when(
            loading: () => const SkeletonList(count: 4, thumb: Size(18, 18)),
            error: (e, _) => ErrorView(error: e, compact: true, onRetry: () => ref.invalidate(citiesProvider)),
            data: (list) {
              final q = _q.text.trim().toLowerCase();
              final items = list.where((c) => q.isEmpty || c.name.toLowerCase().contains(q)).toList();
              return ListView(children: [
                for (final c in items)
                  Tap(
                    onTap: () => Navigator.of(context).pop(
                      PickedPlace(city: c.name, area: _area.text.trim().isEmpty ? null : _area.text.trim(), lat: c.lat, lng: c.lng),
                    ),
                    child: Container(
                      height: 46,
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: tk.line))),
                      child: Row(children: [
                        Expanded(
                          child: Text(c.name,
                              style: TextStyle(
                                  fontSize: 14,
                                  color: widget.current?.city == c.name ? tk.acc : tk.ink,
                                  fontWeight: widget.current?.city == c.name ? FontWeight.w600 : FontWeight.w400)),
                        ),
                        Text(c.county, style: TextStyle(fontSize: 12, color: tk.mute)),
                      ]),
                    ),
                  ),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}
