# ft-Datenbank auf TrueNAS mit Docker Compose

Für einen lokalen Test auf einem x86-64-Host mit Docker Compose V2 (mit `up --wait`), Git, OpenSSL und curl. Der Build braucht Internetzugang zu den Image-, Alpine-, Ruby- und npm-Registries. Die Lockdatei für Ruby enthält nur x86-64-Plattformen.

Puma liefert die Rails-App und die kompilierten Assets direkt aus. Das Standalone-Image deaktiviert die Annahme eines vorgeschalteten HTTPS-Proxys. Der Dienst bietet HTTP ohne lokale Anmeldung. Nur in einem vertrauenswürdigen LAN verwenden, ohne Portweiterleitung ins Internet. PostgreSQL 16 erhält keinen veröffentlichten Port.

## Erstinstallation über SSH

Den Block als normaler Benutzer mit sudo-Rechten in einer Bash-Sitzung auf TrueNAS ausführen. Er verwendet die lokale IPv4-Adresse der SSH-Verbindung für Port 3080. Bei IPv6, fehlender SSH-Verbindung oder bereits vorhandenem Zielverzeichnis bricht er ab. Für einen anderen Pool die erste Variable ändern. Kein vorhandenes Dataset mit eigenen ACLs umkonfigurieren.

```bash
(
  set -euo pipefail
  base=/mnt/ssd-storage/ftdb
  read -r client clientport bind serverport <<< "${SSH_CONNECTION:-}"
  [[ "$bind" =~ ^[0-9]+(\.[0-9]+){3}$ ]] || { echo "Bitte per IPv4-SSH verbinden."; exit 1; }
  sudo docker compose version
  sudo mkdir -m 700 "$base"
  sudo chown "$(id -u):$(id -g)" "$base"
  cd "$base"
  git clone --single-branch --branch feature/docker-standalone https://github.com/Flachzange/ftdb-fork.git source
  mkdir -m 700 postgres storage backups
  sudo chown 10001:10001 storage
  umask 077
  dbpass=$(openssl rand -hex 32)
  secret=$(openssl rand -hex 64)
  printf 'FTDB_BIND=%s\nFTDB_PORT=3080\nFTDB_DB_PASSWORD=ft%s\nFTDB_SECRET_KEY_BASE=%s\n' "$bind" "$dbpass" "$secret" > ftdb.env
  cd source
  sudo docker compose --env-file ../ftdb.env config --quiet
  sudo docker compose --env-file ../ftdb.env up -d --build --wait --wait-timeout 240
  url="http://$bind:3080"
  curl -fsS "$url/" -o /dev/null
  curl -fsS "$url/parts.json?size=1&page=1" | grep -q 'DEMO-1'
  sudo docker compose --env-file ../ftdb.env exec -T app ruby -rnet/http -ruri -e '
    base = URI("http://127.0.0.1:3000/")
    html = Net::HTTP.get(base)
    %w[js css].each do |ext|
      path = html[%r{(?:src|href)="(/assets/application[^"]*\.#{ext})"}, 1]
      abort "Asset fehlt: #{ext}" unless path
      Net::HTTP.get_response(base + path).value
    end'
  echo "Startseite, Demoartikel und Assets erreichbar unter $url/"
)
```

Die Vorlage `.env.example` beschreibt die vier Einstellungen. Der Block erzeugt die Datei `ftdb.env` außerhalb des Git-Verzeichnisses. Die Schlüssel aufbewahren. Ein nachträglicher Wechsel von FTDB_DB_PASSWORD in der Datei allein ändert das Passwort der initialisierten Datenbank nicht.

## Verhalten und Daten

- `postgres/` enthält den PostgreSQL-Cluster. Der PostgreSQL-Entrypoint richtet dessen Eigentümer beim ersten Start ein.
- `storage/` ist der persistente Active-Storage-Ordner für UID/GID 10001. Der App-Container läuft ohne Root-Rechte.
- `backups/` ist für manuelle Sicherungen vorgesehen.
- Beim Start führt Rails `db:prepare` aus. Bei leeren Kategorien, Artikelgruppen und Artikeln entsteht genau ein lokaler Demoartikel. Ohne ihn greift die Startseite auf eine fehlende Kategorie und die JSON-Suche auf einen fehlenden Artikel zu.
- Die Anwendung übernimmt weder das Community-Login noch den Online-Katalog. **Der vorhandene Task db:importftdb löscht vor dem Import lokale Daten einschließlich persönlicher Bestände.** Er wird hier nicht aufgerufen.

## Betrieb

Status und Fehlerdiagnose, auch nach einem abgebrochenen Start:

```bash
cd /mnt/ssd-storage/ftdb/source &&
sudo docker compose --env-file ../ftdb.env ps -a &&
sudo docker compose --env-file ../ftdb.env logs --tail=100 app db
```

Erneuter Start oder Neubau nach lokalen Änderungen:

```bash
cd /mnt/ssd-storage/ftdb/source &&
sudo docker compose --env-file ../ftdb.env up -d --build --wait --wait-timeout 240
```

Datenbank vor einem Update sichern. Zusätzlich den Ordner storage und die Datei ftdb.env sichern. Bei aktiven Schreibzugriffen vorher den App-Dienst stoppen.

```bash
(
  set -eu
  umask 077
  cd /mnt/ssd-storage/ftdb/source
  dest="../backups/ftdb-$(date +%Y%m%d-%H%M%S).dump"
  sudo docker compose --env-file ../ftdb.env exec -T db pg_dump -U ftdb -d ftdb -Fc > "$dest.partial"
  mv "$dest.partial" "$dest"
)
```

Container entfernen und die persistenten Verzeichnisse behalten:

```bash
cd /mnt/ssd-storage/ftdb/source &&
sudo docker compose --env-file ../ftdb.env down
```
