import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/tokens.dart';
import '../../../core/location/location_controller.dart';
import '../../../core/models/models.dart';
import '../../../core/ui/svg_icon.dart';
import '../../../core/ui/widgets.dart';
import '../data/catalog_repository.dart';

const radiusOptions = [5.0, 10.0, 25.0, 50.0];

/// Sheet: alegerea orașului (`/cities`) + rază 5/10/25/50 km sau „Toată țara”.
Future<LocationPref?> showLocationSheet(BuildContext context, LocationPref current) {
  return showSvSheet<LocationPref>(
    context,
    title: 'Locație',
    scrollable: false,
    builder: (ctx) => _LocationSheet(current: current),
  );
}

class _LocationSheet extends ConsumerStatefulWidget {
  const _LocationSheet({required this.current});
  final LocationPref current;

  @override
  ConsumerState<_LocationSheet> createState() => _LocationSheetState();
}

class _LocationSheetState extends ConsumerState<_LocationSheet> {
  late double? _radius = widget.current.isNationwide ? 5 : widget.current.radiusKm;
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final cities = ref.watch(citiesProvider);
    final cur = widget.current;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.72,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Rază', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: tk.ink)),
          const SizedBox(height: 8),
          Segmented<double>(
            options: {for (final r in radiusOptions) r: '${r.round()} km'},
            selected: _radius,
            onSelect: (r) => setState(() => _radius = r),
            height: 36,
            fontSize: 13,
          ),
          const SizedBox(height: 12),
          Tap(
            onTap: () => Navigator.of(context).pop(LocationPref.nationwide),
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: cur.isNationwide ? tk.soft : tk.surf2,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: cur.isNationwide ? tk.acc : tk.line),
              ),
              child: Row(children: [
                SvgIcon(Ic.map, size: 18, color: cur.isNationwide ? tk.acc : tk.mute),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Toată țara',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: cur.isNationwide ? tk.acc : tk.ink)),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          AppField(controller: _q, hint: 'Caută orașul', onChanged: (_) => setState(() {})),
          const SizedBox(height: 8),
          Expanded(
            child: cities.when(
              loading: () => const Padding(padding: EdgeInsets.only(top: 8), child: SkeletonList(count: 4, thumb: Size(18, 18))),
              error: (e, _) => ErrorView(error: e, compact: true, onRetry: () => ref.invalidate(citiesProvider)),
              data: (list) {
                final q = _q.text.trim().toLowerCase();
                final items = list.where((c) => q.isEmpty || c.name.toLowerCase().contains(q) || c.county.toLowerCase().contains(q)).toList();
                if (items.isEmpty) {
                  return Center(child: Text('Niciun oraș găsit.', style: TextStyle(color: tk.mute, fontSize: 14)));
                }
                return ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (_, i) => _cityRow(context, items[i]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _cityRow(BuildContext context, City c) {
    final tk = context.tk;
    final selected = widget.current.city == c.name;
    return Tap(
      onTap: () => Navigator.of(context).pop(LocationPref(city: c.name, lat: c.lat, lng: c.lng, radiusKm: _radius ?? 5)),
      child: Container(
        height: 48,
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: tk.line))),
        child: Row(children: [
          SvgIcon(Ic.pin, size: 16, color: selected ? tk.acc : tk.mute),
          const SizedBox(width: 10),
          Expanded(
            child: Text(c.name, style: TextStyle(fontSize: 14, fontWeight: selected ? FontWeight.w600 : FontWeight.w400, color: selected ? tk.acc : tk.ink)),
          ),
          Text(c.county, style: TextStyle(fontSize: 12, color: tk.mute)),
          if (selected) ...[const SizedBox(width: 8), SvgIcon(Ic.check, size: 16, strokeWidth: 2.4, color: tk.acc)],
        ]),
      ),
    );
  }
}
