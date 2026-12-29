# ft-Datenbank auf TrueNAS mit Docker Compose

Für einen x86-64-Host mit Docker Compose V2 (mit `up --wait`), OpenSSL und curl. Auf dem NAS werden nur die Compose-Datei, die lokale Konfiguration, Images und Daten benötigt. Kein Git-Checkout und kein Build auf TrueNAS.

## Image und Zugriffsrechte

[GitHub Actions](https://github.com/Flachzange/ftdb-fork/actions) baut bei einem Push auf `feature/docker-standalone` oder `testing` das Linux-Image. Der Test startet PostgreSQL 16 und das lokale Image, prüft Startseite, JavaScript, CSS und Demoartikel und wiederholt die Prüfung nach einem App-Neustart. Erst nach Erfolg wird das Image als `ghcr.io/flachzange/ftdb-fork:sha-<vollständige Commit-ID>` und als `testing` veröffentlicht. Beide Branches aktualisieren denselben Testkanal. Kein automatisches Update des NAS und kein automatisches Überschreiben von `latest`.

Ein manueller Start über `workflow_dispatch` setzt voraus, dass die Workflow-Datei auch im Standardbranch liegt. Dort wurde nichts geändert.

Bei einem privaten GHCR-Paket einmalig als derselbe Docker-Benutzer anmelden, der Compose ausführt. Als Passwort einen GitHub-Token (classic) mit `read:packages` verwenden. Bei einem öffentlichen Paket entfällt dieser Schritt.

```bash
sudo docker login ghcr.io -u Flachzange
```

## Erstinstallation über IPv4-SSH

Erst nach erfolgreicher Veröffentlichung ausführen. Puma liefert Rails und die kompilierten Assets über HTTP aus. Nur im vertrauenswürdigen LAN ohne Portweiterleitung nutzen. PostgreSQL hat keinen veröffentlichten Port. Der Block verwendet die lokale IPv4-Adresse der SSH-Verbindung. Er bricht bei einem bestehenden Zielverzeichnis ab. Die Compose-Datei wird aus dem Commit des heruntergeladenen Images bezogen.

```bash
(
  set -euo pipefail
  base=/mnt/ssd-storage/ftdb
  read -r client clientport bind serverport <<< "${SSH_CONNECTION:-}"
  [[ "$bind" =~ ^[0-9]+(\.[0-9]+){3}$ ]] || { echo "Bitte per IPv4-SSH verbinden."; exit 1; }
  sudo docker compose version
  image=ghcr.io/flachzange/ftdb-fork:testing
  sudo docker pull "$image"
  revision=$(sudo docker image inspect --format '{{ index .Config.Labels "org.opencontainers.image.revision" }}' "$image")
  [[ "$revision" =~ ^[0-9a-f]{40}$ ]]
  sudo mkdir -m 700 "$base"
  sudo chown "$(id -u):$(id -g)" "$base"
  cd "$base"
  umask 077
  curl -fsSL "https://raw.githubusercontent.com/Flachzange/ftdb-fork/$revision/compose.yaml" -o compose.yaml
  mkdir postgres storage backups
  sudo chown 10001:10001 storage
  dbpass=$(openssl rand -hex 32)
  secret=$(openssl rand -hex 64)
  printf 'FTDB_BIND=%s\nFTDB_PORT=3080\nFTDB_DB_PASSWORD=ft%s\nFTDB_SECRET_KEY_BASE=%s\n' "$bind" "$dbpass" "$secret" > .env
  sudo docker compose config --quiet
  sudo docker compose up -d --no-build --wait --wait-timeout 240
  curl -fsS "http://$bind:3080/" -o /dev/null
  echo "Startseite erreichbar unter http://$bind:3080/"
)
```

Die Vorlage `.env.example` beschreibt die Einstellungen. Die Datei `.env` privat sichern. Ändern von FTDB_DB_PASSWORD allein ändert das Passwort der initialisierten Datenbank nicht. Die Installation richtet kein lokales Login ein. Rails legt bei vollständig leerem Katalog einen Demoartikel an. Der destruktive Task `db:importftdb` wird nicht ausgeführt.

## Betrieb

Vor Updates die Datenbank sichern und zusätzlich `storage/` sowie `.env` sichern. Bei aktiven Schreibzugriffen vorher den App-Dienst stoppen.

```bash
(
  set -eu
  umask 077
  cd /mnt/ssd-storage/ftdb
  dest="backups/ftdb-$(date +%Y%m%d-%H%M%S).dump"
  sudo docker compose exec -T db pg_dump -U ftdb -d ftdb -Fc > "$dest.partial"
  mv "$dest.partial" "$dest"
)
```

Images aktualisieren. Änderungen der Compose-Datei separat prüfen. Für eine bestimmte Version in `.env` die Variable FTDB_TAG auf den veröffentlichten sha-Tag setzen. Ein Image-Wechsel macht Datenbankmigrationen nicht rückgängig.

```bash
cd /mnt/ssd-storage/ftdb &&
sudo docker compose pull &&
sudo docker compose up -d --no-build --wait --wait-timeout 240
```

Status und Fehlerdiagnose:

```bash
cd /mnt/ssd-storage/ftdb &&
sudo docker compose ps -a &&
sudo docker compose logs --tail=100 app db
```

## Umstellung einer vorhandenen lokalen Build-Installation

Das alte Layout verwendet `source/compose.yaml` und `ftdb.env`. Nach einer Sicherung die neue Compose-Datei direkt im übergeordneten Verzeichnis ablegen und die vorhandene `ftdb.env` mit Modus 600 als `.env` übernehmen. Keine neuen Kennwörter generieren. Die Pfade `postgres/` und `storage/` bleiben gleich. Vor dem Start die bisherigen Dienste mit der alten Compose-Datei stoppen. Niemals zwei PostgreSQL-Instanzen gleichzeitig auf denselben Datenpfad zugreifen lassen.
