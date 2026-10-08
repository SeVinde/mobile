import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/tokens.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/ui/widgets.dart';
import 'auth_layout.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.redirect, this.onSuccess});

  /// Unde se continuă după autentificare.
  final String? redirect;

  /// Pentru teste: înlocuiește navigarea de după succes.
  final VoidCallback? onSuccess;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _show = false;
  bool _busy = false;
  String? _error;
  Map<String, String> _fields = {};

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final f = <String, String>{};
    if (!emailRe.hasMatch(_email.text.trim())) f['email'] = 'Introdu o adresă de e-mail validă';
    if (_password.text.isEmpty) f['password'] = 'Introdu parola';
    setState(() {
      _fields = f;
      _error = null;
    });
    if (f.isNotEmpty) return;
    setState(() => _busy = true);
    try {
      final u = await ref.read(authControllerProvider.notifier).login(_email.text, _password.text);
      if (!mounted) return;
      showToast(context, 'Bine ai revenit, ${u.name.split(' ').first}!');
      if (widget.onSuccess != null) {
        widget.onSuccess!();
      } else {
        completeAuthNavigation(context, widget.redirect);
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
    final tk = context.tk;
    final q = widget.redirect == null ? '' : '?redirect=${Uri.encodeComponent(widget.redirect!)}';
    return AuthLayout(
      title: 'Intră în cont',
      subtitle: 'Salvează anunțuri, scrie vânzătorilor și publică gratuit.',
      children: [
        FormError(_error),
        AppField(
          fieldKey: const Key('login-email'),
          label: 'E-mail',
          controller: _email,
          hint: 'nume@exemplu.ro',
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.email],
          error: _fields['email'],
        ),
        const SizedBox(height: 12),
        AppField(
          fieldKey: const Key('login-password'),
          label: 'Parolă',
          controller: _password,
          obscure: !_show,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          autofillHints: const [AutofillHints.password],
          error: _fields['password'],
          suffix: EyeToggle(visible: _show, onTap: () => setState(() => _show = !_show)),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: Tap(
            onTap: () => context.push('/forgot'),
            child: Text('Ai uitat parola?', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: tk.acc)),
          ),
        ),
        const SizedBox(height: 20),
        PillButton(key: const Key('login-submit'), label: 'Intră în cont', loading: _busy, onTap: _submit),
        const SizedBox(height: 16),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('Nu ai cont? ', style: TextStyle(fontSize: 14, color: tk.mute)),
          Tap(
            onTap: () => context.push('/register$q'),
            child: Text('Creează unul', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: tk.acc)),
          ),
        ]),
        if (kDebugMode) ...[
          const SizedBox(height: 24),
          Center(
            child: Tap(
              onTap: () => setState(() {
                _email.text = 'ioana@sevinde.ro';
                _password.text = 'Parola123!';
              }),
              child: Text('Completează contul demo', style: TextStyle(fontSize: 12, color: tk.mute, decoration: TextDecoration.underline, decorationColor: tk.mute)),
            ),
          ),
        ],
      ],
    );
  }
}
