#!/bin/bash
set -e

db_host="${DB_HOST:-mariadb}"

if ! getent hosts "${db_host}" >/dev/null 2>&1; then
	echo "ERROR: Database host '${db_host}' is not resolvable inside this container."
	echo "This image expects the docker-compose mariadb service, or a DB_HOST value that the container network can resolve."
	echo "Run it with docker compose, or pass DB_HOST to a reachable MariaDB host before starting the container."
	exit 1
fi

if [ ! -d "sites/${SITE_NAME}" ]; then
	bench new-site "${SITE_NAME}" \
		--db-host "${db_host}" \
		--mariadb-root-password "${DB_ROOT_PASSWORD:-root}" \
		--admin-password "${ADMIN_PASSWORD:-admin}" \
		--mariadb-user-host-login-scope='%'
fi

bench --site "${SITE_NAME}" set-config db_host "${db_host}"
bench --site "${SITE_NAME}" set-config db_port "${DB_PORT:-3306}"

bench --site "${SITE_NAME}" install-app erpnext
bench --site "${SITE_NAME}" install-app hrms
bench --site "${SITE_NAME}" install-app wafierp_theme
bench --site "${SITE_NAME}" install-app bizpata

# Generate Procfile if missing — bench start requires it
if [ ! -f "Procfile" ]; then
    cat > Procfile <<-EOF
web: bench serve --port 8000
worker: bench worker --queue default
worker_long: bench worker --queue long
worker_short: bench worker --queue short
socketio: node apps/frappe/socketio.js
schedule: bench schedule
EOF
fi

exec bench start
