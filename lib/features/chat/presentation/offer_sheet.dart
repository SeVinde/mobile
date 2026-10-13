import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/tokens.dart';
import '../../../core/format/format.dart';
import '../../../core/ui/widgets.dart';

/// Suma inițială propusă: 90% din preț, rotunjit la 10.
double initialOffer(double ask) => ask <= 0 ? 10 : ((ask * 0.9) / 10).round() * 10.0;

/// Pasul stepper-ului: 10 sub 1 000 lei, 50 peste.
double offerStep(double ask) => ask > 1000 ? 50 : 10;

/// Sheet „Fă o ofertă” / „Contraofertă”. Întoarce suma aleasă.
Future<double?> showOfferSheet(
  BuildContext context, {
  required double askPrice,
  String currency = 'RON',
  String title = 'Fă o ofertă',
  String askLabel = 'Preț cerut',
  double? start,
  bool toSeller = true,
}) {
  return showSvSheet<double>(
    context,
    title: title,
    builder: (_) => _OfferSheet(ask: askPrice, currency: currency, askLabel: askLabel, start: start, toSeller: toSeller),
  );
}

class _OfferSheet extends StatefulWidget {
  const _OfferSheet({required this.ask, required this.currency, required this.askLabel, this.start, this.toSeller = true});
  final double ask;
  /// Destinatarul ofertei e vânzătorul (altfel cumpărătorul – contraofertă de la vânzător).
  final bool toSeller;
  final String currency;
  final String askLabel;
  final double? start;

  @override
  State<_OfferSheet> createState() => _OfferSheetState();
}

class _OfferSheetState extends State<_OfferSheet> {
  late double _offer = widget.start ?? initialOffer(widget.ask);
  double get _step => offerStep(widget.ask);
  String _fmt(double v) => fmtPrice(v, currency: widget.currency);

  Future<void> _edit() async {
    final tk = context.tk;
    final ctl = TextEditingController(text: _offer.round().toString());
    final v = await showDialog<double>(
      context: context,
      barrierColor: tk.scrim,
      builder: (ctx) => AlertDialog(
        title: Text('Suma ofertei', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: tk.ink)),
        content: AppField(
          controller: ctl,
          keyboardType: TextInputType.number,
          suffix: Padding(padding: const EdgeInsets.only(right: 12), child: Text(currencyLabel(widget.currency), style: TextStyle(color: tk.mute))),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Renunță', style: TextStyle(color: tk.mute))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, double.tryParse(ctl.text.replaceAll(' ', '').replaceAll(',', '.'))),
            child: Text('Gata', style: TextStyle(color: tk.acc, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
    ctl.dispose();
    if (v != null && v > 0) setState(() => _offer = v);
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    Widget stepBtn(String s, VoidCallback onTap, Border border) => Tap(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Container(
            width: 52,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(border: border),
            child: Text(s, style: TextStyle(fontSize: 22, color: tk.ink)),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: tk.surf2, borderRadius: BorderRadius.circular(12)),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(widget.askLabel, style: TextStyle(fontSize: 13, color: tk.mute)),
            Text(_fmt(widget.ask), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: tk.ink)),
          ]),
        ),
        const SizedBox(height: 12),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(border: Border.all(color: tk.line), borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            stepBtn('−', () => setState(() => _offer = (_offer - _step).clamp(_step, double.infinity)), Border(right: BorderSide(color: tk.line))),
            Expanded(
              child: Tap(
                onTap: _edit,
                semanticLabel: 'Modifică suma',
                child: Text(
                  _fmt(_offer),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, fontFeatures: tabular, color: tk.ink),
                ),
              ),
            ),
            stepBtn('+', () => setState(() => _offer += _step), Border(left: BorderSide(color: tk.line))),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          for (final pc in const [5, 10, 15]) ...[
            if (pc != 5) const SizedBox(width: 6),
            Expanded(
              child: Tap(
                onTap: () => setState(() => _offer = ((widget.ask * (1 - pc / 100)) / 10).round() * 10.0),
                child: Container(
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(border: Border.all(color: tk.line), borderRadius: BorderRadius.circular(12)),
                  child: Text('−$pc%', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: tk.ink)),
                ),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 12),
        Text(
          '${widget.toSeller ? 'Vânzătorul' : 'Cumpărătorul'} poate accepta, refuza sau trimite o contraofertă. Oferta expiră în 48 de ore.',
          style: TextStyle(fontSize: 12, color: tk.mute, height: 1.45),
        ),
        const SizedBox(height: 12),
        PillButton(label: 'Trimite oferta · ${_fmt(_offer)}', onTap: () => Navigator.of(context).pop(_offer)),
      ],
    );
  }
}
