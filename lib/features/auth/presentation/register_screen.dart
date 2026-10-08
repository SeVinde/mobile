import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/ui/widgets.dart';
import '../../pages/presentation/legal_consent_text.dart';
import 'auth_layout.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key, this.redirect});
  final String? redirect;

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  bool _show = false;
  bool _busy = false;
  String? _error;
  Map<String, String> _fields = {};

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final f = <String, String>{};
    if (_name.text.trim().length < 2) f['name'] = 'Introdu numele';
    if (!emailRe.hasMatch(_email.text.trim())) f['email'] = 'Introdu o adresă de e-mail validă';
    if (_password.text.length < 8) f['password'] = 'Parola trebuie să aibă minim 8 caractere';
    setState(() {
      _fields = f;
      _error = null;
    });
    if (f.isNotEmpty) return;
    setState(() => _busy = true);
    try {
      final u = await ref.read(authControllerProvider.notifier).register(
            name: _name.text,
            email: _email.text,
            password: _password.text,
            phone: _phone.text,
          );
      if (!mounted) return;
      showToast(context, 'Cont creat. Bun venit, ${u.name.split(' ').first}!');
      if (u.emailVerified) {
        completeAuthNavigation(context, widget.redirect);
      } else {
        // Codul de verificare a plecat deja pe e-mail; ecranul continuă apoi fluxul spre `redirect`.
        final r = widget.redirect;
        context.push('/verify-email?flow=register${r == null || r.isEmpty ? '' : '&redirect=${Uri.encodeComponent(r)}'}');
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _fields = e.fields;
        _error = e.message;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      back: true,
      title: 'Creează cont',
      subtitle: 'Gratuit, în mai puțin de un minut.',
      children: [
        FormError(_error),
        AppField(label: 'Nume', controller: _name, hint: 'Prenume Nume', autofillHints: const [AutofillHints.name], error: _fields['name']),
        const SizedBox(height: 12),
        AppField(
          label: 'E-mail',
          controller: _email,
          hint: 'nume@exemplu.ro',
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          error: _fields['email'],
        ),
        const SizedBox(height: 12),
        AppField(
          label: 'Telefon (opțional)',
          controller: _phone,
          hint: '07xx xxx xxx',
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumber],
          error: _fields['phone'],
        ),
        const SizedBox(height: 12),
        AppField(
          label: 'Parolă',
          controller: _password,
          obscure: !_show,
          helper: 'Minim 8 caractere',
          autofillHints: const [AutofillHints.newPassword],
          error: _fields['password'],
          onSubmitted: (_) => _submit(),
          suffix: EyeToggle(visible: _show, onTap: () => setState(() => _show = !_show)),
        ),
        const SizedBox(height: 20),
        PillButton(label: 'Creează cont', loading: _busy, onTap: _submit),
        const SizedBox(height: 12),
        const LegalConsentText(),
      ],
    );
  }
}
