# Sicherheitsupdate für prowect/laravel – 15. Dezember 2026

Die kompatiblen Updates sind lokal umgesetzt und geprüft. **43 HIGH / 0 CRITICAL werden auf 21 HIGH / 0 CRITICAL reduziert.** Sämtliche 21 Systempaket-Befunde sind behoben; ein weiterer Befund entfällt durch tar 7.5.24. Auf Nutzerwunsch bleiben die übrigen 21 tar-Befunde zugunsten der npm-Kompatibilität vorerst offen. Build und Produktion bleiben in einem Image. Trivy zeigt Befunde vollständig im HIGH-/CRITICAL-Bericht an und blockiert die Veröffentlichung nicht anhand der Befundzahl.

## Ausgangslage und Vorgehen

Der lokale Branch lag ursprünglich bei v3.0.4. Er wurde ohne neuen Commit per Fast-Forward auf den veröffentlichten v3.0.6-Stand `064cf7c` aktualisiert. Die folgenden Änderungen beziehen sich auf diesen Stand. Vorhandene unversionierte Dateien wurden nicht geändert.

Ausgangsimage: `prowect/laravel:v3.0.6`, Registry-Digest `sha256:12034cc637d4953e793fcfddcbc6345f66dcd780ec0e3edaa4718d9344b915d2`.

Plan: verfügbare Patch-Updates innerhalb Alpine 3.24, PHP 8.5, Node.js 24 und npm 11 übernehmen; npm-interne Archive gesondert prüfen; anschließend beide Architekturen ohne Cache bauen, Funktion und Laravel-Kompatibilität prüfen und mit identischer Trivy-Datenbank vergleichen.

## Laufzeitkomponenten

| Komponente | v3.0.6 | Lokaler Kandidat |
| --- | --- | --- |
| Alpine | 3.24.4 | 3.24.4, aktuelle Repository-Pakete |
| NGINX | 1.31.9 | 1.31.11, Multiarch-Digest festgeschrieben |
| PHP CLI/FPM | 8.5.13 | 8.5.13, aktuell verfügbar in Alpine 3.24 |
| Composer | 2.11.2 | 2.11.4, offizieller SHA-256 geprüft |
| Node.js | 24.22.3 | 24.24.0 |
| Aktives npm | 11.21.3 | 11.21.3 |
| Aktives npm-internes tar | 7.5.22 | 7.5.24, API-kompatibler Patch |
| Inaktive Alpine-npm-Kopie | 11.12.1, tar 7.5.11 | entfernt, bestehende Pfade verweisen auf aktive Installation |
| Eigenständiges node-gyp | 12.2.0 | 12.4.0 aus aktivem npm |
| ExifTool | 13.55 | 13.55 |
| Vim | 9.2.1352 | 9.2.1352 |
| runit | 2.3.1 | 2.3.1 |

PHP-Extensions bleiben vollständig erhalten, einschließlich Redis mit igbinary/msgpack, Imagick und Xdebug. Ihre Alpine-Paketversionen sind gegenüber v3.0.6 unverändert. Die Tests laden alle bisher geprüften Extensions und aktivieren Xdebug über den bestehenden Entrypoint.

## Sicherheitsvergleich

Trivy **0.77.0**, Scanner `vuln`, Pakettypen OS und Bibliotheken, Schweregrade HIGH/CRITICAL, ohne Ignore-Datei, ohne `ignore-unfixed`. Datenbankstand: **2026-12-15 07:15:34 UTC**, Download 13:18:46 UTC. Nachher-Scans verwenden `--skip-db-update`, damit die Datenbasis identisch bleibt. Trivy 0.72.0 reproduzierte ebenfalls die ursprünglichen 43 HIGH / 0 CRITICAL.

| Image / Architektur | System HIGH | npm/tar HIGH | CRITICAL | HIGH gesamt |
| --- | ---: | ---: | ---: | ---: |
| v3.0.6, ARM64 | 21 | 22 | 0 | 43 |
| Kandidat, ARM64 | 0 | 21 | 0 | 21 |
| Kandidat, AMD64 | 0 | 21 | 0 | 21 |

Image-IDs der geprüften Builds:

- ARM64 `docker-laravel:security-20261215`: `sha256:d1faeb69af6e48eb1578d91dd9eeeb2fcb4cda4ce11fcf35f7e46deba846a836`.
- AMD64 `docker-laravel:security-20261215-amd64`: `sha256:4576c078674d03cdef4257061c994b3079ebe09094e976265988bb99383a218c`.

### Verbleibende Befunde

