#!/usr/bin/env bash
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "Run with sudo: sudo ./deploy/setup.sh" >&2
  exit 1
fi

APP_DIR=/home/alexdev/stocks-deploy
APP_PORT=8002
SERVICE_NAME=stocks-deploy
NGINX_CONF=/etc/nginx/sites-available/default
NGINX_BACKUP=/etc/nginx/sites-available/default.bak
ENV_FILE=${APP_DIR}/.env
PUBLIC_HOST=151-248-122-107.cloudvps.regruhosting.ru
ALLOWED_HOSTS=151.248.122.107,${PUBLIC_HOST},localhost,127.0.0.1

if [ ! -f "${APP_DIR}/.env" ]; then
  echo "Missing ${APP_DIR}/.env" >&2
  exit 1
fi

if [ ! -d "${APP_DIR}/staticfiles" ]; then
  echo "Missing ${APP_DIR}/staticfiles" >&2
  exit 1
fi

if grep -q '^DJANGO_ALLOWED_HOSTS=' "$ENV_FILE"; then
  sed -i "s|^DJANGO_ALLOWED_HOSTS=.*|DJANGO_ALLOWED_HOSTS=${ALLOWED_HOSTS}|" "$ENV_FILE"
else
  echo "DJANGO_ALLOWED_HOSTS=${ALLOWED_HOSTS}" >> "$ENV_FILE"
fi
chown alexdev:alexdev "$ENV_FILE"
chmod 600 "$ENV_FILE"

if [ ! -f "$NGINX_BACKUP" ]; then
  cp "$NGINX_CONF" "$NGINX_BACKUP"
fi

cat > /etc/systemd/system/${SERVICE_NAME}.service <<EOF
[Unit]
Description=${SERVICE_NAME} gunicorn
After=network.target

[Service]
User=alexdev
Group=alexdev
WorkingDirectory=${APP_DIR}
EnvironmentFile=${APP_DIR}/.env
ExecStart=${APP_DIR}/.venv/bin/gunicorn --workers 2 --no-control-socket --bind 127.0.0.1:${APP_PORT} stocks_products.wsgi:application
Restart=always

[Install]
WantedBy=multi-user.target
EOF

cat > "$NGINX_CONF" <<EOF
server {
    listen 80 default_server;
    listen [::]:80 default_server;
    server_name _;

    location = /favicon.ico { access_log off; log_not_found off; }

    location /static/ {
        alias ${APP_DIR}/staticfiles/;
    }

    location / {
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_pass http://127.0.0.1:${APP_PORT};
    }
}
EOF

nginx -t
systemctl daemon-reload
systemctl enable "$SERVICE_NAME"
systemctl restart "$SERVICE_NAME"
systemctl reload nginx

for _ in $(seq 1 10); do
  if curl -fsSI "http://127.0.0.1:${APP_PORT}/" >/dev/null 2>&1; then
    break
  fi
  sleep 1
done

curl -fsSI "http://127.0.0.1:${APP_PORT}/" >/dev/null
curl -fsS http://127.0.0.1/ | grep -q "Склады и товары"
curl -fsS "http://${PUBLIC_HOST}/" | grep -q "Склады и товары"

echo "OK: http://${PUBLIC_HOST}/"
