import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/tokens.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/auth_repository.dart';
import '../../../core/ui/widgets.dart';
import 'auth_layout.dart';

/// Lungimea codului de verificare.
const verifyCodeLength = 6;

/// Pauza dintre două retrimiteri ale codului.
const resendCooldown = Duration(seconds: 60);

/// „Verifică e-mailul”: cod de 6 cifre (`POST /auth/verify-email`).
///
/// [afterRegister] = deschis imediat după înregistrare: la succes sau „Mai
/// târziu” se continuă fluxul de autentificare spre [redirect]. Altfel (din
/// Cont / Date personale) ecranul doar se închide.
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key, this.afterRegister = false, this.redirect, this.onDone});
  final bool afterRegister;
  final String? redirect;

  /// Pentru teste: înlocuiește navigarea de la final.
  final VoidCallback? onDone;

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  Timer? _timer;
  int _left = resendCooldown.inSeconds;
  bool _busy = false;
  bool _resending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _code.addListener(_onChanged);
    _focus.addListener(() => setState(() {}));
    _startCooldown();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _left = resendCooldown.inSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _left--);
      if (_left <= 0) t.cancel();
    });
  }

  void _onChanged() {
    setState(() {
      // Eroarea dispare când utilizatorul începe să scrie un cod nou.
      if (_error != null && _code.text.isNotEmpty && _code.text.length < verifyCodeLength) _error = null;
    });
    if (_code.text.length == verifyCodeLength && !_busy) _submit();
  }

  void _finish() {
    if (widget.onDone != null) return widget.onDone!();
    if (widget.afterRegister) {
      completeAuthNavigation(context, widget.redirect);
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go('/account');
    }
  }

  Future<void> _submit() async {
    final code = _code.text.trim();
    if (code.length != verifyCodeLength) {
      setState(() => _error = 'Introdu cele $verifyCodeLength cifre ale codului');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final u = await ref.read(authRepositoryProvider).verifyEmail(code);
      final auth = ref.read(authControllerProvider.notifier);
      if (u != null) auth.updateUser(u);
      await auth.refreshMe();
      if (!mounted) return;
      _focus.unfocus();
      showToast(context, 'E-mailul a fost verificat.');
      _finish();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.field('code') ?? e.message);
      _code.clear();
      _focus.requestFocus();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    if (_left > 0 || _resending) return;
    setState(() => _resending = true);
    try {
      await ref.read(authRepositoryProvider).resendVerification();
      if (!mounted) return;
      showToast(context, 'Ți-am trimis un cod nou.');
      _startCooldown();
    } on ApiException catch (e) {
      if (!mounted) return;
      showError(context, e);
      if (e.statusCode == 429 || e.code == 'rate_limited') _startCooldown();
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final email = ref.watch(authControllerProvider.select((s) => s.user?.email));
    final text = _code.text;
    return AuthLayout(
      back: !widget.afterRegister,
      // După înregistrare contul există deja: × înseamnă „Mai târziu”, nu înapoi la formular.
      onClose: widget.afterRegister ? _finish : null,
      title: 'Verifică e-mailul',
      subtitle: email == null
          ? 'Ți-am trimis un cod de $verifyCodeLength cifre pe e-mail.'
          : 'Ți-am trimis un cod de $verifyCodeLength cifre la $email.',
      children: [
        // Un singur câmp (paste, autocompletare „one-time code”) desenat ca 6 căsuțe.
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            _focus.requestFocus();
            SystemChannels.textInput.invokeMethod<void>('TextInput.show');
          },
          child: Stack(children: [
            Positioned.fill(
              child: Opacity(
                opacity: 0,
                child: TextField(
                  key: const Key('verify-code'),
                  controller: _code,
                  focusNode: _focus,
                  autofocus: false,
                  enabled: !_busy,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(verifyCodeLength)],
                  showCursor: false,
                  enableInteractiveSelection: false,
                  onSubmitted: (_) => _submit(),
                  decoration: const InputDecoration(border: InputBorder.none, counterText: ''),
                ),
              ),
            ),
            IgnorePointer(
              child: Row(children: [
                for (var i = 0; i < verifyCodeLength; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(child: _box(context, i, text)),
                ],
              ]),
            ),
          ]),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, key: const Key('verify-error'), style: TextStyle(fontSize: 13, color: tk.danger, fontWeight: FontWeight.w500)),
        ],
        const SizedBox(height: 20),
        PillButton(label: 'Verifică', loading: _busy, onTap: text.length == verifyCodeLength ? _submit : null),
        const SizedBox(height: 16),
        Center(
          child: Tap(
            onTap: _left > 0 || _resending ? null : _resend,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: _resending
                  ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: tk.acc))
                  : Text(
                      _left > 0 ? 'Retrimite codul în ${_left}s' : 'Retrimite codul',
                      key: const Key('verify-resend'),
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _left > 0 ? tk.mute : tk.acc, fontFeatures: tabular),
                    ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Center(
          child: Tap(
            onTap: _busy ? null : _finish,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Text('Mai târziu', key: const Key('verify-later'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: tk.mute)),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Nu găsești e-mailul? Verifică și dosarul Spam. Poți confirma adresa oricând din Cont.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: tk.mute, height: 1.4),
        ),
      ],
    );
  }

  Widget _box(BuildContext context, int i, String text) {
    final tk = context.tk;
    final filled = i < text.length;
    final active = _focus.hasFocus && (i == text.length || (i == verifyCodeLength - 1 && text.length == verifyCodeLength));
    final color = _error != null ? tk.danger : (active ? tk.acc : (filled ? tk.ink.withValues(alpha: 0.35) : tk.line));
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      height: 54,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled ? tk.surf : tk.surf2,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color, width: active || _error != null ? 1.6 : 1),
      ),
      child: Text(
        filled ? text[i] : '',
        key: ValueKey('verify-box-$i'),
        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: tk.ink, fontFeatures: tabular),
      ),
    );
  }
}
