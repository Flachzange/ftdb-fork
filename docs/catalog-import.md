# Öffentlichen Artikelstamm lokal übernehmen

Der neue Task ist für die Erstbefüllung von PostgreSQL vorgesehen. Er wird beim Start der App nicht ausgeführt. Er ist unabhängig von der Anmeldung und erfordert keine Cookies. Der alte Task `db:importftdb` löscht Bestände und ist hierfür ungeeignet.

## Ablauf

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
