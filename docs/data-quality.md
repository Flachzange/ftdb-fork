# Datenqualität

`/data_quality` zeigt Redakteuren und Admins Artikel mit fehlenden, widersprüchlichen oder zweifelhaften Angaben. Andere Besucher haben keinen Zugriff. Die Seite wertet die gespeicherten Daten bei jedem Aufruf aus und ändert nichts. Die Listen zeigen 100 Artikel je Seite.

- **Ohne Artikelnummer:** kein Nummerneintrag oder ein Jahr ohne Nummer. Ein leerer Eintrag direkt nach einer Nummer beendet diese und zählt nicht.
- **Baukasten ohne Reihe:** Der Artikel liegt direkt unter „Baukästen“ oder in einem Bereich, der eigene Reihen hat.
- **Baukasten außerhalb von „Baukästen“:** Artikel mit Modellanzahl oder Stückliste in einer anderen Hauptkategorie. Zusammengesetzte Einzelteile mit Stückliste sind dort richtig.
- **Gleiche Artikelnummer:** verglichen wird die aktuelle Nummer. Platzhalter wie „-“ oder „3965X“ stehen in einer eigenen Liste.

Die Prüfungen stehen in `app/models/data_quality.rb`, die Texte in `config/locales/de.yml` unter `data_quality`.
