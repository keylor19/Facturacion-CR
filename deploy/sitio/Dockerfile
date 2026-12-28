# Imagen del servidor del sitio y el panel (VPS separado de la API).
# Se construye desde la raíz del proyecto:  docker compose -f docker-compose.sitio.yml build
FROM caddy:2-alpine

COPY sitio/ /srv/sitio/
COPY api/panel/ /srv/sitio/panel/
COPY deploy/sitio/Caddyfile /etc/caddy/Caddyfile
COPY deploy/sitio/entrypoint.sh /entrypoint.sh

RUN chmod +x /entrypoint.sh && caddy fmt --overwrite /etc/caddy/Caddyfile

ENTRYPOINT ["/entrypoint.sh"]