Alle 21 verbleibenden HIGH-Befunde betreffen tar 7.5.24 innerhalb npm. Trivy nennt für 20 Befunde tar 8.0.0 und für einen tar 8.0.2 als Fix. **CVE-2026-140242** ist durch den kompatiblen Patch 7.5.24 behoben.

Ein direkter Austausch gegen tar 8.0.2 wurde in einem Wegwerfcontainer funktional geprüft: Schon `npm pack --ignore-scripts` scheitert mit `tar.c(...).on is not a function`. npm verwendet die Node-Stream-API von tar 7; tar 8 führt eine neue API mit Web-Streams ein. Auch das zum Prüfzeitpunkt aktuelle npm 12.2.3 deklariert noch `tar: ^7.5.22`. Ein npm-Major-Update beseitigt das Problem daher ebenfalls nicht.

Die Befunde betreffen insbesondere das Verarbeiten manipulierter Archive: Ressourcenerschöpfung sowie Pfad-/Linkbehandlung und mögliche Dateizugriffe. npm verarbeitet solche Archive beim Installieren und Packen von Paketen, also auch in Builds und Entwicklungsumgebungen. Vertrauenswürdige Paketquellen und Lockfiles reduzieren die Exposition, ersetzen aber keinen Fix. Es erfolgt keine Unterdrückung oder Herabstufung.

Im normalen Produktionsmodus (`MODE=run`, `APP_ENV=production`) führt der Entrypoint kein `npm ci` aus. PHP-/NGINX-Anfragen und Node.js-SSR verwenden die npm-interne tar-Kopie nicht automatisch. Die konkrete Archivverarbeitung ist daher im üblichen Request-Pfad nicht erkennbar. Relevant bleiben Paketinstallationen beim Build, bei Wartung im Container oder durch eigene Anwendungsskripte. `npm run build` allein bedeutet keine Verarbeitung eines Paketarchivs; aufgerufene Skripte müssen separat betrachtet werden. Das Vorhandensein der Bibliothek allein belegt keine Erreichbarkeit über eine Webanfrage.

Eine vollständige Behebung braucht entweder eine unterstützte npm-Version mit tar-8-Integration bzw. vollständige tar-7-Sicherheitsbackports oder eine gesondert geprüfte Änderung der Build-/Laufzeitarchitektur. Ein eigener API-Adapter oder eine eigene npm-Fork ist keine risikoarme Patch-Änderung und wurde nicht implementiert.

## Funktionale Prüfung

Erfolgreich ausgeführt:

- `./run-tests.sh --image docker-laravel:security-20261215`: vollständiger ARM64-Build mit `--pull --no-cache`, Entrypoint-Fehlerpfade, Argumente, Xdebug, PHP-Extensions/Redis-Serializer, PHP-FPM-Konfiguration und Umgebungsvariablen, NGINX/Healthcheck, HTTP-Header und Queue-Verhalten.
- AMD64-Build mit `docker build --pull --no-cache --platform linux/amd64`, anschließend dieselben Funktionstests. Ausführung unter Docker-Desktop-Emulation auf ARM64.
- npm-Tests auf beiden Architekturen: lokale Archive packen, Lockfile erzeugen, `npm ci` und `npx` als Benutzer nginx ausführen; bestehende npm/npx/node-gyp-Pfade und nur eine physische tar-Kopie prüfen.
- `./tests/laravel.sh docker-laravel:security-20261215 12`: Laravel **12.77.0**, Produktionsbuild ohne Cache, Composer, Vite-Manifest, entfernte Build-node_modules, Containerstart und echte HTTP-Route `/up`.
- Dasselbe für Laravel **13.46.0**. Die beiden lokalen Laravel-Integrationstests liefen auf ARM64; CI führt sie auf AMD64 aus.
- Workflow mit actionlint **1.7.12**, Renovate-Konfiguration mit offiziellem `renovate-config-validator`, Shell-Syntax und `git diff --check`.

### Nachprüfung bestehender Projekte

Die ursprünglichen erfolgreichen Laravel-Integrationstests verwendeten frisch erzeugte Projekte mit neu aufgelösten Abhängigkeiten. Sie belegen keine allgemeine Kompatibilität bestehender Lockfiles. Anschließend wurden die beiden vorhandenen Laravel-12.20.0-Projekte unverändert in isolierte Testkontexte kopiert und mit beiden Images ohne Build-Cache geprüft:

