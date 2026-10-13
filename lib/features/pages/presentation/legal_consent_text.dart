import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/tokens.dart';

/// „Creând un cont ești de acord cu Termenii și condițiile și Politica de
/// confidențialitate” – cu linkuri spre `/pages/terms` și `/pages/privacy`.
class LegalConsentText extends StatefulWidget {
  const LegalConsentText({super.key});

  @override
  State<LegalConsentText> createState() => _LegalConsentTextState();
}

class _LegalConsentTextState extends State<LegalConsentText> {
  late final _terms = TapGestureRecognizer()..onTap = () => context.push('/pages/terms');
  late final _privacy = TapGestureRecognizer()..onTap = () => context.push('/pages/privacy');

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final link = TextStyle(color: tk.acc, fontWeight: FontWeight.w600);
    return Text.rich(
      key: const Key('legal-consent'),
      TextSpan(children: [
        const TextSpan(text: 'Creând un cont ești de acord cu '),
        TextSpan(text: 'Termenii și condițiile', style: link, recognizer: _terms),
        const TextSpan(text: ' și '),
        TextSpan(text: 'Politica de confidențialitate', style: link, recognizer: _privacy),
        const TextSpan(text: '.'),
      ]),
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 12, color: tk.mute, height: 1.45),
    );
  }
}
