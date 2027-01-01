# Artikel bearbeiten

Die Seite trennt, was für alle Varianten gilt, von dem, was nur den geöffneten Artikel betrifft. Der gemeinsame Kasten nennt die anderen Varianten. Danach folgen interne Notiz, Anleitungen, Stückliste und Anhänge, wie auf der Artikelseite.

„Inlay“ und „Anzahl Modelle“ erscheinen, wenn die gewählte Kategorie unter der Baukasten-Kategorie liegt (`root` in `config/kit_tiles.yml`). Das gilt damit auch für neue Kästen ohne Stückliste. Ohne eine solche Kategorie erscheinen sie immer. Ausgefüllte Felder und Abschnitte bleiben unabhängig von der Kategorie sichtbar.

## Neue Felder

- **Englische Bezeichnung** (`part_groups.english_title`): gilt für alle Varianten. Die Suche findet sie über den Schlüssel `part_group.title`, die API liefert sie in `part_group.english_title`. Vorhandene Zeilen „Englisch: …“ in den Zusatzinformationen werden nicht automatisch übernommen. Beim Wechsel in eine andere Gruppe wandert sie mit den Zusatzinformationen in den Artikel, sofern die Übernahme gewählt ist.
- **Inlay** (`parts.inlay`): `tray`, `blister`, `styrofoam`, `cardboard`, `none` oder `other`. Leer bedeutet unbekannt.
- **Interne Notiz** (`part_notes`): gilt für einen Artikel und ist nur für Redakteure und Admins sichtbar. Sie steht weder in der API noch in Artikelversionen oder der Suche und ändert das Änderungsdatum des Artikels nicht. Frühere Fassungen werden nicht aufbewahrt. Mit dem Artikel wird sie gelöscht.

Der Katalogabgleich überträgt keines der drei Felder und lässt lokale Werte unverändert.

## Versionen

Ältere Artikelversionen kennen englische Bezeichnung und Inlay nicht. Beim Wiederherstellen bleiben die aktuellen Werte bestehen.

## Aktualisierung und Rückkehr zur vorherigen Version

Die Migrationen `20270102100000` bis `20270102100200` ergänzen zwei optionale Spalten und eine Tabelle. Vor dem Einsatz die Datenbank sichern. Bei einem Code-Rollback Spalten und Tabelle behalten, ältere Programmversionen ignorieren sie. Eine Rücknahme der Migrationen löscht die Eingaben.

Der Branch baut auf `feature/baukasten-einstieg`, `feature/anleitungen` und `feature/artikelseite` auf. Deren Workflow-Commits für eigene Image-Tags gehören nicht in einen Merge.
