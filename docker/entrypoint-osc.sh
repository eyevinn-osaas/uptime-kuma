#!/bin/sh
set -e

# Map PORT env var - Uptime Kuma already reads PORT natively from server/config.js
# Default to 3001 if PORT is not set
export PORT="${PORT:-3001}"

# If OSC_HOSTNAME is provided, bypass the WebSocket origin check
# since the OSC reverse proxy may alter the Host header
if [ -n "$OSC_HOSTNAME" ]; then
  export UPTIME_KUMA_WS_ORIGIN_CHECK="bypass"
  export UPTIME_KUMA_DISABLE_FRAME_SAMEORIGIN="1"
fi

# If DATABASE_URL is provided, write db-config.json for MariaDB
# Expected format: mysql://user:password@hostname:port/dbname
if [ -n "$DATABASE_URL" ]; then
  mkdir -p ./data

  # Strip protocol prefix (mysql:// or mariadb://)
  DB_STRIPPED=$(echo "$DATABASE_URL" | sed 's|^[a-z]*://||')

  # Extract user:password part (before @)
  DB_USERPASS=$(echo "$DB_STRIPPED" | sed 's|@.*||')
  DB_USERNAME=$(echo "$DB_USERPASS" | sed 's|:.*||')
  DB_PASSWORD=$(echo "$DB_USERPASS" | sed 's|^[^:]*:||')

  # Extract host:port/dbname part (after @)
  DB_HOSTPART=$(echo "$DB_STRIPPED" | sed 's|^[^@]*@||')
  DB_HOSTNAME=$(echo "$DB_HOSTPART" | sed 's|[:/].*||')
  DB_PORT=$(echo "$DB_HOSTPART" | sed 's|^[^:]*:||; s|/.*||')
  DB_NAME=$(echo "$DB_HOSTPART" | sed 's|^[^/]*/||; s|?.*||')

  # Default port to 3306 if not specified
  if [ "$DB_PORT" = "$DB_HOSTNAME" ] || [ -z "$DB_PORT" ]; then
    DB_PORT="3306"
  fi

  cat > ./data/db-config.json <<DBEOF
{
    "type": "mariadb",
    "hostname": "$DB_HOSTNAME",
    "port": "$DB_PORT",
    "dbName": "$DB_NAME",
    "username": "$DB_USERNAME",
    "password": "$DB_PASSWORD"
}
DBEOF

  echo "Configured MariaDB: $DB_USERNAME@$DB_HOSTNAME:$DB_PORT/$DB_NAME"
fi

exec node server/server.js --host=0.0.0.0
