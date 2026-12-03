#!/bin/sh
set -e

# 1. Replace build-time NEXT_PUBLIC_* placeholders with runtime environment variables
for var in \
  NEXT_PUBLIC_BASE_URL \
  NEXT_PUBLIC_APP_BASE_HOST \
  NEXT_PUBLIC_WEBHOOK_BASE_HOST \
  NEXT_PUBLIC_MARKETING_URL \
  NEXT_PUBLIC_DOCS_URL \
  NEXT_PUBLIC_HANKO_TENANT_ID
do
  eval val=\$$var
  if [ -n "$val" ]; then
    find /app/.next -type f \( -name "*.js" -o -name "*.html" -o -name "*.json" \) \
      -exec sed -i "s|${var}|${val}|g" {} +
  fi
done

# 2. Apply pending Prisma database migrations when POSTGRES_PRISMA_URL is set
if [ -n "$POSTGRES_PRISMA_URL" ]; then
  echo "[entrypoint] POSTGRES_PRISMA_URL is set — running Prisma database migrations..."
  ./node_modules/.bin/prisma migrate deploy
else
  echo "[entrypoint] POSTGRES_PRISMA_URL is unset — skipping Prisma database migrations."
fi

echo "[entrypoint] Starting Papermark production server..."
exec "$@"
