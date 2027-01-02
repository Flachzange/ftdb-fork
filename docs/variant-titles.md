# Individuelle Artikelnamen

Der optionale Artikelname gilt nur für die gewählte Variante. Ein leeres Feld verwendet wieder den Gruppennamen. Artikel- und Gruppenbeschreibung bleiben getrennt. Gewicht und Maße gelten für die ganze Gruppe, sofern der Artikel keine abweichenden Werte führt, siehe [Artikel bearbeiten](edit-page.md).

Beim Wechsel in eine andere Gruppe bleibt der bisherige Name erhalten. Die vorausgewählte Übernahme setzt die alte Gruppenbeschreibung als eigenen Absatz vor die Artikelbeschreibung. Wer sie abwählt, verliert beim Verschieben des letzten Artikels die Beschreibung der gelöschten Gruppe. Die Zielgruppe bleibt unverändert.

Die API liefert den Grundnamen in `base_title` und die optionale Eingabe in `alternative_title`. `part_group.title` bleibt der Gruppenname. Der Suchschlüssel `part_group.title` findet beide Namen. CSV-Export, Suchfeld und Spaltenfilter der Tabellen arbeiten mit dem angezeigten Namen.

## Aktualisierung und Rückkehr zur vorherigen Version

Vor dem Einsatz Datenbank sichern, `bin/rails db:migrate` ausführen und die Frontend-Assets neu bauen. Die neue Spalte ist optional. Bestehende Artikel benötigen keine Anpassung.

Bei einem Code-Rollback die Spalte behalten. Die alte Version zeigt nur Gruppennamen und kann Varianten mit sonst identischen Merkmalen nicht mehr gemeinsam validieren. Solche Gruppen vorab prüfen. Eine Rücknahme der Migration löscht individuelle Namen und stellt frühere Gruppenzuordnungen nicht wieder her.
