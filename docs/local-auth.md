# Lokale Anmeldung für den privaten Testbetrieb

## Zwei getrennte Betriebsarten

`FTDB_AUTH_MODE=oauth` bleibt die Vorgabe. Die Anwendung erwartet hierbei einen vorgeschalteten OAuth2-Dienst mit einem signierten JWT im Authorization-Header und passendem `JWT_PUBLIC_KEY`. Die Rolle stammt aus den Clientrollen für `ftdb4`. Bisherige Datenbankkonten werden diesem Modus zugeordnet.

`FTDB_AUTH_MODE=local` aktiviert die lokale Anmeldung. Sie verwendet die PostgreSQL-Datenbank der App und ignoriert externe Anmeldeheader. Der gewählte Anbieter liefert für jede Anfrage ein Benutzerkonto an dieselben Rollenprüfungen. Auch bei gleichem Benutzernamen bleiben Konten, Rollen und persönliche Bestände der beiden Anbieter getrennt. Es gibt keine automatische Zuordnung oder Übernahme von Beständen.

`FTDB_REQUIRE_LOGIN` steuert den Lesezugriff. Die mitgelieferte `compose.yaml` setzt `true`, in beiden Modi ist also eine Anmeldung nötig. Fehlt die Variable, etwa in einer eigenen YAML, ist die Anmeldung im lokalen Modus erforderlich und im OAuth-Modus optional. Bei explizitem `false` sind in beiden Modi Katalog und Dateilinks öffentlich lesbar. Für den privaten Testbetrieb ausdrücklich `true` setzen.

Im OAuth-Modus führt die erzwungene Anmeldung nach `/oauth2/sign_in`. Ohne vorgeschalteten OAuth2-Dienst führt diese Weiterleitung ins Leere, der Katalog ist dann nicht erreichbar. Für einen Betrieb ohne diesen Dienst `FTDB_AUTH_MODE=local` verwenden. Wer eine bestehende OAuth-Installation mit öffentlichem Lesezugriff auf die neue `compose.yaml` umstellt, setzt vorher `FTDB_REQUIRE_LOGIN=false` in der `.env`.

## Rücksprung nach der Anmeldung

Nach der Anmeldung führt die Anwendung zur zuvor geöffneten Seite einschließlich der Suchparameter zurück. Das gilt für den Anmelden-Link, die erzwungene Anmeldung und geschützte Seiten wie das Bearbeitungsformular. Lokal steht das Ziel im Parameter `return_to`. Im OAuth-Modus erhält `/oauth2/sign_in` das Ziel im Parameter `rd` des oauth2-proxy. Der vorgeschaltete Webserver muss diesen Parameter unverändert weiterreichen.

Zulässig sind nur Pfade der eigenen Instanz. Ungültige Ziele führen zur Startseite. API-Anfragen ohne Anmeldung und abgesendete Formulare mit abgelaufener Sitzung liefern weiterhin HTTP 401. Es ist keine Konfiguration oder Migration erforderlich.

Eine nicht mehr gültige Anmeldeseite, etwa nach Ablauf der Sitzung oder nach doppeltem Absenden, führt mit einem Hinweis zu einem neuen Anmeldeformular. Ist bereits eine Anmeldung aktiv, öffnet sich direkt die Zielseite.

## HTTP-Sicherheitsheader

Bei lokaler Anmeldung sind die zusätzlichen Header automatisch aktiv, auch bei optionaler Anmeldung. Für OAuth bleiben die Rails-Vorgaben erhalten. Die folgenden Werte entsprechen den lokalen Standardeinstellungen unter `services.app.environment`.

```yaml
FTDB_SECURITY_HEADERS: "true"
FTDB_CSP_MODE: "report"
```

Die Anwendung setzt die Referrer-Policy auf `same-origin` und schaltet Kamera, Mikrofon und Standort per Permissions-Policy ab. Die Standardwerte `SAMEORIGIN` und `nosniff` gelten auch für frühe Antworten der Anmeldeprüfung. HSTS bleibt Aufgabe des HTTPS-Proxys.

