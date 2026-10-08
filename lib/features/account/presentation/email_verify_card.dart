import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/tokens.dart';
import '../../../core/models/models.dart';
import '../../../core/ui/svg_icon.dart';
import '../../../core/ui/widgets.dart';

/// Nuanțele galben-verzi ale avertismentului „E-mailul nu este verificat”.
({Color bg, Color border, Color fg, Color icon}) _lime(AppTokens tk) => tk.isDark
    ? (bg: const Color(0xFF232B12), border: const Color(0xFF3F4D1C), fg: const Color(0xFFDDE8B0), icon: const Color(0xFFC5DA6B))
    : (bg: const Color(0xFFF4F8DC), border: const Color(0xFFDCE6A3), fg: const Color(0xFF3A4513), icon: const Color(0xFF7A8F1E));

/// Card în Cont când `email_verified == false` → ecranul „Verifică e-mailul”.
class EmailVerifyCard extends StatelessWidget {
  const EmailVerifyCard({super.key, required this.user});
  final User user;

  @override
  Widget build(BuildContext context) {
    if (user.emailVerified) return const SizedBox.shrink();
    final c = _lime(context.tk);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Tap(
        onTap: () => context.push('/verify-email'),
        semanticLabel: 'E-mailul nu este verificat. Verifică acum',
        child: Container(
          key: const Key('email-verify-card'),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.border)),
          child: Row(children: [
            SvgIcon(Ic.offers, size: 20, strokeWidth: 1.8, color: c.icon),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  const TextSpan(text: 'E-mailul nu este verificat'),
                  TextSpan(text: ' · ', style: TextStyle(color: c.fg.withValues(alpha: 0.6))),
                  const TextSpan(text: 'Verifică acum', style: TextStyle(fontWeight: FontWeight.w700, decoration: TextDecoration.underline)),
                ]),
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.fg),
              ),
            ),
            SvgIcon(Ic.chevronRight, size: 14, strokeWidth: 2, color: c.icon),
          ]),
        ),
      ),
    );
  }
}

/// Badge „Verificat” / „Neverificat” lângă adresa de e-mail.
class EmailVerifiedBadge extends StatelessWidget {
  const EmailVerifiedBadge({super.key, required this.verified});
  final bool verified;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final c = _lime(tk);
    final badge = Container(
      key: Key(verified ? 'email-badge-verified' : 'email-badge-unverified'),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: verified ? tk.okSoft : c.bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: verified ? tk.okSoft : c.border),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (verified) ...[SvgIcon(Ic.check, size: 11, strokeWidth: 2.6, color: tk.ok), const SizedBox(width: 3)],
        Text(verified ? 'Verificat' : 'Neverificat',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: verified ? tk.ok : c.fg)),
      ]),
    );
    if (verified) return badge;
    return Tap(onTap: () => context.push('/verify-email'), semanticLabel: 'Neverificat. Verifică e-mailul', child: badge);
  }
}
