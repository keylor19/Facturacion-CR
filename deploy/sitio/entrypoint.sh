#!/bin/sh
# Arranque del servidor del sitio y el panel: escribe la dirección de la API en el panel
# (js/config.js) y luego inicia Caddy. Este servidor no guarda ningún secreto.
set -e

# Solo esquema, dominio y puerto opcional (sin ruta ni comillas): así el valor no puede
# romper el JavaScript ni la política de seguridad de Caddy.
if ! printf '%s' "$API_URL" | grep -Eq '^https?://[A-Za-z0-9.-]+(:[0-9]{1,5})?$'; then
  echo "API_URL inválida o vacía: '$API_URL' (ejemplo: https://api.contaabi.cr, sin / al final)" >&2
  exit 1
fi
case "$API_URL" in
  http://localhost*|http://127.0.0.1*) ;;   # pruebas en la computadora
  http://*) echo "API_URL debe usar https:// (solo localhost puede ir sin cifrar)" >&2; exit 1 ;;
esac

cat > /srv/sitio/panel/js/config.js <<EOF
// Generado al arrancar el contenedor (deploy/sitio/entrypoint.sh). No editar aquí.
export const API_URL = '$API_URL';
EOF

exec caddy run --config /etc/caddy/Caddyfile --adapter caddyfile
