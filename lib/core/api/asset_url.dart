import '../../app/config.dart';

const _loopbackHosts = {'localhost', '127.0.0.1', '::1', '[::1]'};

/// Rescrie host-ul unui URL de imagine venit din API când backend-ul îl
/// generează cu `localhost` / `127.0.0.1`, dar aplicația vorbește cu API-ul
/// printr-un alt host (ex. emulatorul Android: `http://10.0.2.2:8080`).
///
/// Se înlocuiesc schema, host-ul și portul cu cele din [apiBaseUrl]; calea și
/// query-ul rămân neschimbate. URL-urile relative, goale, invalide sau cu alt
/// host decât loopback se întorc nemodificate.
String rewriteAssetUrl(String url, String apiBaseUrl) {
  if (url.isEmpty) return url;
  final img = Uri.tryParse(url);
  final api = Uri.tryParse(apiBaseUrl);
  if (img == null || api == null || !img.hasScheme || img.host.isEmpty || api.host.isEmpty) return url;
  if (!_loopbackHosts.contains(img.host.toLowerCase())) return url;
  if (img.host.toLowerCase() == api.host.toLowerCase()) return url;
  return img.replace(scheme: api.scheme, host: api.host, port: api.hasPort ? api.port : null).toString();
}

/// [rewriteAssetUrl] cu `API_BASE_URL` din configurație.
String resolveAssetUrl(String url) => rewriteAssetUrl(url, apiBaseUrl);
