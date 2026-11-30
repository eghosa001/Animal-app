#!/usr/bin/env bash
# Start an isolated Anima development stack and create two local-only users.
# Never invoke in production or against another application's database.
set -euo pipefail

cd "$(dirname "$0")/.."
if ! command -v docker >/dev/null 2>&1; then
  echo "Docker is required for the local API demo." >&2
  exit 1
fi

export ANIMA_DEMO_MODE=true
printf '%s\n' "Starting the local-only Anima demo API..."
docker compose --profile app up --build -d

printf 'Buyer demo password (hidden): '
IFS= read -rs BUYER_DEMO_PASSWORD
printf '\nSeller demo password (hidden): '
IFS= read -rs SELLER_DEMO_PASSWORD
printf '\n'
if [[ -z "$BUYER_DEMO_PASSWORD" || -z "$SELLER_DEMO_PASSWORD" ]]; then
  unset BUYER_DEMO_PASSWORD SELLER_DEMO_PASSWORD
  echo "No passwords provided. API is running; no accounts were created." >&2
  exit 1
fi

docker compose exec -T \
  -e "ANIMA_DEMO_BUYER_PASSWORD=$BUYER_DEMO_PASSWORD" \
  -e "ANIMA_DEMO_SELLER_PASSWORD=$SELLER_DEMO_PASSWORD" \
  api python manage.py seed_demo_accounts

unset BUYER_DEMO_PASSWORD SELLER_DEMO_PASSWORD
echo
echo "Local test accounts are prepared. Passwords were not printed or saved."
echo "Buyer: buyer@demo.anima.invalid"
echo "Seller: seller@demo.anima.invalid"
echo "API: http://127.0.0.1:8000/api/v1/demo/"
echo "No sample seller approval, real offers, charges or payment custody."
