# Startseite mit Kacheln

Die Startseite führt über Jahrzehnte und Reihen zu den Baukästen. Die bisherige Suche liegt unter `/parts`. Anfragen an `/` mit Suchbegriff oder von API-Clients liefern weiterhin die Artikeltabelle. Gibt es keine Kategorie mit Baukästen, bleibt die bisherige Startseite.

- **Reihen** sind die Unterkategorien der zweiten Ebene unter „Baukästen“.
- **Jahr** ist das Erscheinungsjahr des Artikels. Jahre vor 1966 gelten als Platzhalter und erscheinen nur in der Reihe.
- **Varianten** einer Gruppe zählen als ein Kasten in ihrem frühesten Jahr. Varianten mit eigenem Namen sind eigene Kästen.

## Bilder der Kacheln

`config/kit_tiles.yml` ordnet jeder Kachel einen typischen Kasten zu. Die Nummer ist die ID aus der Artikeladresse (`/parts/<ID>`). Gezeigt wird dessen Standardbild. Änderungen wirken nach einem Neustart.

Fehlt der Artikel oder sein Bild oder gehört er nicht zum Zeitraum oder zur Reihe, zeigt die Kachel fest den Kasten mit den meisten Modellen. Hat keiner ein Bild, erscheint ein Symbol.

Die Bilder werden beim ersten Aufruf verkleinert und gespeichert. Es gibt keine Migration.