| Bestehendes Projekt | v3.0.6 | Aktualisiertes Image |
| --- | --- | --- |
| `example/src` | Composer-Installation scheitert | derselbe Composer-Fehler |
| `data/laravel-new` | Composer-Installation scheitert | derselbe Composer-Fehler |

Beide Lockfiles enthalten `nette/schema` v1.3.2 (PHP 8.1–8.4) und `nette/utils` v4.0.7 (PHP 8.0–8.4). Beide Images verwenden PHP 8.5.13. Der konkrete Fehler besteht bereits mit v3.0.6 und wurde durch das aktuelle Image-Update nicht eingeführt. Composer stoppt korrekt ohne Umgehung der Plattformanforderungen. Deshalb konnten die anschließenden Vite-, HTTP-, Datenbank- und Anwendungstests für diese unveränderten Bestandsprojekte nicht durchgeführt werden.

Die Projektdateien und Lockfiles wurden nicht geändert; lokale `.env`-Dateien wurden nicht übernommen. Die vier Testlogs liegen unter `/tmp/docker-laravel-security-20261215/existing-{example,data}-{old,new}.log`. Für diese Projekte sind zunächst PHP-8.5-kompatible Abhängigkeiten nötig. Eine Produktionsfreigabe eines konkreten konsumierenden Projekts erfordert danach dessen vollständigen Build und eigene Anwendungstests.

## Kompatibilität, Caching und Wartung

Benutzer nginx bleibt UID/GID **101:101**. Entrypoint, Dienste und deren Dateirechte (755, root:root), `/data/www`, `/etc/php85`, Ports, Healthcheck und Stop-Signal bleiben unverändert. Der Image-Konfigurationsvergleich zeigt nur die erwartete Änderung von `NGINX_VERSION`. Auch die bisherigen `/usr/bin/npm`, `/usr/bin/npx`, `/usr/bin/node-gyp` und `/usr/lib/node_modules/npm` bleiben erreichbar. `npm root -g` bleibt `/usr/local/lib/node_modules`.

`.dockerignore` beschränkt den Kontext auf tatsächlich verwendete Laufzeitdateien; insbesondere lokale Datenbanken, Anwendungen, Zugangsdaten und Git-Historie werden ausgeschlossen. Abhängigkeiten werden weiterhin vor den Konfigurationsdateien installiert. Normale lokale Builds können diese Layer wiederverwenden. Sicherheitsbuilds verwenden bewusst `--pull --no-cache`; der abschließende CI-Publish-Schritt verwendet die in derselben Buildx-Sitzung geprüften Plattform-Layer wieder. Änderungen der npm-Build-Argumente bauen den gemeinsamen Paket-Layer neu.

Die CI erhält tägliche Rebuilds um **04:17 UTC** und einen manuellen Trigger, scannt beide Architekturen und archiviert JSON-Berichte für 30 Tage. Auf ausdrücklichen Nutzerwunsch sind HIGH-/CRITICAL-Befunde rein informativ: Die Job-Zusammenfassung zeigt die Anzahl je Architektur, Workflow-Warnungen verweisen auf die vollständigen Berichte. Es gibt keine Ignore-Liste und keine Unterdrückung bekannter Befunde. Builds, funktionale Tests und die technische Scanausführung müssen erfolgreich sein; Scannerfehler werden nicht über `continue-on-error` verschluckt. Bestehende `v*`-Tags bleiben beim bisherigen Releaseprozess. Dieser Bericht dokumentiert die lokale Validierung vor dem Release. Die tatsächlichen CI- und Veröffentlichungsergebnisse werden in den zugehörigen GitHub-Actions-Läufen dokumentiert.

Renovate-Konfiguration ist vorbereitet und validiert. Zur Aktivierung muss die Renovate GitHub App für das Repository freigeschaltet sein. Automerge ist deaktiviert. Updates bleiben innerhalb NGINX 1.31 / Alpine 3.24, npm 11 und tar 7. Trivy und GitHub Actions werden ebenfalls überwacht. Composer bleibt ein manuell zu prüfendes Update aus Version und offizieller SHA-256-Prüfsumme.

### Separat vorgeschlagene Änderungen

