# Startseite mit Kacheln

Die Startseite führt über Jahrzehnte und Reihen zu den Baukästen. Die bisherige Suche liegt unter `/parts`. Anfragen an `/` mit Suchbegriff oder von API-Clients liefern weiterhin die Artikeltabelle. Gibt es keine Kategorie mit Baukästen, bleibt die bisherige Startseite.

- **Reihen** sind die Unterkategorien der zweiten Ebene unter „Baukästen“.
- **Jahr** ist das Erscheinungsjahr des Artikels. Jahre vor 1966 gelten als Platzhalter und erscheinen nur in der Reihe.
- **Varianten** einer Gruppe zählen als ein Kasten in ihrem frühesten Jahr. Varianten mit eigenem Namen sind eigene Kästen.

## Kataloge, Listen und Clubhefte

Unter den Reihen stehen Kacheln für Kataloge, Prospekte, Einzelteil- und Preislisten, Händlerunterlagen und Clubhefte. Die Jahresseiten zeigen unter den Kästen, was davon im selben Jahr erschienen ist. `config/kit_tiles.yml` legt unter `documents` fest, welche Kategorien samt Unterkategorien zu einer Kachel gehören.

- **Ausgaben:** Ein Artikel erscheint in jedem Jahr, für das eine Artikelnummer oder „-“ eingetragen ist, und in seinem ersten Jahr. Spätere Einträge ohne Nummer beenden nur die vorherige.
- **Übersetzungen** einer Gruppe stehen in einer Kachel.
- **Jahre vor 1966** sind Platzhalter. Solche Artikel stehen nur in der Übersicht ihrer Kachel, mit dem gespeicherten Jahr.

## Statistik

`/statistics` ist für alle Besucher im Menü und unten auf der Startseite verlinkt. Die Tabelle zählt die Kästen je Reihe und Erscheinungsjahr, dazu die Kataloge und Listen je Jahr mit einer Ausgabe.

## Bilder der Kacheln

`config/kit_tiles.yml` ordnet jeder Kachel einen typischen Kasten zu. Die Nummer ist die ID aus der Artikeladresse (`/parts/<ID>`). Gezeigt wird dessen Standardbild. Änderungen wirken nach einem Neustart.

Fehlt der Artikel oder sein Bild oder gehört er nicht zum Zeitraum oder zur Reihe, zeigt die Kachel fest den Kasten mit den meisten Modellen. Hat keiner ein Bild, erscheint ein Symbol.

Die Bilder werden beim ersten Aufruf verkleinert und gespeichert. Es gibt keine Migration.

## Meine Baukästen

Angemeldete Benutzer erreichen „Meine Baukästen“ und „Meine Teile“ über das Menü an ihrem Benutzernamen. Gezeigt werden die Artikel der Kategorie „Baukästen“ samt Unterkategorien, für die der Benutzer selbst einen Bestand ab 1 eingetragen hat. Jede Variante zählt einzeln. Kästen, die nur in einem anderen Kasten enthalten sind, stehen dort nicht, Einträge mit Kommentar ohne Bestand nur in der Tabelle. „Meine Teile“ und das PDF dazu zeigen keine Kästen, aber deren Inhalt. Ein Kasten außerhalb der Kategorie „Baukästen“ bleibt unter „Meine Teile“, bis er einsortiert ist. `/my_parts.json` enthält die Kästen weiterhin, weil der Bestandsabgleich der Stückliste sie braucht.

- **Übersicht** (`/my_kits`): Jahrzehnte und Reihen wie auf der Startseite, nur aus eigenen Kästen. Gehört der typische Kasten einer Kachel nicht dazu, zeigt sie den eigenen mit den meisten Modellen. Jahre vor 1966 und Kästen ohne Jahr erscheinen nur in der Reihe.
- **Alle Kästen** (`/my_kits/all`): eine Kachel je Kasten nach Erscheinungsjahr.
- **Tabelle** (`/my_kits/table`): wie „Meine Teile“, mit Suche, Filter, CSV und PDF. Bestand und Kommentar lassen sich ändern.
