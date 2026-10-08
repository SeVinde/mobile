import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/tokens.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/ui/svg_icon.dart';
import '../../../core/ui/widgets.dart';
import '../data/listings_repository.dart';

const reportReasons = {
  'scam': 'Înșelătorie sau fraudă',
  'prohibited': 'Produs sau serviciu interzis',
  'duplicate': 'Anunț duplicat',
  'wrong_category': 'Categorie greșită',
  'other': 'Alt motiv',
};

/// Motivele pentru raportarea unui utilizator.
const userReportReasons = {
  'scam': 'Înșelătorie sau fraudă',
  'harassment': 'Comportament abuziv sau hărțuire',
  'spam': 'Spam sau mesaje nedorite',
  'fake': 'Profil fals',
  'other': 'Alt motiv',
};

typedef ReportSubmit = Future<void> Function(WidgetRef ref, String reason, String details);

/// Sheet „Raportează anunțul” (`POST /listings/:id/report`).
Future<void> showReportSheet(BuildContext context, int listingId) => showGenericReportSheet(
      context,
      title: 'Raportează anunțul',
      reasons: reportReasons,
      submit: (ref, reason, details) => ref.read(listingsRepositoryProvider).report(listingId, reason: reason, details: details),
    );

/// Sheet de raportare generic (anunț / utilizator).
Future<void> showGenericReportSheet(
  BuildContext context, {
  required String title,
  required Map<String, String> reasons,
  required ReportSubmit submit,
}) async {
  final ok = await showSvSheet<bool>(context, title: title, builder: (_) => _ReportSheet(reasons: reasons, submit: submit));
  if (ok == true && context.mounted) showToast(context, 'Mulțumim! Am primit raportarea și o vom analiza.');
}

class _ReportSheet extends ConsumerStatefulWidget {
  const _ReportSheet({required this.reasons, required this.submit});
  final Map<String, String> reasons;
  final ReportSubmit submit;

  @override
  ConsumerState<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<_ReportSheet> {
  String? _reason;
  final _details = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_reason == null) {
      setState(() => _error = 'Alege un motiv.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.submit(ref, _reason!, _details.text.trim());
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.field('reason') ?? e.field('details') ?? e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final e in widget.reasons.entries)
        Tap(
          onTap: () => setState(() => _reason = e.key),
          child: Container(
            height: 48,
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: tk.line))),
            child: Row(children: [
              Expanded(child: Text(e.value, style: TextStyle(fontSize: 14, color: tk.ink))),
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _reason == e.key ? tk.acc : tk.surf,
                  border: Border.all(color: _reason == e.key ? tk.acc : tk.line, width: 1.5),
                ),
                child: _reason == e.key ? Center(child: SvgIcon(Ic.check, size: 12, strokeWidth: 3, color: tk.accInk)) : null,
              ),
            ]),
          ),
        ),
      const SizedBox(height: 12),
      AppField(controller: _details, hint: 'Detalii (opțional)', maxLines: 3, fontSize: 14),
      if (_error != null) ...[
        const SizedBox(height: 8),
        Text(_error!, style: TextStyle(fontSize: 12, color: tk.danger, fontWeight: FontWeight.w500)),
      ],
      const SizedBox(height: 14),
      PillButton(label: 'Trimite raportarea', loading: _busy, onTap: _send),
    ]);
  }
}
