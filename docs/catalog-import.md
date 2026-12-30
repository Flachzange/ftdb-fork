# Öffentlichen Artikelstamm lokal übernehmen

Der neue Task ist für die Erstbefüllung von PostgreSQL vorgesehen. Er wird beim Start der App nicht ausgeführt. Er ist unabhängig von der Anmeldung und erfordert keine Cookies. Der alte Task `db:importftdb` löscht Bestände und ist hierfür ungeeignet.

## Gesamtlauf oder nur Stammdaten

Alle Befehle sind für die Shell des **app**-Containers mit dem neuen Image gedacht. Der reguläre App-Start führt lediglich die Schema-Migration aus. Ein permanenter Importdienst ist nicht erforderlich. Während eines Gesamtlaufs die Sitzung offen lassen, die App nicht aktualisieren und keine Katalogdaten ändern.

**Vor dem ersten Import PostgreSQL und Storage sichern.** Für eine leere Datenbank oder die unveränderte Demo genau einen der beiden Wege wählen.

### Gesamtlauf mit verlinkten Medien

```sh
cd /srv/app && FTDB_CONFIRM=full bundle exec rake catalog:full
```

Der erste Schritt übernimmt die Stammdaten und legt in derselben Transaktion pro Artikel einen Eintrag in `catalog_import_items` an. Danach werden in aufsteigender ID-Reihenfolge je Artikel die Stückliste und die Anhangsliste abgerufen. Bei 5.800 Artikeln ergeben sich 11.602 Anfragen ohne Wiederholungen und mindestens 3 Stunden 13 Minuten Laufzeit zuzüglich Antwortzeiten. Vor einem Massenabruf die zulässige Last mit den Betreibern abstimmen.

Die JSON-Anfragen laufen seriell mit mindestens einer Sekunde Pause. Diese Pause gilt nicht für Mediendownloads. Bei Zeitüberschreitungen und ausgewählten HTTP-Fehlern gibt es bis zu zwei Wiederholungen. Bei langen Wartevorgaben über fünf Minuten bricht der Lauf ab. Vor einem erneuten Start die Wartevorgabe des Servers beachten.

### Fortschritt und Fortsetzung

Fortschritt in einer zweiten App-Shell abfragen, ohne die öffentliche Datenbank zu kontaktieren:

```sh
cd /srv/app && bundle exec rake catalog:status
```

Nach einer Unterbrechung der Detailphase oder nach einem reinen Stammdatenimport mit dieser Version:

```sh
cd /srv/app && FTDB_CONFIRM=details bundle exec rake catalog:details
```

Je Artikel werden Anhangslinks, Stücklistenpositionen mit Menge und historischer Nummer sowie die Abschlussmarkierung zusammen gespeichert. Fertige Artikel einschließlich leerer Listen werden übersprungen. Gleichzeitige Detailimporte sind gesperrt. Unbekannte referenzierte Teile, ungültige Mengen oder abweichende lokale Stücklisten stoppen den Lauf am betroffenen Artikel. Vor dem Fortsetzen die gemeldete Ursache klären. Bei einem Fehler vor Abschluss der Stammdatenphase gibt es noch keine neuen Fortschrittseinträge. In diesem Fall den ursprünglichen Befehl nach Prüfung wiederholen.

Standardmäßig werden Links gespeichert. Für lokale Dateien siehe unten. Für spätere Änderungen gibt es den separaten Delta-Abgleich. Vor dieser Version befüllte Datenbanken ohne Fortschrittseinträge werden nicht automatisch zugeordnet.

### Alternative – nur Stammdaten

1. Datenbank und Storage sichern. Vor dem Import keine Artikel oder Bestände bearbeiten.
2. Ein mit diesem Branch gebautes App-Image verwenden. In TrueNAS unter Apps die Shell des Containers **app** öffnen. Das bisherige Image kennt die neuen Tasks noch nicht.
3. Nur bei gewünschter Erstbefüllung folgenden Befehl im App-Container ausführen.

```sh
cd /srv/app && FTDB_CONFIRM=initial bundle exec rake catalog:import
```

