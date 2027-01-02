# Artikel bearbeiten

Ganz oben stehen Artikelnummern und Zeiträume im ft-Programm, neue Einträge kommen als Zeile darunter. Im Vergleich darunter stehen links die Werte, die für alle Varianten gelten, und rechts auf gleicher Höhe die Werte des geöffneten Artikels. Alle Artikel haben dieselbe Maske, unabhängig von der Kategorie. Danach folgen die weiteren Angaben zum Artikel, interne Notiz, Anleitungen, Stückliste und Anhänge.

## Abweichende Werte

Name, englische Bezeichnung, Maße und Gewicht sowie Innenverpackung kann ein Artikel abweichend von seiner Gruppe führen. Ohne Abweichung zeigt die rechte Seite den gemeinsamen Wert gesperrt an. „abweichend“ gibt das Feld frei, „wie gemeinsam“ verwirft den eigenen Wert beim Speichern. Hat eine Gruppe nur einen Artikel ohne Abweichung, erscheint statt der beiden Spalten ein Kasten mit jedem Feld. Die gemeinsamen Zusatzinformationen stehen dort nur, wenn sie ausgefüllt sind.

- Maße und Gewicht weichen immer gemeinsam ab. Ein leeres eigenes Feld bedeutet unbekannt, der gemeinsame Wert gilt dann nicht.
- Die Kennzeichen sind `parts.own_english_title`, `own_measures` und `own_inlay`. Der Name weicht ab, sobald `alternative_title` gefüllt ist.
- Die Kategorie gilt immer für alle Varianten. Sprache und Farben gehören immer zum einzelnen Artikel, sie sind Teil seines Namens.
- Artikelseite, Suche, Sortierung und Gesamtgewicht der Stückliste verwenden den gültigen Wert. Die API liefert ihn am Artikel (`weight`, `length`, `width`, `height`, `english_title`, `inlay`), der gemeinsame Wert bleibt unter `part_group`.
- Wechselt ein Artikel in eine andere Gruppe, behält er bekannte Werte der alten Gruppe als eigene, wenn die neue Gruppe andere hat.

## Neue Felder

- **Englische Bezeichnung** (`english_title`): Die Suche findet sie über den Schlüssel `part_group.title`. Vorhandene Zeilen „Englisch: …“ in den Zusatzinformationen werden nicht automatisch übernommen.
- **Innenverpackung (Inlay)** (`inlay`): `tray`, `blister`, `styrofoam`, `cardboard`, `none` oder `other`. Leer bedeutet unbekannt.
- **Interne Notiz** (`part_notes`): gilt für einen Artikel und ist nur für Redakteure und Admins sichtbar. Sie steht weder in der API noch in Artikelversionen oder der Suche und ändert das Änderungsdatum des Artikels nicht. Frühere Fassungen werden nicht aufbewahrt. Mit dem Artikel wird sie gelöscht.

Der Katalogabgleich schreibt Maße und Gewicht nur an die Gruppe. Abweichende Werte, englische Bezeichnung, Innenverpackung und Notiz lässt er unverändert.

## Versionen

Ältere Artikelversionen kennen englische Bezeichnung, Innenverpackung und abweichende Werte nicht. Beim Wiederherstellen bleiben die aktuellen Werte bestehen.

## Aktualisierung und Rückkehr zur vorherigen Version

Die Migrationen `20270102100000` bis `20270102110000` ergänzen Spalten an `parts` und `part_groups` sowie eine Tabelle. Vor dem Einsatz die Datenbank sichern. Bei einem Code-Rollback Spalten und Tabelle behalten, ältere Programmversionen ignorieren sie. Eine Rücknahme der Migrationen löscht die Eingaben.

Der Branch baut auf `feature/baukasten-einstieg`, `feature/anleitungen` und `feature/artikelseite` auf. Deren Workflow-Commits für eigene Image-Tags gehören nicht in einen Merge.
