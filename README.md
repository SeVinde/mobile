# SeVinde – aplicația mobilă (Flutter)

Aplicația de anunțuri SeVinde pentru Android și iOS. UI-ul reproduce designul
„Runda 3: verde, modernizat” din `../design/TarabaModern.dc.html`; contractul API este în `../docs/SPEC.md` §3.

## Rulare

```bash
cd mobile
flutter pub get
# backend local (implicit http://localhost:8080)
flutter run --dart-define=API_BASE_URL=http://localhost:8080
# emulator Android: gazda e la 10.0.2.2
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
# dispozitiv fizic: IP-ul calculatorului din rețeaua locală
flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8080
```

Opțional, pentru QA/capturi: `--dart-define=INITIAL_ROUTE=/listing/3` pornește direct pe o rută.

Verificări:

```bash
flutter analyze
flutter test
flutter build apk --debug
flutter build ios --simulator --no-codesign
```

HTTP fără TLS este permis în dev (Android `usesCleartextTraffic`, iOS `NSAllowsArbitraryLoads`) –
de restrâns înainte de publicarea în magazine.

## Conturi demo (seed backend, SPEC §4)

| Rol   | E-mail              | Parolă      |
|-------|---------------------|-------------|
| user  | `ioana@sevinde.ro`  | `Parola123!` |
| user  | `radu@`, `andrei@`, `ana@`, `mihai@`, `elena@sevinde.ro` | `Parola123!` |
| admin | `admin@sevinde.ro`  | `Admin123!` |

În build-urile debug, ecranul Login are linkul „Completează contul demo”.

## Structură

```
lib/
  main.dart                 → app/main.dart (bootstrap)
  app/                      config (API_BASE_URL), tokens (AppTokens light/dark), theme, router (go_router +
                            StatefulShellRoute, gărzi de autentificare), shell (bara de jos 84 px cu blur)
  core/
    api/                    ApiClient (Dio, Bearer, refresh automat la 401, ApiException din {error:{code,message,fields}})
    auth/                   TokenStore (secure storage), AuthRepository, AuthController (sesiune persistată), requireAuth
    models/                 User, Listing, Category, Conversation/Message/Offer, SavedSearch, notificări, recenzii…
    format/                 fmtPrice („1 200 lei”), relativeTime („azi, 10:24”, „ieri, 18:02”, „30 sept.”), plural…
    location/               oraș + rază (persistate)
    map/                    tile-uri OSM, pastile de preț, punct „aici”
    ui/                     SvgIcon (path-urile SVG din design / din /categories), widgeturi comune, toast, sheet-uri
  features/<home|search|listing|publish|favorites|chat|account|seller|auth|notifications>/
    data/                   repository-uri peste ApiClient + provideri Riverpod
    presentation/           ecrane și widgeturi
test/                       formatare, parser SVG, logica ofertelor, card anunț, Login (ApiClient fals),
                            pagina anunțului, smoke test pentru toate ecranele (light + dark, 390×844)
```

Ecrane: Acasă, Rezultate (listă/grilă/hartă, filtre, sortare, căutare salvată, paginare infinită), Anunț
(+ previzualizare), Publică/Editează (+ captcha WebView), Salvate, Mesaje, Conversație (oferte, polling 4 s),
sheet ofertă, Cont, Profil vânzător + Evaluări, Anunțurile mele, Notificări, Date personale și securitate,
Istoric tranzacții, Ajutor, Login / Înregistrare / Parolă uitată.

Fontul Geist / Geist Mono vine prin `google_fonts` (descărcat la prima rulare, apoi din cache).

## Branding (iconiță, splash)

Sursele sunt în `assets/branding/` (generate cu `python3 tool/gen_branding.py <Geist-Bold.ttf>`, Pillow).
După modificare: `dart run flutter_launcher_icons` (config `flutter_launcher_icons.yaml`) și
`dart run flutter_native_splash:create` (config `flutter_native_splash.yaml`).