Der Task akzeptiert nur leere Katalogtabellen oder den bekannten Demoartikel ohne weitere Bestände. Er prüft dies vor dem Download und unter einer Tabellensperre erneut. Die Demo wird innerhalb der Transaktion ersetzt. Bei einem Fehler bleiben vorhandene Daten erhalten. Ein erneuter Import in einen befüllten Bestand wird abgelehnt.

Zwei HTTPS-Abrufe holen Kategorien und Artikel. Original-IDs für Kategorien, Gruppen und Varianten, historische Nummern, Produktionszeiträume, Preise und Hauptbildlinks werden übernommen. Gleiche Artikelnummern sind zulässig. Keine Binärdateien, Stücklisten, Benutzer, persönlichen Bestände oder früheren Bearbeitungsstände. Leere Stücklisten bedeuten daher noch keine Aussage über den tatsächlichen Lieferumfang.

## Weitere Anhänge eines Artikels

Optional nach der Erstbefüllung einzeln starten. Die interne ID steht in der lokalen URL unter `/parts/`. Für den Hanging Action Tower ist dies 19160. Die frühere 5098 und die Artikelnummer 554460 sind andere Kennungen.

```sh
cd /srv/app && PART_ID=19160 bundle exec rake catalog:attachments
```

Der Task prüft die Artikelzuordnung und ruft die Anhangsliste ab. Er ergänzt neue HTTP(S)-Links und benennt den Hauptbild-Platzhalter anhand der Quelldaten. Derselbe Link wird pro Artikel nur einmal gespeichert. Er entfernt keine Anhänge. Der Einzelabruf legt Links an. Mit dem separaten Medienlauf können auch diese Dateien lokal gespeichert werden.

## Medien für den Offline-Betrieb

Das App-Image muss die neuen Tasks enthalten. Das TrueNAS-Dataset `/mnt/ssd-storage/ftdb/storage` muss unter `/srv/app/storage` für UID 10001 schreibbar eingebunden sein. Dateispeicher und PostgreSQL gemeinsam sichern. Die reguläre Custom App benötigt keine dauerhaft gesetzten Importvariablen.

| Einstellung | Verhalten |
| --- | --- |
| `FTDB_MEDIA=links` | Standard für Katalogläufe. Nur Verweise übernehmen. |
| `FTDB_MEDIA=local` | Nach dem gewählten Kataloglauf die bekannten Medien lokal speichern. |
| `FTDB_MEDIA=missing` | Nach einem Kataloglauf fehlende Dateien ergänzen. Auch der lokale Erstlauf überspringt vorhandene Dateien. |

**Erstbefüllung mit Medien** als Alternative zum Gesamtlauf mit Links, einmalig auf einer leeren Datenbank oder der unveränderten Demo. Die Mediendownloads erfolgen nach Abschluss der Detailphase und verlängern die Laufzeit. Vor dem Massenabruf die Erlaubnis für die Übernahme der Dateien sowie die Last mit dem Betreiber klären.

```sh
cd /srv/app && FTDB_CONFIRM=full FTDB_MEDIA=local bundle exec rake catalog:full
```

**Unterbrochene Detailphase fortsetzen**, danach fehlende Medien laden:

```sh
cd /srv/app && FTDB_CONFIRM=details FTDB_MEDIA=missing bundle exec rake catalog:details
```

**Nur fehlende Medien nachladen**, etwa nach einem Downloadabbruch oder nach einem früheren Lauf mit Links. Der Medienlauf liest ausschließlich bereits gespeicherte Links der importierten Artikel und ruft keine Artikeldaten oder Stücklisten ab.

```sh
cd /srv/app && FTDB_CONFIRM=media bundle exec rake catalog:media
```

`catalog:status` zählt lokal vorhandene und fehlende Medienverweise ohne Download. Mehrere Verweise können dieselbe Datei nutzen. Rails liefert erfolgreich gespeicherte Dateien über die eigene Active-Storage-URL aus. Die ursprüngliche Adresse bleibt in der Datenbank. Die Dateinamen auf dem Dataset sind interne Rails-Schlüssel.