| CSP-Modus | Verhalten bei aktivierten Headern |
| --- | --- |
| `report` | HTML-Seiten liefern `Content-Security-Policy-Report-Only`. Verstöße lassen sich in der Browserkonsole prüfen. |
| `enforce` | HTML-Seiten liefern `Content-Security-Policy`. Der Browser blockiert Verstöße. |
| `off` | Nur die CSP entfällt. |

Die Anwendung richtet keinen Empfänger für Berichte ein. Die Gruppe `ftdb` hat ohne zusätzliche Konfiguration am Proxy keine Ziel-URL. Die Tests beobachten die Meldungen direkt in Chrome. Die Richtlinie erlaubt Skripte vom eigenen Ursprung und benötigt für die Vue-Templates noch `'unsafe-eval'`. Inline-Stile bleiben für PrimeVue und bestehende Layouts erlaubt. Bilder und Medien dürfen auch von externen HTTPS-Adressen stammen. Die FTDB setzt keine HTML-CSP auf JSON, PDFs und Bildantworten.

Vor der Umstellung auf `enforce` die Browserkonsole bei Anmeldung, Suche, Bearbeitung und Dateianzeige prüfen. Bei Problemen auf `report` zurückstellen. `FTDB_SECURITY_HEADERS: "false"` schaltet alle Ergänzungen einschließlich CSP ab und erhält die Rails-Vorgaben. Nach Änderungen den App-Container neu erstellen. Ungültige Werte verhindern den Start. Keine Datenmigration erforderlich.

## RSS optional aktivieren

Der Feed ist in allen Anmeldemodi standardmäßig deaktiviert. Ohne Freigabe fehlen Menüeintrag und RSS-Verweis im HTML. `/parts.rss` liefert HTTP 404. Auch eine RSS-Anfrage über die Formatauswahl des Katalogs liefert keinen Feed.

Für die Freigabe in der Custom YAML unter `services.app.environment` ergänzen und den App-Container neu erstellen.

```yaml
FTDB_RSS_ENABLED: "true"
```

Nur der Wert `"true"` aktiviert RSS. Zum Abschalten die Variable entfernen oder `"false"` setzen. Die Anmeldepflicht und die Rechte für Änderungsvergleiche gelten weiterhin.

## API-Beschreibung optional aktivieren

Die Beschreibung der JSON-Schnittstelle unter `/api-docs` und der Menüeintrag „API“ hängen an `FTDB_API_DOCS_ENABLED`. Die mitgelieferte `compose.yaml` setzt `false`. Fehlt die Variable, ist die Beschreibung im OAuth-Modus wie im Original vorhanden und im lokalen Modus abgeschaltet. Nur der Wert `"true"` aktiviert sie ausdrücklich, auch im lokalen Modus. Die Anmeldepflicht gilt dort ebenfalls.

```yaml
FTDB_API_DOCS_ENABLED: "true"
```

Die JSON-Daten selbst lassen sich nicht abschalten, weil die Tabellen sie laden. Sie sind durch `FTDB_REQUIRE_LOGIN` geschützt.

## Einführung auf TrueNAS

1. Den externen FTDB-Proxy-Host bis zur Prüfung deaktivieren oder auf den Administrator beschränken. Einen laufenden Import vor dem Imagewechsel abschließen lassen. PostgreSQL und Storage sichern.
2. In der Custom YAML beim Dienst `app` das Image mit lokaler Authentifizierung wählen. Unter `environment` die folgenden beiden Einträge ergänzen. Die bisherige Importquelle und das dauerhafte `SECRET_KEY_BASE` bleiben erhalten.

```yaml
FTDB_AUTH_MODE: "local"
FTDB_REQUIRE_LOGIN: "true"
```

3. Falls die YAML bisher die Artikelliste für den Healthcheck abfragt, nur den Eintrag `services.app.healthcheck.test` ersetzen. Die übrigen Zeitvorgaben können bestehen bleiben.

