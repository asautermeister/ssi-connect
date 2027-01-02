# Offene Punkte

GitHub-Issues sind für dieses Repository abgeschaltet, deshalb stehen
Fehler und Ideen hier. Erledigtes wird gelöscht – die Historie steht im
Git-Log.

## Fehler

### Der zugeordnete Tauchplatz wird nicht gespeichert

Nichts sieht kaputt aus, aber eine ausdrückliche Entscheidung geht
verloren: der Platz, den man einem Tauchgang zuordnet, lebt nur im State
der Detailansicht (`DiveDetailScreen`, `DiveSite? _site`). Es gibt keine
Ablage pro Tauchgang.

**Zwei Folgen, die zweite wiegt schwerer:**

1. **Bildschirm verlassen, zurückkommen – weg.** In der Praxis kaum zu
   merken, weil der Umkreis-Vorschlag wieder dasteht und ein Tipp genügt.
   Ärgerlich wird es bei einem Platz, den man von Hand eingetragen und
   nicht über den Vorschlag bestätigt hat.
2. **Der Tauchtag am Stück überträgt überhaupt keinen Platz.**
   `DiveQrBatchScreen` ruft den Payload-Builder ohne `site` auf, kann es
   auch gar nicht anders – der Platz steht nirgends, wo dieser Bildschirm
   ihn herbekäme. Ausgerechnet der Weg, der für den Bootstag gebaut wurde,
   liefert also `site:` nie mit.

**Gemeinsame Wurzel, eine Behebung.** Eine Zuordnung `Tauchgangs-ID →
Platznummer` im verschlüsselten Speicher, wie sie für den
Übernahme-Haken schon existiert (`ExportedDivesRepository` ist die
Vorlage). Die Detailansicht liest und schreibt daraus, der Tauchtag-Export
liest nur.

**Beim Bauen aufpassen:** Der Umkreis-Vorschlag bleibt ein Vorschlag. Ein
gespeicherter Platz gewinnt gegen ihn, und ein von Hand entfernter darf
nicht beim nächsten Öffnen wieder auftauchen – dieselbe Vorrang-Regel wie
beim Übernahme-Haken.

**Nebeneffekt, wenn es liegt:** Damit wäre auch ein Filter „ohne
Tauchplatz" auf der Tauchgangs-Liste möglich, der heute nicht geht, weil
niemand weiß, welche Tauchgänge einen haben.

## Aufräumen und Härten

Aus einem Durchgang durch den ganzen Code am 23.10.2026, einmal auf
Sicherheit (an OWASP entlang) und einmal auf Überflüssiges. **Nichts
davon ist kritisch**, und vieles ist ausdrücklich in Ordnung: keine
TLS-Overrides, kein Cleartext-Traffic, keine ATS-Ausnahme, der
Cookie-Jar nur im Speicher, `Authorization`-Header nie im Log, nur die
Kamera-Berechtigung, und jede Ablage ohne Ausnahme über
`FlutterSecureStorage` – beim dritten Durchgang nachgezählt: vierzehn
Schlüssel in neun Dateien, kein `SharedPreferences`, kein eigener
Dateizugriff.

Erledigt und deshalb hier nicht mehr aufgeführt: das fehlende Escaping
der QR-Payloads, die Personendaten Dritter im API-Log, `allowBackup` und
vier nicht mehr aufgerufene Member. Steht im Git-Log.

**Zweiter Durchgang am 23.11.2026**, nach dem Merge von #22, über alles
seither Dazugekommene — Personal API, Schlüssel-Bildschirm, Browser-Kanal,
Konsolen-Log, Tauchgangsnummern. Kein neuer Sicherheitsbefund:

- Der Browser-Kanal (`lib/net/browser.dart`) lässt **nur `https`** durch,
  und beide nativen Seiten prüfen das noch einmal selbst. Kein allgemeiner
  Intent-Starter.
- Die Konsolenzeile im Debug-Build trägt Methode, URL, Status und Fehler –
  **keine Rumpfdaten**. Der bekannte Punkt bleibt, dass der Query-String
  nicht redigiert wird; heute reist dort nichts Geheimes.
- Der Personal API Key steht nur im Sitzungsmodell und im Keystore. Er
  landet in keiner Log-Zeile und in keiner Fehlermeldung.
- **Nachtrag (Review 23.11.):** Das *Token* dagegen schon. Der Tausch
  antwortet mit dem nackten JWT als Text, und die Schwärzung griff nur
  hinter einem Feldnamen. Jetzt wird alles in JWT-Form geschwärzt
  (`_sanitizeString`), mit Test.

Gefunden und behoben: drei l10n-Strings, die mit dem Schlüssel-Bildschirm
angelegt und nie benutzt wurden.

