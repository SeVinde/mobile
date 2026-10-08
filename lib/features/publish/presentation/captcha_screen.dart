import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../app/config.dart';
import '../../../app/tokens.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/ui/svg_icon.dart';
import '../../../core/ui/widgets.dart';

/// Verificare reCAPTCHA: încarcă `GET /api/v1/captcha` într-un WebView.
/// Pagina apelează `window.Captcha.postMessage(token)`; ecranul se închide
/// întorcând tokenul (`context.pop(token)`).
class CaptchaScreen extends StatefulWidget {
  const CaptchaScreen({super.key});

  @override
  State<CaptchaScreen> createState() => _CaptchaScreenState();
}

class _CaptchaScreenState extends State<CaptchaScreen> {
  late final WebViewController _ctl;
  bool _loading = true;
  String? _error;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _ctl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel('Captcha', onMessageReceived: (m) => _finish(m.message))
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) => mounted ? setState(() => _loading = true) : null,
        onPageFinished: (_) => mounted ? setState(() => _loading = false) : null,
        onWebResourceError: (e) {
          if (e.isForMainFrame == false || !mounted) return;
          setState(() {
            _loading = false;
            _error = ApiException.network.message;
          });
        },
        onHttpError: (e) {
          if (!mounted) return;
          setState(() {
            _loading = false;
            _error = 'Verificarea nu este disponibilă momentan (HTTP ${e.response?.statusCode ?? '?'}).';
          });
        },
      ));
    _load();
  }

  void _load() {
    setState(() {
      _error = null;
      _loading = true;
    });
    _ctl.loadRequest(Uri.parse(captchaPageUrl));
  }

  void _finish(String token) {
    if (_done || token.trim().isEmpty) return;
    _done = true;
    Navigator.of(context).pop(token.trim());
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Scaffold(
      backgroundColor: tk.surf,
      body: Column(children: [
        Container(
          padding: EdgeInsets.only(top: topInset(context)),
          decoration: BoxDecoration(color: tk.surf, border: Border(bottom: BorderSide(color: tk.line))),
          child: SizedBox(
            height: 48,
            child: Row(children: [
              const SizedBox(width: 4),
              Tap(
                onTap: () => Navigator.of(context).pop(),
                semanticLabel: 'Renunță',
                child: SizedBox(width: 44, height: 44, child: Center(child: SvgIcon(Ic.close, size: 20, strokeWidth: 2, color: tk.ink))),
              ),
              Text('Verificare de securitate', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: tk.ink)),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(
            'Confirmă că nu ești robot. Publicarea anunțurilor este gratuită, iar verificarea ne ajută să oprim spamul.',
            style: TextStyle(fontSize: 13, color: tk.mute, height: 1.4),
          ),
        ),
        Expanded(
          child: _error != null
              ? Center(child: ErrorView(error: ApiException(code: 'network', message: _error!), onRetry: _load))
              : Stack(children: [
                  WebViewWidget(controller: _ctl),
                  if (_loading) Center(child: CircularProgressIndicator(color: tk.acc, strokeWidth: 2.4)),
                ]),
        ),
      ]),
    );
  }
}