```yaml
test: ["CMD", "ruby", "-rnet/http", "-e", "Net::HTTP.get_response(URI('http://127.0.0.1:3000/up')).value"]
```

4. Die App neu bereitstellen. Beim Start führt `db:prepare` die Migration aus. Der lokale Produktionsmodus verlangt HTTPS für die Anmeldung. In Nginx Proxy Manager das gültige Zertifikat zuweisen, HTTPS erzwingen, Caching deaktivieren und den ursprünglichen Host sowie das HTTPS-Schema an Rails weiterleiten. Den Backend-Port auf den Proxy beschränken. Keine direkte Internetfreigabe für Rails, PostgreSQL oder die TrueNAS-Verwaltung einrichten. Der Proxy muss die Weiterleitungsheader selbst setzen.
5. Als Administrator über SSH den ersten Zugang interaktiv anlegen. Der Befehl fragt das Passwort verdeckt ab. Es steht weder in der YAML noch in der Shell-Historie.

```sh
docker exec -it ix-ftdb-app-1 bundle exec rake local_auth:bootstrap
```

6. Über die HTTPS-Adresse mit dem neuen Konto anmelden. Unter **Menü → Benutzerverwaltung** die Testkonten einzeln anlegen. Im zweiten privaten Browserfenster unangemeldet den Zugriff auf die Artikelliste und einen direkten Anhang prüfen. Bei bestehender Installation gegebenenfalls zuvor gespeicherte Website-Daten und alte Proxy-Caches löschen. Den Testzugang erst nach erfolgreicher Prüfung freigeben.

## Betrieb

- **Benutzer** lesen den Katalog und verwalten eigene Bestände. **Redakteure** bearbeiten zusätzlich Katalogdaten. **Administratoren** verwalten lokale Konten und haben die bisherigen administrativen Artikelrechte.
- Die E-Mail-Adresse ist ein Kontaktdatum. Es gibt weder öffentliche Registrierung noch Mailversand. Passwörter werden mit bcrypt gespeichert. 15 Zeichen bis maximal 72 Bytes sind zulässig. Anfangspasswort individuell und über einen separaten sicheren Kanal übermitteln. Testnutzer ändern es im Menü selbst.
- Bei vergessenen Passwörtern setzt ein Administrator im Bearbeitungsformular ein neues Passwort. Leere Passwortfelder behalten das bisherige Passwort bei. Ein zweiter vertrauenswürdiger Administrator ist für die Kontowiederherstellung sinnvoll.
- Sperren, Rollen- und Passwortwechsel sowie „Überall abmelden“ machen bestehende Sitzungen des Kontos ungültig. Eine Anmeldung gilt maximal 12 Stunden. Der letzte aktive Administrator kann weder gesperrt noch herabgestuft werden.
- Im privaten Modus schützt die Zugriffskontrolle auch RSS, JSON, PDFs und Active Storage. Die API-Beschreibung ist im lokalen Modus ohne ausdrückliche Freigabe abgeschaltet. Der Healthcheck unter `/up`, statische Oberflächenressourcen, das Skript für die Entfernung des alten Offline-Caches und die Anmeldung benötigen kein Konto.
- Die Anmeldebegrenzung gilt pro IP-Adresse und Rails-Prozess. Der Standalone-Container nutzt einen Prozess und den Memory-Cache. Ein Neustart löscht dessen Zähler. Die korrekte Client-IP hinter dem Proxy prüfen. Die Protokolle enthalten keine eingegebenen Passwörter. Eine Zwei-Faktor-Anmeldung ist in diesem Stand nicht enthalten.

## Berechtigungsmatrix

Die Tabelle gilt für `FTDB_AUTH_MODE=local` und `FTDB_REQUIRE_LOGIN=true`. Der Server prüft die Rolle unabhängig von sichtbaren Menüeinträgen.

