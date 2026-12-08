<div align="center">

<img src="docs/images/logo.png" width="96" height="96" alt="SeVinde">

# SeVinde — aplicația mobilă

Anunțuri gratuite în România: cumperi, vinzi și negociezi direct din telefon.

Platforma: **[sevinde.app](https://sevinde.app)**

[![Android](https://github.com/SeVinde/mobile/actions/workflows/android.yml/badge.svg)](https://github.com/SeVinde/mobile/actions/workflows/android.yml)
[![Licență: AGPL-3.0](https://img.shields.io/badge/licen%C8%9B%C4%83-AGPL--3.0-0B7A55)](LICENSE)
[![Flutter 3](https://img.shields.io/badge/Flutter-3-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Platforme](https://img.shields.io/badge/platforme-Android%20%C2%B7%20iOS-0F1A14)](#build--release)

[Backend](https://github.com/SeVinde/backend) · [Admin](https://github.com/SeVinde/admin) · [Mobile](https://github.com/SeVinde/mobile)

**[Descarcă ultimul APK](https://github.com/SeVinde/mobile/releases/tag/latest)**

</div>

## Capturi de ecran

<table>
  <tr>
    <td align="center"><img src="docs/images/home.png" width="200" alt="Acasă"><br><sub>Acasă</sub></td>
    <td align="center"><img src="docs/images/results.png" width="200" alt="Rezultate"><br><sub>Rezultate căutare</sub></td>
    <td align="center"><img src="docs/images/map.png" width="200" alt="Hartă"><br><sub>Rezultate pe hartă</sub></td>
    <td align="center"><img src="docs/images/listing.png" width="200" alt="Anunț"><br><sub>Pagina anunțului</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/images/publish.png" width="200" alt="Publică"><br><sub>Publică anunț</sub></td>
    <td align="center"><img src="docs/images/chat.png" width="200" alt="Conversație"><br><sub>Conversație cu ofertă</sub></td>
    <td align="center"><img src="docs/images/home_dark.png" width="200" alt="Acasă, tema întunecată"><br><sub>Acasă (temă întunecată)</sub></td>
    <td align="center"><img src="docs/images/account_dark.png" width="200" alt="Cont, tema întunecată"><br><sub>Cont (temă întunecată)</sub></td>
  </tr>
</table>

<sub>Capturi din simulatorul iOS (iPhone 17 Pro), cu datele demo din seed-ul backend-ului.</sub>

## Funcționalități

- **Acasă:** categorii, căutări salvate cu anunțuri noi, hartă „Aproape de tine”, recomandări; oraș + rază persistate.
- **Căutare:** rezultate în listă, grilă sau pe hartă (OpenStreetMap, pastile de preț), filtre, sortare,
  căutări salvate cu notificări, paginare infinită.
- **Anunț:** galerie, specificații, descriere, vânzător cu rating, distribuire, favorite, mesaj sau apel.
- **Publicare și editare:** până la 10 fotografii (reordonabile), ciornă, previzualizare, verificare reCAPTCHA (WebView).
- **Mesaje și oferte:** conversații separate pe Cumpăr / Vând, oferte și contraoferte (acceptă, refuză), polling 4 s.
- **Cont:** anunțurile mele, oferte primite, istoric tranzacții, notificări, date personale și securitate,
  utilizatori blocați, profil public de vânzător cu evaluări.
- **Temă luminoasă și întunecată**, interfață în limba română, fontul Geist.

Toate ecranele: Acasă, Rezultate (listă/grilă/hartă, filtre, sortare, căutare salvată, paginare infinită), Anunț
(+ previzualizare), Publică/Editează (+ captcha WebView), Salvate, Mesaje, Conversație (oferte, polling 4 s),
sheet ofertă, Cont, Profil vânzător + Evaluări, Anunțurile mele, Notificări, Date personale și securitate,
Istoric tranzacții, Ajutor, Login / Înregistrare / Parolă uitată.

## Tehnologii

| Zonă | Folosit |
|---|---|
| UI | Flutter 3 (Material), designul „Runda 3: verde, modernizat”, tokeni `AppTokens` light/dark |
| Stare și navigare | Riverpod, go_router (`StatefulShellRoute`, gărzi de autentificare) |
| Rețea | Dio (Bearer, refresh automat la 401), `flutter_secure_storage` pentru tokenuri |
| Hartă | flutter_map + tile-uri OpenStreetMap |
| Altele | webview_flutter (reCAPTCHA), image_picker, share_plus, url_launcher, flutter_markdown_plus, google_fonts (Geist / Geist Mono, descărcat la prima rulare, apoi din cache) |

## Pornire rapidă

Ai nevoie de API-ul [SeVinde/backend](https://github.com/SeVinde/backend) pornit local (implicit `http://localhost:8080`).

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

HTTP fără TLS: build-urile Android debug/profile îl permit oriunde (pentru API-ul local); release-ul acceptă doar
HTTPS (`android/app/src/main/res/xml/network_security_config.xml`) — producția e `https://sevinde.krakiun.com`.
iOS are încă `NSAllowsArbitraryLoads` (pentru dezvoltare); de restrâns înainte de App Store.

### Conturi demo (seed backend)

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
                            StatefulShellRoute, gărzi de autentificare), shell (bara de jos 84 px cu blur),
                            licenses (atribuirea SeVinde, NOTICE + AGPL în pagina „Licențe”)
  core/
    api/                    ApiClient (Dio, Bearer, refresh automat la 401, ApiException din {error:{code,message,fields}})
    auth/                   TokenStore (secure storage), AuthRepository, AuthController (sesiune persistată), requireAuth
    models/                 User, Listing, Category, Conversation/Message/Offer, SavedSearch, notificări, recenzii…
    format/                 fmtPrice („1 200 lei”), relativeTime („azi, 10:24”, „ieri, 18:02”, „30 sept.”), plural…
    location/               oraș + rază (persistate)
    map/                    tile-uri OSM, pastile de preț, punct „aici”
    ui/                     SvgIcon (path-urile SVG din design / din /categories), widgeturi comune, toast, sheet-uri
  features/<home|search|listing|publish|favorites|chat|account|seller|auth|notifications|pages>/
    data/                   repository-uri peste ApiClient + provideri Riverpod
    presentation/           ecrane și widgeturi
test/                       formatare, parser SVG, logica ofertelor, card anunț, Login (ApiClient fals),
                            pagina anunțului, smoke test pentru toate ecranele (light + dark, 390×844)
docs/images/                capturile de ecran din acest README
```

## Build / Release

### Build automat Android (GitHub Actions)

`.github/workflows/android.yml` rulează analiza, testele și construiește APK-ul release:

| Eveniment | Rezultat |
|---|---|
| push pe `main` | APK semnat, publicat ca pre-release [`latest`](https://github.com/SeVinde/mobile/releases/tag/latest) |
| tag `v1.2.0` | release `v1.2.0` cu APK-ul (versionName = 1.2.0) |
| pull request | analiză + teste + build de verificare |
| manual | Actions → Android → Run workflow |

`versionCode` = numărul rulării. API-ul folosit: variabila de repo `API_BASE_URL`, implicit `https://sevinde.krakiun.com`.

### Semnare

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

### Branding (iconiță, splash)

Sursele sunt în `assets/branding/` (generate cu `python3 tool/gen_branding.py <Geist-Bold.ttf>`, Pillow).
După modificare: `dart run flutter_launcher_icons` (config `flutter_launcher_icons.yaml`) și
`dart run flutter_native_splash:create` (config `flutter_native_splash.yaml`).

## Ecosistem SeVinde

| Repo | Ce conține |
|---|---|
| [SeVinde/backend](https://github.com/SeVinde/backend) | API-ul Go (Gin, GORM, SQLite/PostgreSQL), docker-compose, deploy cu Caddy |
| [SeVinde/admin](https://github.com/SeVinde/admin) | Panoul de administrare (React, TypeScript, Mantine), servit de API la `/admin` |
| [SeVinde/mobile](https://github.com/SeVinde/mobile) | Aplicația mobilă Flutter pentru Android și iOS (acest repo) |

## Licență

SeVinde este software liber, publicat sub [GNU Affero General Public License v3.0](LICENSE)
(`AGPL-3.0-only`), cu termeni suplimentari conform secțiunii 7(b) — vezi [NOTICE](NOTICE):

- **Atribuire.** Copiile și versiunile modificate păstrează în codul sursă și în documentație mențiunea
  „Bazat pe SeVinde — [https://sevinde.app](https://sevinde.app)”, inclusiv linkul.
- **Atribuire în interfață.** Orice versiune cu interfață pentru utilizatori (inclusiv folosită de la
  distanță, prin rețea) afișează mențiunea, cu link funcțional, într-un loc ușor accesibil (ecran „Despre”,
  pagină de informații legale sau subsol).
- **Cod sursă.** Cine modifică programul și îl oferă utilizatorilor prin rețea le pune la dispoziție
  gratuit codul sursă complet al versiunii modificate, sub aceeași licență (secțiunea 13).

Acesta e doar un rezumat; textul în engleză din [NOTICE](NOTICE) și [LICENSE](LICENSE) prevalează.

În aplicație, mențiunea apare în **Cont → Despre**: „Bazat pe SeVinde” (link spre
[sevinde.app](https://sevinde.app)), „Cod sursă (AGPL-3.0)” (link spre acest repo) și
„Licențe” (textul NOTICE + AGPL-3.0 alături de licențele dependențelor).

**Bazat pe SeVinde — [https://sevinde.app](https://sevinde.app)**
