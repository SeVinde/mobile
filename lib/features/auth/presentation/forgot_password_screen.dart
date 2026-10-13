import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/tokens.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/auth/auth_repository.dart';
import '../../../core/ui/widgets.dart';
import 'auth_layout.dart';

/// Parolă uitată: cere linkul/codul, apoi setează parola nouă cu codul primit.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _email = TextEditingController();
  final _token = TextEditingController();
  final _password = TextEditingController();
  bool _sent = false;
  bool _busy = false;
  String? _error;
  Map<String, String> _fields = {};

  @override
  void dispose() {
    _email.dispose();
    _token.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _request() async {
    FocusScope.of(context).unfocus();
    if (!emailRe.hasMatch(_email.text.trim())) {
      setState(() => _fields = {'email': 'Introdu o adresă de e-mail validă'});
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _fields = {};
    });
    try {
      await ref.read(authRepositoryProvider).forgotPassword(_email.text);
      if (mounted) setState(() => _sent = true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    FocusScope.of(context).unfocus();
    final f = <String, String>{};
    if (_token.text.trim().isEmpty) f['token'] = 'Introdu codul primit';
    if (_password.text.length < 8) f['new_password'] = 'Parola trebuie să aibă minim 8 caractere';
    setState(() {
      _fields = f;
      _error = null;
    });
    if (f.isNotEmpty) return;
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).resetPassword(token: _token.text, password: _password.text);
      if (!mounted) return;
      showToast(context, 'Parola a fost schimbată. Te poți autentifica.');
      context.canPop() ? context.pop() : context.go('/login');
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
    final tk = context.tk;
    return AuthLayout(
      back: true,
      title: 'Parolă uitată',
      subtitle: _sent
          ? 'Dacă adresa există în SeVinde, îți trimitem un e-mail cu un cod de resetare. Introdu-l mai jos.'
          : 'Îți trimitem pe e-mail un cod pentru a seta o parolă nouă.',
      children: [
        FormError(_error),
        if (!_sent) ...[
          AppField(
            label: 'E-mail',
            controller: _email,
            hint: 'nume@exemplu.ro',
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            error: _fields['email'],
            onSubmitted: (_) => _request(),
          ),
          const SizedBox(height: 20),
          PillButton(label: 'Trimite codul', loading: _busy, onTap: _request),
          const SizedBox(height: 16),
          Center(
            child: Tap(
              onTap: () => setState(() => _sent = true),
              child: Text('Am deja un cod', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: tk.acc)),
            ),
          ),
        ] else ...[
          AppField(label: 'Cod de resetare', controller: _token, error: _fields['token']),
          const SizedBox(height: 12),
          AppField(
            label: 'Parola nouă',
            controller: _password,
            obscure: true,
            helper: 'Minim 8 caractere',
            autofillHints: const [AutofillHints.newPassword],
            error: _fields['new_password'] ?? _fields['password'],
          ),
          const SizedBox(height: 20),
          PillButton(label: 'Setează parola', loading: _busy, onTap: _reset),
          const SizedBox(height: 16),
          Center(
            child: Tap(
              onTap: () => setState(() => _sent = false),
              child: Text('Retrimite codul', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: tk.acc)),
            ),
          ),
        ],
      ],
    );
  }
}
