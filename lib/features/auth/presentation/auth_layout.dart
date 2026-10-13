import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/tokens.dart';
import '../../../core/ui/svg_icon.dart';
import '../../../core/ui/widgets.dart';
import '../../home/presentation/home_screen.dart';

/// Schelet comun pentru Login / Înregistrare / Parolă uitată.
class AuthLayout extends StatelessWidget {
  const AuthLayout({super.key, required this.title, this.subtitle, required this.children, this.back = false, this.onClose});
  final String title;
  final String? subtitle;
  final List<Widget> children;

  /// `true` → săgeată înapoi; `false` → × (închide fluxul).
  final bool back;

  /// Acțiunea butonului din stânga sus (implicit: înapoi / acasă).
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Scaffold(
      backgroundColor: tk.surf,
      body: Column(children: [
        SizedBox(height: topInset(context)),
        SizedBox(
          height: 48,
          child: Row(children: [
            const SizedBox(width: 4),
            Tap(
              onTap: onClose ?? () => context.canPop() ? context.pop() : context.go('/'),
              semanticLabel: back ? 'Înapoi' : 'Închide',
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(child: SvgIcon(back ? Ic.back : Ic.close, size: back ? 22 : 20, strokeWidth: 2, color: tk.ink)),
              ),
            ),
          ]),
        ),
        Expanded(
          child: AutofillGroup(
            child: ListView(
              padding: EdgeInsets.fromLTRB(24, 8, 24, bottomPad(context) + 16),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                const Align(alignment: Alignment.centerLeft, child: SeVindeLogo(size: 32)),
                const SizedBox(height: 24),
                Text(title, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: -0.8, color: tk.ink)),
                if (subtitle != null) ...[
                  const SizedBox(height: 6),
                  Text(subtitle!, style: TextStyle(fontSize: 14, color: tk.mute, height: 1.45)),
                ],
                const SizedBox(height: 24),
                ...children,
              ],
            ),
          ),
        ),
      ]),
    );
  }
}

/// Mesaj de eroare general (sub formular).
class FormError extends StatelessWidget {
  const FormError(this.message, {super.key});
  final String? message;

  @override
  Widget build(BuildContext context) {
    if (message == null) return const SizedBox.shrink();
    final tk = context.tk;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: tk.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tk.danger.withValues(alpha: 0.3)),
      ),
      child: Text(message!, key: const Key('form-error'), style: TextStyle(fontSize: 13, color: tk.danger, fontWeight: FontWeight.w500)),
    );
  }
}

/// Afișează/ascunde parola.
class EyeToggle extends StatelessWidget {
  const EyeToggle({super.key, required this.visible, required this.onTap});
  final bool visible;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
        onTap: onTap,
        semanticLabel: visible ? 'Ascunde parola' : 'Arată parola',
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(visible ? 'Ascunde' : 'Arată', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.tk.acc)),
        ),
      );
}

final emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