**Dritter Durchgang am 23.12.2026**, nach dem Merge von #23. Neu dazu kam
seither wenig – die Token-Schwärzung oben, der entfallene
`Features`-Schalter – und die Prüfung fiel entsprechend ruhig aus. Zwei
Dinge wurden trotzdem gemacht, beide mit Test:

- **Der Query-String wird jetzt redigiert.** Der Punkt stand seit dem
  ersten Durchgang hier und ist erledigt: `_fullUrl` schwärzt einen
  Query-Wert, dessen Name verrät, dass er geheim ist, und lässt die Zeile
  danach durch dieselbe textuelle Schwärzung laufen wie einen Rumpf. Grund,
  es jetzt zu tun: Diese Zeile ist die einzige, die auch auf der
  Debug-Konsole landet – Rumpfdaten tun das nie.
- **Der Personal API Key wird überall geschwärzt, wo seine Form auftaucht.**
  Er reist in einem Header, und Header werden nicht geloggt – aber ein
  Schlüssel wiegt schwerer als ein Token: Er lebt bis zu ein Jahr und holt
  sich jederzeit ein neues. Statt darauf zu bauen, dass kein Endpunkt ihn je
  zurückschreibt, wird `GCDC_` plus vier Teile geschwärzt.

Abhängigkeiten, geprüft gegen die Advisories auf pub.dev (nicht nur die
Versionsnummern): **kein bekannter Treffer** betrifft eine eingesetzte
Version. Die drei Pakete mit Advisories sind längst darüber hinaus – `dio`
5.11.1 (behoben in 5.0.0), `archive` 4.5.2 (3.3.8), `http` 1.6.0 (0.13.3).
Abrufbar unter `https://pub.dev/api/packages/<name>/advisories`; die
OSV-Datenbank selbst ist aus diesem Container nicht erreichbar.

**Vierter Durchgang am 26.12.2026**, nach dem Merge von #25. Dazugekommen
war seither nur das Icon und die Versionsnummer – kein Zeilchen in `lib`.
Der Durchgang ging deshalb nicht noch einmal über das Neue, sondern über
die Invarianten, und fand zwei Dinge:

- **`site:` ging ungeschützt in den QR-Payload.** Es war das einzige
  Feld mit einem String-Wert ohne `ssiPayloadValue()`. Harmlos, solange
  jede Quelle Ziffern liefert – `_idOf` in `SsiApiClient` und
  `DiveSite.parseSiteId` verlangen beide `^\d+$` –, aber das sind zwei
  Prüfungen in zwei anderen Dateien, und der Payload-Bauer würde eine
  dritte Quelle ohne Prüfung nicht bemerken. Genau so eine Quelle steht
  weiter unten auf der Liste: Beim Teilen von Tauchplätzen baut ein
  gescannter Code einen `DiveSite` aus fremdem Text. Jetzt escaped, mit
  Test in der Gruppe `SsiQrPayloadBuilder injection`.
- **`assets/branding/logo-hero.png` wurde in jedes Build kopiert, ohne
  je geladen zu werden.** Es ist der Kopf des README und wird von GitHub
  gelesen, nicht von der App; 54 KB in jedem APK und IPA seit a7b5ebd.
  Der Eintrag unter `flutter: assets:` ist weg, die Datei bleibt.
  `test/pubspec_assets_test.dart` prüft beide Richtungen: nichts
  Deklariertes, das `lib` nicht nennt, und nichts aus `lib` Geladenes,
  das nicht deklariert ist. Das Icon-Verzeichnis war nie betroffen –
  `flutter_launcher_icons` schreibt zur Generierzeit in die
  Plattformordner, `assets/icon/motif.png` reist also nicht mit.

Geprüft und unverändert in Ordnung: vierzehn Schlüssel über
`FlutterSecureStorage` in neun Dateien, kein `SharedPreferences`, kein
`path_provider`, kein eigener Dateizugriff, kein `print`. Von 293
l10n-Strings ist keiner ungenutzt (die zwei Treffer eines Scans sind
`isSupported`/`shouldReload`, siehe unten). Advisories erneut abgefragt:
dieselben drei Pakete, dieselben Fixversionen, keine neue seit dem 23.12.
Der Scan auf nicht mehr aufgerufenen Code meldete 41 Kandidaten – jeder
einzeln nachgesehen, jeder eine lokale Variable, ein Mixin-Member oder
ein schon dokumentierter Fall. Nichts gelöscht.

