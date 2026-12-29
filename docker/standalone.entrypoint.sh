#!/bin/sh
set -eu

if [ "${1:-}" != serve ]; then
  exec "$@"
fi

: "${SECRET_KEY_BASE:?Missing Rails secret}"
: "${DATABASE_PASSWORD:?Missing PostgreSQL password}"
if [ ! -w storage ]; then
  echo 'storage must be writable by UID 10001' >&2
  exit 1
fi

bundle exec rails db:prepare
bundle exec rails runner docker/standalone.seed.rb
# Ignore upstream's per-CPU worker count on large NAS hosts.
exec bundle exec puma -C - -w 0 -t 1:5 -b tcp://0.0.0.0:3000 config.ru