| Funktion | Gast | Benutzer | Redakteur | Administrator |
| --- | --- | --- | --- | --- |
| Anmeldung, Healthcheck, statische Oberfläche und Service-Worker-Skript | Ja | Ja | Ja | Ja |
| Katalog, Kategorien, Suche, Varianten, Stücklisten, PDF, JSON, Kompatibilitätslinks, lokale Anhänge | Nein | Lesen | Lesen | Lesen |
| RSS bei aktivierter Option | Nein | Aktuelle Meldungen | Aktuelle Meldungen | Mit Änderungsvergleich |
| Persönliche Bestände einschließlich JSON und PDF | Nein | Eigene | Eigene | Eigene |
| Passwort ändern und überall abmelden | Nein | Eigenes Konto | Eigenes Konto | Eigenes Konto |
| Artikel und Varianten anlegen, bearbeiten, verschieben, Anhänge über das Artikelformular pflegen | Nein | Nein | Ja | Ja |
| Kategorien bearbeiten | Nein | Nein | Ja | Ja |
| Artikel löschen | Nein | Nein | Ohne alte Permalinks | Auch mit alten Permalinks |
| Lokale Versionen und historische Stücklisten lesen | Nein | Nein | Nein | Ja |
| Importierte Historie auf der Artikelseite lesen | Nein | Nein | Nein | Ja |
| Lokale Version wiederherstellen | Nein | Nein | Nein | Ja |
| Lokale Konten verwalten und Passwörter zurücksetzen | Nein | Nein | Nein | Ja |
| API-Beschreibung bei aktivierter Option | Nein | Ja | Ja | Ja |
| Separate Active-Storage-Uploads, Selbstregistrierung | Nein | Nein | Nein | Nein |

Die bisherigen Löschbedingungen für Artikel in Beständen und Stücklisten gelten auch für Administratoren. Das importierte Archiv lässt sich nicht als lokale Version wiederherstellen. Der Schutz von Dateien gilt für die eigene Instanz. Externe Links unterliegen den Regeln ihres jeweiligen Anbieters.

Bei lokalem Gastzugriff sind Katalog, Anhänge und bei aktiviertem Feed aktuelle RSS-Meldungen öffentlich. Historische Daten und persönliche Bestände bleiben geschützt. Im OAuth-Modus gelten die bisherigen Leserechte für die Historie und die Rollen aus dem JWT. Bei der Standardkonfiguration sind öffentliche Katalogantworten für die Offline-Nutzung zugelassen. Personenbezogene Antworten werden nicht in den Offline-Cache übernommen.

Die Sprache der Kontoverwaltung folgt der Browsersprache. Der CLI-Befehl zur Ersteinrichtung verwendet Deutsch, mit `FTDB_LOCALE=en` Englisch.

## Prüfung und Grenzen

Die GitHub-Prüfung verwendet synthetische Daten in PostgreSQL. `docker/auth_check.rb` prüft die Anmeldepflicht für die im Test erfassten Rails-Routen und ausgewählte Rollenentscheidungen, persönliche Bestände, Sitzungen, Anhangslinks und Übersetzungen. `docker/provider_check.rb` prüft den öffentlichen Lesezugriff in beiden Modi und die Rollen im OAuth-Modus mit temporär signierten JWTs. `docker/default_check.rb` prüft die unveränderten Vorgaben der `compose.yaml`. Es findet kein Zugriff auf den produktiven Anmeldedienst statt.

Vor dem externen Einsatz sind Proxy-Konfiguration, TLS, Client-IP und Cache-Verhalten im Zielnetz zu kontrollieren. Die Tests ersetzen weder eine vollständige Browserprüfung noch einen Test mit dem tatsächlichen OAuth-Dienst. Ein Rückwechsel auf OAuth ordnet lokale Benutzer nicht automatisch zu. Ein Wechsel zu älterem Anwendungscode ohne Anbietertrennung ist nach Anlage lokaler Konten nur mit konsistentem Backup oder einer geplanten Datenmigration sinnvoll.