Im selben Zug erledigt: Der README-Kopf zeigte noch das alte Logo –
Taucher über aufgeschlagenem Logbuch –, während das App-Icon seit 1.3.5
die QR-Welle ist. Beides kommt jetzt aus `assets/icon/motif.png`, gezeichnet
von `tool/generate_branding.dart`. Dazu eine Ablauf-Grafik, die zeigt, wie
wenig der Kette Garmin-Uhr → SSI-App überhaupt diese App ist.

**Fünfter Durchgang am 28.12.2026**, nach dem Merge von #27. Dazu kam das
Teilen der Tauchplätze – und damit das erste Mal, dass diese App eine Datei
mit Nutzerdaten aus ihrem eigenen Speicher heraus schreibt. Der Durchgang
ging deshalb vor allem dorthin, und fand einen Punkt:

- **Der Datei-Auswähler ließ Klartext-Kopien liegen.** Jedes Byte, das
  diese App behält, liegt im verschlüsselten Keystore – `file_picker` weiß
  das nicht. An den Plugins nachgelesen, nicht vermutet: Beim Auswählen
  kopiert Android die Datei nach `cacheDir/file_picker/<millis>/<name>`
  (`FileUtils.kt`), iOS nach `NSTemporaryDirectory()`. Beim Speichern
  schreibt iOS die Bytes in eine temporäre Datei und exportiert *die* über
  den Dokument-Picker (`IOSFilePickerHandler.swift`) – `saveFile` löscht
  sie nie. Beides liegt in der Sandbox und in keiner Sicherung, liest also
  niemand sonst; eine Klartext-Liste, die sagt, wo diese Person taucht, hat
  nach der Übergabe trotzdem nichts mehr herumzuliegen. `clearTemporaryFiles`
  ist die Antwort des Plugins auf genau das und musste nur gerufen werden –
  jetzt in beide Richtungen, mit Test und Gegenprobe. **Der FIT-Import war
  seit jeher genauso betroffen** und ist mit erledigt.
- Im selben Zug zusammengezogen: Auswählen, Lesen und die zwei
  Fehlermeldungen standen in beiden Import-Wegen gleich. Jetzt einmal in
  `lib/ui/picked_file.dart`, wo auch der Beleg steht.

Geprüft und in Ordnung: **keine neue Berechtigung.** Nicht angenommen,
sondern am Manifest des Plugins nachgezählt – `android_file_picker` 1.1.1
deklariert einen `<queries>`-Eintrag für `GET_CONTENT` und keine einzige
`uses-permission`; im App-Manifest steht weiterhin nur die Kamera. Nichts
reist mit, was nicht in der Payload-Zeile steht. Jedes Feld des neuen
QR-Codes geht durch `ssiPayloadValue()`, und `tryParsePayload` besteht auf
`^\d+$` in der Nummer – die dritte Quelle einer Platz-Nummer und die
einzige, die vom Bildschirm eines Fremden liest. Keine neue API-Antwort,
also nichts Neues fürs API-Log. Weiterhin vierzehn Schlüssel über
`FlutterSecureStorage` in neun Dateien, kein `SharedPreferences`, kein
`path_provider`, kein eigener Dateizugriff (`dart:io` nur in
`lib/net/dio_errors.dart`), kein `print`. Von 308 l10n-Strings ist keiner
ungenutzt (dieselben zwei Scan-Treffer: `isSupported`/`shouldReload`).
Advisories erneut abgefragt, auch für die neu hinzugekommenen Pakete:
dieselben drei mit Treffern, alle längst überholt, nichts Neues.

Nicht gemacht: Die sechs `showSnackBar`-Aufrufe in fünf Bildschirmen
bleiben, wie sie sind. Das ist ein Einzeiler des Frameworks an fünf
unverwandten Stellen – sie zusammenzuziehen hieße, fünf Dateien einen
Import zu geben, um fünf kurze Zeilen zu sparen, und der gemeinsame Name
müsste so allgemein sein, dass er nichts mehr sagt. Die echte Dopplung
waren die zwanzig Zeilen des Auswählens, und die ist weg.

**Sechster Durchgang am 29.12.2026**, nach dem Merge von #28. Neu war nur,
was der fünfte Durchgang selbst geschrieben hatte – der Durchgang ging also
mit frischem Blick über genau das, und fand eine Lücke, die der eigene Fix
aufgemacht hat:

