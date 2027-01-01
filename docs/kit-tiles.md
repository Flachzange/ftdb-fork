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

`/statistics` ist für alle Besucher im Menü und unten auf der Startseite verlinkt. Die Tabelle zählt die Kästen je Reihe und Erscheinungsjahr. Darunter stehen Listen mit Artikeln, denen etwas fehlt: Jahr, Bild, Reihe oder Nummer, dazu Jahre vor 1966 und rückwärts laufende Zeiträume. Die Seite ändert nichts. Links zum Bearbeiten sehen nur Redakteure und Admins.

Ein Eintrag ohne Nummer direkt nach einer Nummer beendet diese und gilt nicht als Lücke.

## Bilder der Kacheln

`config/kit_tiles.yml` ordnet jeder Kachel einen typischen Kasten zu. Die Nummer ist die ID aus der Artikeladresse (`/parts/<ID>`). Gezeigt wird dessen Standardbild. Änderungen wirken nach einem Neustart.

Fehlt der Artikel oder sein Bild oder gehört er nicht zum Zeitraum oder zur Reihe, zeigt die Kachel fest den Kasten mit den meisten Modellen. Hat keiner ein Bild, erscheint ein Symbol.

Die Bilder werden beim ersten Aufruf verkleinert und gespeichert. Es gibt keine Migration.
