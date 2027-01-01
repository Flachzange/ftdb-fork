# Anleitungen und Beilagen

Auf der Bearbeiten-Seite eines Baukastens lassen sich Anleitungen, Poster und andere Beilagen zuordnen. Die Anleitung zeigt unter „Gehört zu“ ihre Baukästen nur an. Anleitungen bleiben normale Artikel. PDFs hängen am Anleitungsartikel.

Die Suche ist auf Kategorien voreingestellt, deren Name „Anleitung“ enthält, samt Unterkategorien. Über „In allen Kategorien suchen“ lässt sich das je Zeile aufheben, etwa für Poster. Gibt es keine solche Kategorie, sucht sie überall.

Die Zuordnung nennt einen Artikel, steht aber für dessen ganze Variantengruppe. Am Kasten erscheinen alle Fassungen, auch später angelegte. In eine Gruppe gehören deshalb nur Fassungen derselben Anleitung. Die Art bestimmt, ob ein Eintrag unter „Anleitungen“ oder „Weitere Beilagen“ steht. „Nur online“ gilt für die ganze Gruppe.

Verlässt ein zugeordneter Artikel seine Gruppe oder wird er gelöscht, übernimmt eine verbleibende Fassung die Zuordnung. Zieht der letzte Artikel um, wandert sie mit. Die letzte Fassung lässt sich erst löschen, wenn keine Zuordnung mehr besteht. Vorhandene Stücklisten werden nicht geändert. Beilagen zählen nicht zum Bestand aus Baukästen.

`/parts/:id/supplements.json` liefert die Beilagen mit allen Fassungen und Anhängen. Der Katalogabgleich überträgt Zuordnungen nicht und lässt lokale unverändert.

## Versionen

Artikelversionen des Kastens enthalten die Zuordnungen. Eine Version ohne Zuordnungen lässt beim Wiederherstellen die aktuellen bestehen, weil ältere Versionen diese Angabe nicht kennen.

## Aktualisierung und Rückkehr zur vorherigen Version

Die Migration `20270101170000` legt nur die Tabelle `part_supplements` an. Vor dem Einsatz Datenbank und Medien sichern.

Ältere Programmversionen starten mit der zusätzlichen Tabelle und ignorieren sie. Bei Kästen, deren Versionen bereits Zuordnungen enthalten, können sie die Änderungshistorie und diese Versionen nicht öffnen. Ohne diese Einschränkung geht der Rückweg nur über die Sicherung. Beim Code-Rollback die Tabelle behalten.