- **PHP 8.6:** Seit 19. November 2026 stabil, aber Laravel 12 unterstützt laut offizieller Tabelle PHP 8.2–8.5. PHP 8.5 bleibt deshalb die gemeinsame, kompatible Basis für Laravel 12 und 13. Ein PHP-8.6-Image braucht eine eigene Kompatibilitätsprüfung und Versionierung. [PHP-Support](https://www.php.net/supported-versions.php), [Laravel-Support](https://laravel.com/docs/13.x/releases#support-policy).
- **Alpine 3.25:** Bereits stabil; Alpine 3.24 hat laut Releaseübersicht nur noch regulären Main-Support, während unter anderem PHP/Extensions aus Community stammen. Eine zeitnahe Migration sollte separat geplant werden. Alpine 3.25 liefert Node.js 26; damit ist ein unveränderter Umstieg innerhalb dieses Node-24-Patchupdates nicht möglich. Keine Mischung mit Edge oder anderen Alpine-Repositories. [Alpine-Support](https://alpinelinux.org/releases/), [Node.js in Alpine 3.25](https://pkgs.alpinelinux.org/package/v3.25/main/aarch64/nodejs).
- **Getrennte Build-/Runtime-Varianten:** Als mögliche spätere Alternative besprochen und vom Nutzer vorerst zurückgestellt. Das bestehende gemeinsame Image mit npm und Node.js bleibt erhalten.

## Version und konsumierende Projekte

Für die umgesetzten kompatiblen Änderungen ist **v3.0.7** passend. Die verbleibenden 21 Befunde sind ausdrücklich vorerst akzeptiert und blockieren den Workflow nicht mehr anhand ihrer Anzahl. Die Basisimage-Tests und die Integrationstests frischer Laravel-Projekte sind erfolgreich. Die beiden unveränderten lokalen Bestandsbeispiele scheitern bereits mit v3.0.6 an ihren PHP-Plattformanforderungen. Eine tatsächliche GitHub-CI-Ausführung und projektbezogene Produktionstests sind damit nicht vorweggenommen. Die ausdrückliche Freigabe für Commit, Push und Release v3.0.7 wurde anschließend erteilt.

Für bereits mit v3.0.6 kompatible Laravel-12-/13-Projekte ändert dieser Patch keine PHP-Pfade, Volumes, Entrypoints oder Anwendungsumgebungsvariablen. Ältere Lockfiles können jedoch schon die vorhandene PHP-8.5-Voraussetzung verletzen, wie die beiden Bestandsbeispiele zeigen. Nach einem später freigegebenen Release den Image-Tag/Digest aktualisieren und abgeleitete Images frisch bauen. Projektabhängigkeiten und eigene SSR-/Frontend-Builds zusätzlich prüfen; anwendungseigene Sicherheitsbefunde sind nicht Bestandteil des Basisimage-Scans. Alpine führt npm nicht mehr als installiertes apk-Paket; Projekte sollten npm nicht erneut per `apk add npm` installieren, sondern das bereitgestellte npm verwenden.

## Nachweise und erneute Prüfung

Die vollständigen lokalen Trivy-JSON-Berichte, Build-/Testlogs, Versionserfassungen und der isolierte tar-8-Kompatibilitätstest liegen unter `/tmp/docker-laravel-security-20261215/`. Die folgenden Tabellen sind aus diesen Berichten und Paketinventaren erzeugt.

Für eine erneute Prüfung die oben genannten Builds/Tests ausführen und beide Images mit Trivy 0.77.0 scannen, zum Beispiel:

```sh
trivy image --scanners vuln --severity HIGH,CRITICAL --format json \
  --output before.json prowect/laravel:v3.0.6
trivy image --skip-db-update --scanners vuln --severity HIGH,CRITICAL --format json \
  --output after.json docker-laravel:security-20261215
```

Neue Prüfungen können durch eine aktualisierte Datenbank oder neue Alpine-Pakete andere Zahlen und Versionen ergeben.

## Vollständige Liste geänderter Alpine-Pakete

| Paket | Vorher | Nachher |
| --- | --- | --- |
| `apk-tools` | 3.0.9-r0 | 3.0.12-r0 |
| `busybox` | 1.37.0-r31 | 1.37.0-r32 |
| `busybox-binsh` | 1.37.0-r31 | 1.37.0-r32 |
| `glib` | 2.88.1-r1 | 2.88.4-r0 |
| `imagemagick` | 7.1.2.35-r0 | 7.1.2.37-r0 |
| `imagemagick-jpeg` | 7.1.2.35-r0 | 7.1.2.37-r0 |
| `imagemagick-libs` | 7.1.2.35-r0 | 7.1.2.37-r0 |
| `imagemagick-tiff` | 7.1.2.35-r0 | 7.1.2.37-r0 |
| `imagemagick-webp` | 7.1.2.35-r0 | 7.1.2.37-r0 |
| `libapk` | 3.0.9-r0 | 3.0.12-r0 |
| `libcrypto3` | 3.5.9-r1 | 3.5.10-r0 |
| `libexpat` | 2.10.0-r0 | 2.11.0-r0 |
| `libffi` | 3.5.2-r1 | 3.8.3-r0 |
| `libssl3` | 3.5.9-r1 | 3.5.10-r0 |
| `libxml2` | 2.13.9-r2 | 2.13.9-r5 |
| `nginx` | 1.31.9-r1 | 1.31.11-r1 |
| `nginx-module-acme` | 1.31.9.0.4.2-r1 | 1.31.11.0.4.2-r1 |
| `nginx-module-geoip` | 1.31.9-r1 | 1.31.11-r1 |
| `nginx-module-image-filter` | 1.31.9-r1 | 1.31.11-r1 |
| `nginx-module-njs` | 1.31.9.1.0.2-r1 | 1.31.11.1.0.2-r1 |
| `nginx-module-xslt` | 1.31.9-r1 | 1.31.11-r1 |
| `nodejs` | 24.22.3-r0 | 24.24.0-r0 |
| `npm` | 11.12.1-r0 | entfernt; aktive globale Installation bleibt |
| `sqlite-libs` | 3.53.4-r0 | 3.54.1-r0 |
| `ssl_client` | 1.37.0-r31 | 1.37.0-r32 |
| `xz-libs` | 5.8.4-r0 | 5.8.5-r0 |
| `zstd-libs` | 1.5.7-r2 | 1.6.0-r1 |

## Verbleibende HIGH-Befunde im Detail

| Befund | Installiert | Trivy-Fix |
| --- | --- | --- |
| [CVE-2026-140118](https://avd.aquasec.com/nvd/cve-2026-140118) | tar 7.5.24 | 8.0.0 |
| [CVE-2026-140119](https://avd.aquasec.com/nvd/cve-2026-140119) | tar 7.5.24 | 8.0.0 |
| [CVE-2026-140229](https://avd.aquasec.com/nvd/cve-2026-140229) | tar 7.5.24 | 8.0.0 |
| [CVE-2026-140230](https://avd.aquasec.com/nvd/cve-2026-140230) | tar 7.5.24 | 8.0.0 |
| [CVE-2026-140231](https://avd.aquasec.com/nvd/cve-2026-140231) | tar 7.5.24 | 8.0.0 |
| [CVE-2026-140234](https://avd.aquasec.com/nvd/cve-2026-140234) | tar 7.5.24 | 8.0.0 |
| [CVE-2026-140235](https://avd.aquasec.com/nvd/cve-2026-140235) | tar 7.5.24 | 8.0.0 |
| [CVE-2026-140236](https://avd.aquasec.com/nvd/cve-2026-140236) | tar 7.5.24 | 8.0.0 |
| [CVE-2026-140238](https://avd.aquasec.com/nvd/cve-2026-140238) | tar 7.5.24 | 8.0.0 |
| [CVE-2026-140239](https://avd.aquasec.com/nvd/cve-2026-140239) | tar 7.5.24 | 8.0.0 |
| [CVE-2026-140240](https://avd.aquasec.com/nvd/cve-2026-140240) | tar 7.5.24 | 8.0.2 |
| [CVE-2026-140241](https://avd.aquasec.com/nvd/cve-2026-140241) | tar 7.5.24 | 8.0.0 |
| [CVE-2026-140244](https://avd.aquasec.com/nvd/cve-2026-140244) | tar 7.5.24 | 8.0.0 |
| [CVE-2026-140245](https://avd.aquasec.com/nvd/cve-2026-140245) | tar 7.5.24 | 8.0.0 |
| [CVE-2026-140246](https://avd.aquasec.com/nvd/cve-2026-140246) | tar 7.5.24 | 8.0.0 |
| [CVE-2026-140247](https://avd.aquasec.com/nvd/cve-2026-140247) | tar 7.5.24 | 8.0.0 |
| [CVE-2026-140248](https://avd.aquasec.com/nvd/cve-2026-140248) | tar 7.5.24 | 8.0.0 |
| [CVE-2026-140249](https://avd.aquasec.com/nvd/cve-2026-140249) | tar 7.5.24 | 8.0.0 |
| [CVE-2026-140250](https://avd.aquasec.com/nvd/cve-2026-140250) | tar 7.5.24 | 8.0.0 |
| [CVE-2026-140251](https://avd.aquasec.com/nvd/cve-2026-140251) | tar 7.5.24 | 8.0.0 |
| [CVE-2026-140252](https://avd.aquasec.com/nvd/cve-2026-140252) | tar 7.5.24 | 8.0.0 |