### Grenzen und Fehlerbehandlung

- Ausschließlich HTTPS auf `ft-datenbank.de` über Port 443, auch bei Weiterleitungen. Andere Ziele bleiben Links. Es werden keine Cookies verwendet.
- Dateityperkennung anhand des Inhalts für JPEG, PNG, GIF, WebP, TIFF, BMP, AVIF, PDF, ZIP, MP4, FLV und AVI. Nicht erkannte Dateien, fremde Ziele und HTTP 404/410 werden gemeldet. Der Lauf verarbeitet die weiteren Dateien und meldet anschließend einen Fehler, wenn Medien fehlen.
- Pro Quelle wird eine bereits gespeicherte Datei wiederverwendet. Bei verschiedenen URLs erkennt der Import identische Inhalte nach dem Download per SHA-256. Ein erneuter Lauf ersetzt keine bestehenden lokalen Dateien. Verlorene importierte Dateien werden nur bei identischem Inhalt wiederhergestellt.
- Downloads laufen nacheinander. Es gibt weder eine Bandbreitenbegrenzung noch eine feste Pause zwischen Dateien. Nur bei Fehlern gelten die Wiederholungs- und Wartezeiten. Die Platzprüfung berücksichtigt die temporäre Datei und die Kopie in Active Storage. Standardreserve 1024 MiB (`FTDB_FREE_MIB`). Die Variable erwartet einen positiven ganzzahligen Wert.
- Unvollständige Dateien liegen unter `storage/.catalog-downloads/`. Ein Teilabruf kann mit starkem ETag und HTTP-Range fortgesetzt werden. Sonst beginnt nur die betroffene Datei von vorn. Bei Platzmangel oder wiederholten Übertragungsfehlern stoppt der Lauf. Ursache beheben und den Medienlauf erneut starten.

## Lokaler Ausgangsstand und spätere Historie

Beim ersten Abschluss der Detailphase eines Artikels legt der Import genau einen ActiveSnapshot mit Kennung `ftdb:local:initial:v1` an. Das geschieht gemeinsam mit der Stückliste, den Anhangslinks und dem Fortschrittsvermerk in einer Transaktion. Der reine Stammdatenlauf allein erzeugt noch keinen fertigen Ausgangsstand. Der spätere Mediendownload erzeugt keine neue Artikelversion.

Die Metadaten enthalten `origin=local_initial_import`, Quelladresse, Artikel- und Gruppen-ID. `source_info.changedate` ist der jüngere Änderungszeitpunkt von Artikel und Gruppe laut API. Die Zeitstempel der zugeordneten Kategorie werden übernommen, soweit vorhanden. Der lokale Snapshot behält seinen tatsächlichen Erstellungszeitpunkt. Fehlende Quellzeitpunkte werden nicht geschätzt.

Der Snapshot enthält auch die lokalen IDs der Unterdatensätze mit ihren zum Importzeitpunkt bekannten Attributen. Für eine spätere Zuordnung kommen beispielsweise Nummer und Jahr, Produktionszeitraum, Komponenten-ID oder Anhangsticket und Link infrage. Die API liefert keine durchgängigen Original-IDs für diese Zeilen. Mehrdeutige Treffer müssen bei einer späteren Übernahme separat geklärt werden. Die frühere Originalhistorie wird weder abgerufen noch rekonstruiert.

Bei `catalog:status` müssen nach einem erfolgreichen Gesamtlauf die Anzahl der abgeschlossenen Artikel und die Anzahl der initialen Snapshots jeweils der Anzahl der importierten Varianten entsprechen. Bereits vor dieser Version abgeschlossene Artikel erhalten rückwirkend keinen fiktiven Erststand.

## Fortschritt ohne Rails-Start

Im Container `app` alle 30 Sekunden die zuletzt geschriebene Statusdatei anzeigen. Strg+C beendet die Anzeige.

```sh
cd /srv/app && while true; do
  clear
  cat storage/catalog-status.json
  sleep 30
done
```

