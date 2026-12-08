import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Licența proiectului (AGPL-3.0, cu termenii suplimentari din NOTICE).
const projectLicense = 'AGPL-3.0';

/// Mențiunea de atribuire cerută de NOTICE (secțiunea 7(b)); se păstrează cu tot cu link.
const attributionText = 'Bazat pe SeVinde';
const attributionUrl = 'https://sevinde.app';
const attributionHost = 'sevinde.app';

/// Codul sursă al aplicației mobile (AGPL-3.0, secțiunea 13).
const sourceCodeUrl = 'https://github.com/SeVinde/mobile';

/// Adaugă textul NOTICE + AGPL-3.0 (asset-urile `NOTICE` și `LICENSE`) în
/// pagina de licențe din Flutter (`showLicensePage`).
void registerAppLicense() {
  LicenseRegistry.addLicense(() async* {
    final notice = await rootBundle.loadString('NOTICE');
    final license = await rootBundle.loadString('LICENSE');
    yield LicenseEntryWithLineBreaks(const ['SeVinde'], '$notice\n\n$license');
  });
}