- **`readAsBytes()` las ohne Grenze ins RAM.** Die Doku des Plugins sagt
  selbst, man solle „for large files" einen Stream nehmen. Beim FIT-Import
  fiel das nie auf, weil er auf `.fit` filtert; der Tauchplatz-Import *muss*
  `FileType.any` anbieten, weil Androids Picker nicht nach einer Endung
  filtern kann, für die er keinen MIME-Typ kennt. Ein Fehlgriff reicht also
  dieser App ein Video, und darauf war die Antwort ein Absturz. Jetzt wird
  über `lengthSync()` – die Größe, die die Plattform beim Auswählen ohnehin
  mitgeschickt hat, also ohne I/O – oberhalb von 64 MiB abgelehnt und
  gesagt, dass die Datei zu groß ist. Meldet eine Plattform keine Größe,
  wird gelesen wie bisher: eine Datei wegen unbekannter Größe abzulehnen
  wäre schlimmer als der Fall, den der Wächter abfängt. Mit Test und
  Gegenprobe, auch für die Grenze selbst und den Null-Fall.

Die 64 MiB sind bewusst weit oben: Das ist ein Absturz-Wächter, keine
Formatprüfung. Eine Platzliste wiegt rund 70 Byte je Platz, zehntausend
Plätze also 700 kB, ein FIT-Export eines Tauchgangs ein paar hundert kB –
beides hat damit rund das Hundertfache Luft, und erschöpfen lässt sich ein
Tablet damit trotzdem nicht.

Sonst unverändert in Ordnung: vierzehn Schlüssel über `FlutterSecureStorage`
in neun Dateien, weiterhin genau eine `uses-permission` (Kamera), kein
`SharedPreferences`, kein `path_provider`, kein `print`, `dart:io` nur in
`lib/net/dio_errors.dart`. Von 309 l10n-Strings ist keiner ungenutzt.
Abhängigkeiten und Advisories wurden gestern geprüft und haben sich nicht
bewegt.

**Siebter Durchgang am 30.12.2026**, nach dem Merge von #29 und dem Tag
`v1.4.0`. Ohne Befund, und das ist hier die ehrliche Antwort statt einer
gesuchten: Seit dem sechsten Durchgang sind in `lib` 33 Zeilen dazugekommen,
und das ist der Wächter aus genau diesem Durchgang, seine drei l10n-Strings
und die Versionsnummer. Der Wächter wurde gestern samt Gegenprobe geprüft,
die Invarianten sind unverändert (neun Keystore-Dateien, eine
`uses-permission`, kein `SharedPreferences`, kein `path_provider`, kein
`print`), und der Versionssprung rührt keine Abhängigkeit an.

### Built-in Kotlin ist umgestellt

Erledigt: Flutter 3.47.8, `android.builtInKotlin=true` und
`mobile_scanner` ^7.4.2. Kein Plugin wendet das Kotlin-Gradle-Plugin
mehr an, AGP 9 übersetzt alles Kotlin selbst, die Warnung beim Start ist
weg.

**Die KGP-Deklaration in `android/settings.gradle.kts` muss trotzdem
bleiben.** Sie wurde einmal entfernt, weil sie niemand mehr anwendet –
und der Build brach sofort: die Zeile legt zugleich die Kotlin-Version
des Projekts fest, und der Flutter-Gradle-Plugin prüft die. Ohne sie
greift die Version, die AGP 9.0.1 mitbringt (2.2.10), und die liegt
unter Flutters Minimum von 2.2.20. `apply false` heißt eben nicht
„wirkungslos".

Drei Dinge, die beim nächsten Gradle-Ärger Zeit sparen:

- Flutters Warnung über Plugins, die KGP anwenden, ist ein **rein
  textueller Scan** über die Build-Skripte der Plugins
  (`FlutterPluginUtils.kt`, dort ausdrücklich begründet). Sie wertet
  keine Bedingung aus: `mobile_scanner` 7.4.0 trug ein
  `apply plugin: 'kotlin-android'` in einem `if`, das nicht mehr zutraf,
  und wurde trotzdem gemeldet. Eine Warnung beweist also nicht, dass KGP
  wirklich angewendet wird – und ihr Ausbleiben nicht das Gegenteil.
- Scheitert der Build, hängt Flutter eine Box über `android.newDsl` an.
  Die erschien auch beim Kotlin-Versionsfehler, mit dem sie nichts zu
  tun hatte. Erst die Zeile unter „What went wrong" lesen.
- Der Gradle-Wrapper steht auf **9.7.1**, Flutter kennt als höchste
  unterstützte Version **9.3.1** – in 3.44 wie in 3.47. Läuft
  offensichtlich, ist aber ungeprüftes Gebiet und wäre bei merkwürdigem
  Verhalten der erste Verdacht.

### Kleinigkeiten an der Plattform-Konfiguration

