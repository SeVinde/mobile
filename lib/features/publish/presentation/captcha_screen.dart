import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../app/config.dart';
import '../../../app/tokens.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/models/models.dart';
import '../../../core/ui/svg_icon.dart';
import '../../../core/ui/widgets.dart';
import '../../home/data/catalog_repository.dart';

/// Deschide verificarea captcha (dacă e activată pe server).
/// Întoarce tokenul, `null` dacă captcha e dezactivată, `''` dacă utilizatorul a renunțat.
Future<String?> requestCaptchaToken(BuildContext context, WidgetRef ref) async {
  final cfg = await ref.read(catalogRepositoryProvider).captchaConfig();
  if (!cfg.enabled) return null;
  if (!context.mounted) return '';
  final token = await context.push<String>('/captcha');
  if (token == null || token.isEmpty) {
    if (context.mounted) showToast(context, 'Publicarea necesită verificarea de securitate.');
    return '';
  }
  return token;
}

/// Backend-ul cere captcha la prima publicare a unei ciorne (`published_at` lipsă).
bool needsCaptchaToActivate(Listing l) => l.status == 'draft' && l.publishedAt == null;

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
        // Linkurile din subsolul paginii („Bazat pe SeVinde” → sevinde.app, cod sursă →
        // github.com) se deschid în browser, nu în locul verificării.
        onNavigationRequest: (r) {
          final uri = Uri.tryParse(r.url);
          final external = r.isMainFrame &&
              !r.url.startsWith(captchaPageUrl) &&
              uri != null &&
              const {'github.com', 'sevinde.app', 'www.sevinde.app'}.contains(uri.host);
          if (!external) return NavigationDecision.navigate;
          launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
          return NavigationDecision.prevent;
        },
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
