# Öffentlichen Artikelstamm lokal übernehmen

Der neue Task ist für die Erstbefüllung von PostgreSQL vorgesehen. Er wird beim Start der App nicht ausgeführt. Er ist unabhängig von der Anmeldung und erfordert keine Cookies. Der alte Task `db:importftdb` löscht Bestände und ist hierfür ungeeignet.

## Gesamtlauf oder nur Stammdaten

Alle Befehle sind für die Shell des **app**-Containers mit dem neuen Image gedacht. Der reguläre App-Start führt lediglich die Schema-Migration aus. Ein permanenter Importdienst ist nicht erforderlich. Während eines Gesamtlaufs die Sitzung offen lassen, die App nicht aktualisieren und keine Katalogdaten ändern.

**Vor dem ersten Import PostgreSQL und Storage sichern.** Für eine leere Datenbank oder die unveränderte Demo genau einen der beiden Wege wählen.

### Gesamtlauf

```sh
cd /srv/app && FTDB_CONFIRM=full bundle exec rake catalog:full
```

Der erste Schritt übernimmt die Stammdaten und legt in derselben Transaktion pro Artikel einen Eintrag in `catalog_import_items` an. Danach werden in aufsteigender ID-Reihenfolge je Artikel die Stückliste und die Anhangsliste abgerufen. Bei 5.800 Artikeln ergeben sich 11.602 Anfragen ohne Wiederholungen und mindestens 3 Stunden 13 Minuten Laufzeit zuzüglich Antwortzeiten. Vor einem Massenabruf die zulässige Last mit den Betreibern abstimmen.

Die Anfragen laufen seriell mit mindestens einer Sekunde Pause. Bei Zeitüberschreitungen und ausgewählten HTTP-Fehlern gibt es bis zu zwei Wiederholungen. Bei langen Wartevorgaben über fünf Minuten bricht der Lauf ab. Vor einem erneuten Start die Wartevorgabe des Servers beachten.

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

Es werden Links gespeichert, keine Binärdateien. Ein abgeschlossener Lauf synchronisiert spätere Änderungen des Online-Katalogs nicht. Vor dieser Version befüllte Datenbanken ohne Fortschrittseinträge werden nicht automatisch zugeordnet.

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

Der Task prüft die Artikelzuordnung und ruft die Anhangsliste ab. Er ergänzt neue HTTP(S)-Links und benennt den Hauptbild-Platzhalter anhand der Quelldaten. Derselbe Link wird pro Artikel nur einmal gespeichert. Er entfernt keine Anhänge. Bilder, Anleitungen und andere Dokumente bleiben beim jeweiligen Anbieter. Zum Öffnen ist eine Verbindung dorthin erforderlich. Kein automatischer Massenabruf und keine laufende Synchronisation.