- **Secure Storage: der Paket-Default ist richtig, nicht zu „härten".**
  Hier stand vorher die Empfehlung, `encryptedSharedPreferences: true`
  explizit zu setzen – **das wäre falsch gewesen.** In der eingesetzten
  Version 10.3.1 verschlüsselt der Default auf Android bereits mit
  AES-GCM und einem RSA-OAEP-gewickelten Schlüssel aus dem
  Android-Keystore, und `encryptedSharedPreferences` ist ausdrücklich
  deprecated und fliegt in v11 raus. Auf iOS ist der Default
  `KeychainAccessibility.unlocked` mit `synchronizable: false`, also
  lesbar nur bei entsperrtem Gerät und nicht in der iCloud.
  Die einzige verbleibende Schraube wäre `unlocked_this_device`, womit
  ein verschlüsseltes iTunes-Backup die Einträge nicht auf ein anderes
  Gerät tragen könnte. Kleine Verbesserung, aber **ungetestet auf iOS**
  nichts, was man an der Zugangsdaten-Ablage dreht.
### Abhängigkeiten: was offen ist, und warum

Stand 28.12.2026. Keine davon ist eine Sicherheitslücke (siehe oben), es
sind Versionssprünge, die eine Entscheidung brauchen:

- **`flutter_secure_storage` 10.3.4 → 11.2.0 ist der riskanteste Sprung
  im Projekt und gehört an ein echtes Gerät.** In v11 fällt der
  deprecated `encryptedSharedPreferences`-Pfad raus. Die Frage, die vorher
  beantwortet sein muss: Liest v11 die Einträge noch, die 10.x geschrieben
  hat? Wenn nicht, ist nach dem Update jedes Konto abgemeldet und jeder
  Tauchplatz weg – und zwar still, weil der Code ein leeres Ergebnis vom
  „noch nie etwas gespeichert" nicht unterscheiden kann. Erst am
  Testgerät mit vorhandenen Daten, nie blind im Release.
- **`mobile_scanner` 7.4.2 → 7.5.1** hat Plattform-Code und hat genau
  hier schon einmal den Build zerlegt. Nur zusammen mit einem Gerätebuild.
- `file_picker` 12.3.0 → 13.6.3 ist ein Hauptversionssprung, ebenfalls mit
  Plattform-Code.
- Reines Dart und unkritisch: `dio` 5.11.1 → 5.12.0, `flutter_map` 8.3.2 →
  8.4.0, `provider` 6.1.5+1 → 6.1.6, `uuid` 4.6.0 → 4.7.0. Bei `dio` lohnt
  trotzdem ein Gerätelauf, weil darüber jeder Netzaufruf geht.

### Nicht mehr aufgerufener Code

Die vier eindeutigen Fälle sind entfernt. Was bleibt, ist das, wo
Löschen die falsche Antwort wäre:

Nur aus Tests heraus erreichbar, in `lib` tot: `AppInfo.versionName`,
`SsiBuddyCode.isProfessional`, `RecentDivesController.hasLoaded`,
`SsiSyncController.lastBuddyCount`. **Nicht blind löschen** – wo der Test
eine Eigenschaft absichert, ist er der Grund für die Existenz. Bei
`versionName` sieht es nach einem Rest aus.

`SsiSyncController.busyAccountId` wird nie gelesen, gehört aber nicht
hierher: es ist die halbe Verkabelung für den Fortschrittsbalken weiter
unten und sollte dort verwendet statt hier entfernt werden.

