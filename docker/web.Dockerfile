FROM caddy:2.11-alpine

COPY docker/Caddyfile /etc/caddy/Caddyfile

COPY public /srv/app