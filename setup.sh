#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"

echo "==> Checking Podman installation..."
if ! command -v podman &> /dev/null; then
  echo "Podman is not installed. Aborting."
  exit 1
fi

if ! command -v podman-compose &> /dev/null; then
  echo "podman-compose is not installed. Aborting."
  exit 1
fi

echo "==> Verifying rootless Podman setup..."
podman info --format '{{.Host.Security.Rootless}}' | grep -q true || {
  echo "Podman is not running in rootless mode. Aborting."
  exit 1
}

if [ ! -f .env ]; then
  echo "==> Creating .env from .env.example..."
  cp .env.example .env
  echo "!! Edit .env with your secrets before continuing."
fi

if [ ! -f backend/package.json ]; then
  echo "==> Scaffolding MedusaJS backend..."
  npx create-medusa-app@latest backend --skip-db --no-browser
fi

if [ ! -f storefront/package.json ]; then
  echo "==> Scaffolding Next.js storefront..."
  npx create-next-app@latest storefront --typescript --tailwind --eslint --app --src-dir --import-alias "@/*"
fi

echo "==> Building images with podman-compose..."
podman-compose build

echo "==> Starting containers..."
podman-compose up -d

echo "==> Waiting for Postgres to become healthy..."
until podman exec medusa-postgres pg_isready -U "$(grep POSTGRES_USER .env | cut -d '=' -f2)" &> /dev/null; do
  sleep 2
done

echo "==> Running Medusa database migrations..."
podman exec medusa-backend npx medusa db:migrate

echo "==> Setup complete."
echo "Backend:    http://localhost:9000"
echo "Storefront: http://localhost:8000"
