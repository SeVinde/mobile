# SeVinde – aplicația mobilă (Flutter)

[![Android](https://github.com/SeVinde/mobile/actions/workflows/android.yml/badge.svg)](https://github.com/SeVinde/mobile/actions/workflows/android.yml)

Aplicația de anunțuri SeVinde pentru Android și iOS (designul „Runda 3: verde, modernizat”).
API-ul și panoul de administrare sunt în [SeVinde/backend](https://github.com/SeVinde/backend).

**Descarcă ultimul APK:** [Releases → latest](https://github.com/SeVinde/mobile/releases/tag/latest)

## Rulare

```bash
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

HTTP fără TLS: build-urile Android debug/profile îl permit oriunde; release-ul doar către serverul
`162.55.47.131` (`android/app/src/main/res/xml/network_security_config.xml`). iOS are încă
`NSAllowsArbitraryLoads`. De restrâns după ce API-ul are HTTPS.

## Build automat Android (GitHub Actions)

`.github/workflows/android.yml` rulează analiza, testele și construiește APK-ul release:

| Eveniment | Rezultat |
|---|---|
| push pe `main` | APK semnat, publicat ca pre-release [`latest`](https://github.com/SeVinde/mobile/releases/tag/latest) |
| tag `v1.2.0` | release `v1.2.0` cu APK-ul (versionName = 1.2.0) |
| pull request | analiză + teste + build de verificare |
| manual | Actions → Android → Run workflow |

`versionCode` = numărul rulării. API-ul folosit: variabila de repo `API_BASE_URL`, implicit `http://162.55.47.131`.

Semnarea folosește secretele repo-ului `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`,
`ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`. Local, același keystore se configurează cu
`android/key.properties` (ignorat de git):

```properties
storeFile=/cale/absolută/sevinde-release.jks
storePassword=…
keyAlias=sevinde
keyPassword=…
```

Fără `key.properties`, `flutter build apk --release` semnează cu cheia de debug.

## Conturi demo (seed backend)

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

## Licență

SeVinde este software liber, publicat sub [GNU Affero General Public License v3.0](LICENSE)
(`AGPL-3.0-only`), cu termeni suplimentari conform secțiunii 7(b) — vezi [NOTICE](NOTICE):

- **Atribuire.** Copiile și versiunile modificate păstrează în codul sursă și în documentație mențiunea
  „Bazat pe SeVinde — https://github.com/SeVinde”, inclusiv linkul.
- **Atribuire în interfață.** Orice versiune cu interfață pentru utilizatori (inclusiv folosită de la
  distanță, prin rețea) afișează mențiunea, cu link funcțional, într-un loc ușor accesibil (ecran „Despre”,
  pagină de informații legale sau subsol).
- **Cod sursă.** Cine modifică programul și îl oferă utilizatorilor prin rețea le pune la dispoziție
  gratuit codul sursă complet al versiunii modificate, sub aceeași licență (secțiunea 13).

Acesta e doar un rezumat; textul în engleză din [NOTICE](NOTICE) și [LICENSE](LICENSE) prevalează.

În aplicație, mențiunea apare în **Cont → Despre**: „Bazat pe SeVinde” (link spre
[github.com/SeVinde](https://github.com/SeVinde)), „Cod sursă (AGPL-3.0)” (link spre acest repo) și
„Licențe” (textul NOTICE + AGPL-3.0 alături de licențele dependențelor).

**Bazat pe SeVinde — [https://github.com/SeVinde](https://github.com/SeVinde)**