Der letzte Stand bleibt bis zum nächsten Lauf erhalten. Nach einem harten Abbruch kann `state` noch `running` melden. Dann auf `updated_at` achten. Die Prozentzahl gilt für die aktuelle Phase. Die Restlaufzeit in Sekunden basiert auf dem Durchsatz der letzten rund fünf Minuten. Bei wechselnden Dateigrößen ist sie eine grobe Schätzung. Vorhandene importierte Medien zählen beim Fortsetzen als erledigt. Volumen, Duplikate, Fehler und Wiederholungen beziehen sich auf den aktuellen Lauf. Fehler und Konflikte stehen fortlaufend in `storage/catalog-errors.log`. Das Verzeichnis liegt auf dem NAS unter `/mnt/ssd-storage/ftdb/storage`.

## Delta-Abgleich nach dem Erstimport

Voraussetzung ist eine abgeschlossene Detailphase. Eine laufende Datenübernahme vor einem Imagewechsel beenden oder regulär fertig laufen lassen. Vor dem Update PostgreSQL und Storage sichern. Bei einem älteren Import verwendet der erste Abgleich die initialen Snapshots als Vergleichsbasis. Fehlen diese, bricht er ab. Frühere Kategorien ohne Vergleichsbasis werden nur bei Übereinstimmung zugeordnet.

Vorschau in der App-Shell, ohne Datenbankänderungen oder Mediendownloads:

```sh
cd /srv/app && bundle exec rake catalog:diff
```

Der Abgleich liest die Kategorien und den Artikelstamm. Zusätzliche Detailabrufe erfolgen für neue oder geänderte Artikel, einen geänderten Änderungszeitpunkt oder erneut aufgetauchte Artikel. Der Bericht unterscheidet neue Datensätze (new), Änderungen (update), nur lokal bearbeitete (local) oder angelegte Datensätze (local_only), online fehlende Datensätze (missing) und Konflikte (conflict). Geprüft wird pro Artikel, Gruppe und Kategorie. Lokale und externe Änderungen desselben Datensatzes werden nicht automatisch zusammengeführt.

Konfliktfreie Änderungen übernehmen und fehlende Medien laden:

```sh
cd /srv/app && FTDB_CONFIRM=sync FTDB_MEDIA=missing bundle exec rake catalog:sync
```

Der Lauf ermittelt die Änderungen erneut und prüft vor dem Schreiben auf konkurrierende Bearbeitung. Ein Konflikt stoppt die Übernahme unabhängiger Änderungen nicht. Lokale ID-Kollisionen und daraus folgende Konflikte bleiben im Fehlerprotokoll. Online fehlende Artikel bleiben mit einem Vermerk in der Synchronisationstabelle erhalten. Die Stücklisten der konfliktfreien Artikel folgen der Quelle einschließlich entfernter Positionen. Alte Anhangslinks und Dateien bleiben erhalten. Neue URLs werden ergänzt. Ein Austausch des Dateiinhalts bei identischer URL wird nicht erkannt. Der Medienlauf erfolgt nach der Datenbanktransaktion und kann separat fortgesetzt werden.

**Ausführliche Prüfung** ohne Änderungen an der Datenbank. Ruft für alle Artikel beide Detaillisten ab, auch wenn der Änderungszeitpunkt gleich blieb. Bei 5.800 Artikeln dauert dies mehrere Stunden. Die Prüfung kontrolliert zusätzlich die lokale Dateipräsenz. Abweichungen einschließlich beabsichtigter lokaler Ergänzungen führen zu einem Fehlerstatus. Es werden keine entfernten Binärdateien zum Vergleich heruntergeladen.

```sh
cd /srv/app && bundle exec rake catalog:verify
```

Für die Übernahme solcher Detailänderungen den regulären Abgleich mit Tiefenprüfung verwenden:

```sh
cd /srv/app && FTDB_CONFIRM=sync FTDB_DEEP=1 FTDB_MEDIA=missing bundle exec rake catalog:sync
```

Alle Tasks werden explizit gestartet. Es gibt keinen Zeitplan und keinen automatischen Import beim Containerstart.