`AppColors.statusGood` und `statusWarning` werden nirgends benutzt – nur
`statusCritical`. Sie bleiben trotzdem: Das ist kein toter Code, sondern
ein Satz Design-Tokens mit einer Regel im Doc-Kommentar („nie Dekoration,
immer neben Symbol oder Text"). Zwei von drei zu löschen heißt, dass die
nächste Statusfarbe frei erfunden wird.

Fehlalarme, damit der nächste Durchgang sie nicht erneut herleitet:
`AccountColor`-Werte sind über `AccountColor.values` im Farbwähler
erreichbar, `isSupported`/`shouldReload` sind Framework-Overrides von
`LocalizationsDelegate`, und `debugPrint` ist Flutters eigene Funktion,
die ein Suchmuster für eine Deklaration halten kann. Ein Scan, der
Widget-Konstruktoren (`AlertDialog(`, `TileLayer(`) für Deklarationen
hält, meldet rund zwanzig weitere – jeder davon war beim Nachsehen eine
Benutzung, keine Deklaration.

### Drei fast identische Repositories

`ssi_buddy_repository`, `ssi_center_repository` und `dive_site_repository`
sind je 37–43 Zeilen und unterscheiden sich nach Umbenennen in vier:
Schlüssel, Typ, Doc-Kommentar. Eine generische Basis über
`toJson`/`fromJson` ließe je sechs Zeilen Unterklasse übrig, die ihren
eigenen Kommentar behält – rund 60 Zeilen weniger.

**Die drei Controller dagegen nicht zusammenlegen.** `save`,
`addAllNew`, `remove` und `_sorted` sehen zwar gleich aus, aber
`DiveSitesController` hat eigene Logik bekommen (Umkreis-Suche,
Region-Nachtrag beim Import). Eine gemeinsame Basis würde die
Unterschiede verstecken statt sie zu zeigen.

## Ideen

### Personal API: eingeschaltet

Verkabelung, Eingabe und Ablaufbehandlung stehen und sind am Pixel 7
gelaufen. Eine Übertragung des Schlüssels per QR-Code auf ein anderes
Gerät ist verworfen (16.11.2026): Wer das Gerät wechselt, erstellt auf
dem neuen einfach einen neuen Schlüssel.

**Ohne Schalter, seit 23.11.2026.** `Features.personalApi` ist entfernt, beide
Einstiege — der Button beim Anmelden und der Punkt im Kontomenü — sind
immer da. Grund: Es gibt kein offizielles Release. Die App wird selbst
gebaut und auf eigenen Geräten installiert, und damit ist genau der Fall
gegeben, den Garmins Bedingungen meinen. **Vor einem öffentlichen Release
muss die Lizenzfrage unten neu beantwortet werden** – dann lädt die
Funktion Leute ein, ihren Schlüssel in eine App zu stecken, die sie nicht
selbst betreiben.

Was da ist:

- `GarminPersonalApiClient` – tauscht den Schlüssel gegen ein Token
  (`Accept: */*`, die Antwort ist rohes JWT; `application/json` gibt 406)
  und liest über `/userprofile-service/userprofile/settings`, wem der
  Schlüssel gehört.
- `GarminSession` trägt beide Arten: SSO mit Refresh-Token, Personal mit
  Schlüssel und Ablaufzeit. `GarminApi` sagt, welcher Host gilt – die
  Pfade dahinter sind dieselben.
- `AccountsController.ensureFreshSession` verzweigt. Ein Token mit mehr
  als einer Stunde Restlaufzeit wird wiederverwendet; sonst wird ein
  neues geholt. Die Stunde ist das Fenster aus Garmins eigenem Client.
- `GarminKeyScreen` – einfügen, prüfen, speichern. Der Schlüssel wird nie
  auf Treu und Glauben gespeichert: erst getauscht, dann das Profil
  gelesen. Daher kommt der Name des Accounts, und ein Schlüssel aus einem
  fremden Konto fliegt auf, bevor er fremde Tauchgänge lädt.
- Ein abgelaufener Schlüssel sagt „Schlüssel abgelaufen" statt „Sitzung
  abgelaufen" und führt zum Schlüssel-Bildschirm statt zur Anmeldung.
- „Schlüssel entfernen" im Kontomenü, nur bei einem Konto mit Schlüssel
  und unabhängig vom Schalter, weil es der Weg hinaus ist. Das Konto
  bleibt mit Name, Farbe und SSI-Nummer, ist danach abgemeldet
  (`GarminSession.none`) und sagt „Nicht angemeldet". Die gespeicherten
  Tauchgänge mitzulöschen ist ein Häkchen, standardmäßig aus.
- Ein Garmin-Konto ist ein Eintrag: Eine Anmeldung für eine Person, die
  schon da ist, stellt das bestehende Konto um, ob per Passwort oder
  Schlüssel. Erkannt wird die Person an `garmin_guid` im Token. Am Gerät
  geprüft: Passwort- und Schlüssel-Token derselben Person tragen denselben
  Wert. Die Mailadresse ist nur Rückfall, denn das Profil hinter einem
  Schlüssel enthält keine (Felder: `displayName` und Einstellungen). Mit
  der Kennung prüft auch der Schlüssel-Bildschirm, ob ein Schlüssel zu
  einem fremden Konto gehört.

#### Was noch fehlt

1. **Am Gerät geprüft (14. und 16.11.2026, Pixel 7).** Schlüssel
   erstellen, Tausch, Profil, Tauchgangsliste, Detailansicht, QR-Code
   und das Entfernen des Schlüssels laufen. Der Knopf auf dem
   Schlüssel-Bildschirm öffnet die Garmin-Seite im Browser (eigener Kanal
   in `lib/net/browser.dart`, kein `url_launcher`). Ein abgelaufenes
   Token wird still erneuert: erst 401, dann Tausch, dann die Liste.
   Dass dem ein Fehlversuch vorausgeht, ließe sich sparen – das Token
   trägt sein Ablaufdatum (`exp`), die App könnte vorher tauschen.
2. **Die Lizenzfrage – Text liegt vor (Zusatzbedingungen, Stand
   1.10.2026).** Kernsatz: Schlüssel „sind persönlich für dich und dürfen
   nur von dir in Verbindung mit Anwendungen, Services oder Tools
   verwendet werden, die du für deinen eigenen Gebrauch entwickelst oder
   betreibst". Nicht erlaubt: verkaufen, übertragen, unterlizenzieren,
   vertreiben, offenlegen, mit Dritten teilen. Folgen für die App, ohne
   juristische Gewissheit:
   - Der eigene Schlüssel in der selbst gebauten App auf dem eigenen
     Gerät ist der gemeinte Fall.
   - Das Familien-Tablet ist eine Grauzone: Jede Person trägt zwar ihren
     eigenen Schlüssel ein, aber auf einem Gerät, das andere mitbenutzen,
     in einer App, die sie nicht selbst betreibt.
   - Ein öffentliches Release mit eingeschalteter Funktion lädt andere
     ein, ihre Schlüssel in eine App zu stecken, die sie nicht selbst
     entwickeln. Solange es kein Release gibt, stellt sich die Frage
     nicht – **mit dem ersten Release stellt sie sich wieder**, und dann
     vor dem Release, nicht danach.
3. **Keine Tauchgangsnummer – gelöst über einen Anker (16.11.2026).**
   Die Personal API liefert weder in der Liste noch im Detail eine
   Nummer. Selbst durchzählen reicht nicht: Am Konto mit 279 am letzten
   Tauchgang ergab die Zählung 294 (alle), 282 (ohne Apnoe), 275 (nur
   Einzelgas) – ein Logbuch hat Tauchgänge, die nie in Garmin landeten.
   Deshalb setzt man in der Detailansicht (#) die Nummer eines
   Tauchgangs, die übrigen werden von dort in beide Richtungen gezählt,
   Apnoe nicht mitgerechnet. Mehrere Anker für Lücken, jeder Tauchgang
   zählt vom nächstgelegenen. Nur wo Garmin keine Nummer sendet.
4. **Ratenbegrenzungen** sind nicht beziffert. Die Bedingungen behalten
   sich vor, jederzeit zu drosseln oder zu sperren, und ein Verstoß kann
   den Schlüssel kosten. Die 60-Sekunden-Sperre im Refresh und das
   einmalige Laden pro Start halten die Zahl der Aufrufe klein.
5. **Laufzeit.** Garmin bietet 30 Tage (voreingestellt), 90, 180 Tage
   und 1 Jahr. Die Anleitung in der App empfiehlt jetzt 1 Jahr. Denkbar
   wäre, das Ablaufdatum am Konto anzuzeigen, bevor es so weit ist.
   Dafür müsste man wissen, ob es irgendwo abzulesen ist; das Token
   selbst lebt nur einen Tag.

Der Weg zum Schlüssel, am 15.11.2026 durchgegangen:
`https://connect.garmin.com/app/settings/personalApiToken` öffnen, bei
Garmin anmelden (samt 2SV), „Schlüssel erstellen", Zusatzbedingungen
annehmen, Laufzeit wählen, kopieren, Kopieren bestätigen.

Der alte Weg bleibt unverändert daneben bestehen. Kein Account wird
umgestellt, der nicht ausdrücklich einen Schlüssel bekommt.

#### Was die Detail-Antwort sonst noch hergäbe

`diveInfo` trägt genau die Felder, die der QR-Code heute leer lässt, weil
ein Tauchcomputer sie nicht aufzeichnet: `buddy`, `visibility`,
`current`, `entryType`, `surfaceCondition`, `exposureSuit`,
`suitThickness`, `weight`. Beim geprüften Konto alle `null` – wer sie in
Garmin Connect pflegt, könnte sie von dort in den SSI-Export tragen.
Eigene Entscheidung, eigener Eintrag.

### Das Übertragen mehrerer Tauchgänge neu zugänglich machen

Der Weg dorthin ist ausgebaut – das Auswahl-Symbol in der Tauchgangs-Liste
war umständlich zu bedienen, und an dieser Stelle sitzt jetzt der Filter.
Die Funktion selbst steht noch: `DiveExportSelectionScreen` und
`DiveQrBatchScreen` sind unverändert da, mit Tests, nur ohne Einstieg. Was
neu gedacht werden muss, ist der Zugang, nicht der Export.

**Warum der alte Weg nicht getaugt hat.** Er begann mit einer Frage, die
man an dieser Stelle nicht hat: „welche Tauchgänge?" – auf einem
Bildschirm, der die Liste noch einmal zeigt, diesmal mit Kästchen.
Naheliegender wäre der umgekehrte Weg: aus dem Tauchtag heraus, den man
ohnehin gerade ansieht.

**Denkbare Einstiege:**

* Langes Drücken auf einen Tauchgang schaltet die Liste in einen
  Auswahl-Modus – das gewohnte Muster für „mehrere davon".
* Ein „ganzen Tauchtag übertragen" in der Detailansicht, wo der Tauchtag
  schon feststeht.

**Nicht vergessen:** Der Tauchtag-Export überträgt keinen Tauchplatz
(siehe „Der zugeordnete Tauchplatz wird nicht gespeichert"). Solange das
so ist, liefert ausgerechnet der Weg für den Bootstag weniger als der
einzelne QR-Code – das gehört behoben, bevor der Einstieg wieder
prominent wird.

### Herkunft eines Buddy-Eintrags

*Später nochmal ansehen.*

Bei 41 importierten Mittauchern beantwortet heute nichts die Frage „wer
ist das, und warum steht der hier?". Die Antwort wäre oft: weil er im
Logbuch einer anderen Person auf diesem Gerät stand.

**Nicht an `SsiBuddyCode` anbauen.** Der Typ ist das Drahtformat — er wird
aus QR-Codes geparst, in QR-Codes gerendert und dient als Identität eines
Accounts. Herkunftsdaten dort hinein hieße, dass ein angezeigter QR-Code
Felder mit sich trägt, die niemanden außerhalb dieses Geräts angehen.
Stattdessen ein Speicher-Typ darum herum:

```dart
enum BuddySource { logbook, scanned, byHand, unknown }

class StoredBuddy {
  final SsiBuddyCode code;
  final BuddySource source;
  final String? fromAccountId;   // nur bei logbook: wessen Logbuch
  final DateTime? addedAt;
}
```

Auf der Karte eine leise Zeile, nur wo bekannt: „Aus dem Logbuch von
Antonia" · „Abgescannt" · „Von Hand". **Bestehende Einträge bekommen
`unknown` und zeigen gar nichts** — lieber schweigen als eine Herkunft
erfinden. Das ist zugleich die Migration.

**Was damit möglich würde, aber eigene Entscheidungen sind:** beim
Entfernen eines Garmin-Accounts anbieten, die Mittaucher mitzunehmen, die
nur aus dessen Logbuch stammen; und ein Filter „nur meine".

### Fortschrittsbalken für den Tauchplatz-Abgleich

Der Abgleich zeigt heute einen `LinearProgressIndicator` ohne Wert – er
läuft also nur hin und her und sagt nichts darüber, wie weit er ist. Bei
mehreren verbundenen Konten und einem großen Logbuch dauert das lange
genug, dass man sich fragt, ob noch etwas passiert.

Ein Teil der Verkabelung liegt schon da: `SsiSyncController` hat
`busyAccountId`, gedacht genau dafür, dass eine Zeile ihren eigenen
Fortschritt zeigt. `syncAll` setzt das Feld aber auf `null` und arbeitet
die Konten stumm ab – benutzt wird es bisher nur beim Anmelden.

Naheliegend wäre, `syncAll` das gerade bearbeitete Konto melden zu lassen
und daraus „Konto 2 von 3" plus einen Balken mit Wert zu bauen. Feiner
ginge es auch – ein Logbuch kommt in einem Aufruf, also ließe sich der
Fortschritt innerhalb eines Kontos nur schätzen, nicht messen. Über die
Konten zu zählen ist ehrlich und reicht.

### Eine ganze Region am Stück teilen

Gebaut sind beide Enden, die es wirklich gebraucht hat: **ein Platz pro
QR-Code** und **die ganze Liste als Datei**. Offen bleibt nur die Mitte –
eine Region auf einmal, zum Durchblättern.

Nicht gebaut, weil die beiden gebauten Wege sie bereits abdecken: für die
drei Plätze einer Reise reicht Platz für Platz, und für alles darüber ist
die Datei da. Ein Riesen-Code scheidet ohnehin aus – Version 40 ist bei
380 px vom Nachbartablet aus kaum zu scannen. Wenn es doch kommt, ist
`DiveQrBatchScreen` das fertige Muster: durchblättern wie der Tauchtag,
ein Code je Platz, über `DiveSite.sharePayload()`.

**Weiterhin verworfen:** Bluetooth oder „Nearby" (Plattform-Code und neue
Berechtigungen für etwas, das zwei Kameras auch können) und ein Austausch
über SSI (für ein Konto mit Logbuch kommen die Plätze von dort – die Lücke
ist gerade das Tablet *ohne* Anmeldung).

### CI-Workflow für Pull Requests

Heute laufen `flutter analyze` und die Tests nur beim Release. Ein
Workflow, der bei jedem Pull Request läuft, wäre Voraussetzung dafür, im
Ruleset für `master` einen Status-Check zu verlangen.
