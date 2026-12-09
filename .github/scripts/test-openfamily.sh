#!/usr/bin/env bash
# Tests a running kyle-openfamily stack (see .github/workflows/openfamily-image.yml).
# Usage: test-openfamily.sh BASE_URL   (needs APP_PASSWORD and COMPOSE in the environment)
#
# Requests from the runner reach Caddy from Docker's private gateway address, as they do
# from Umbrel's proxy. "Funnel" requests carry what Tailscale Funnel adds: the
# Tailscale-Funnel-Request header and the visitor's public IP in X-Forwarded-For.
set -uo pipefail

B=$1
fail=0

check() { # name expected actual
  if [ "$2" = "$3" ]; then echo "ok    $1 ($3)"; else echo "FAIL  $1: expected $2, got $3"; fail=1; fi
}
not200() { # name actual
  if [ "$2" != 200 ]; then echo "ok    $1 ($2)"; else echo "FAIL  $1: returned 200"; fail=1; fi
}
code() { curl -s -o /dev/null -w '%{http_code}' "$@"; }
login() { # email password [curl args]
  local e=$1 p=$2
  shift 2
  curl -s -o /tmp/login.json -w '%{http_code}' -X POST "$B/auth/login" \
    -H 'Content-Type: application/json' -d "{\"email\":\"$e\",\"password\":\"$p\"}" "$@"
}

echo "== Basics"
check "health" 200 "$(code "$B/healthz")"
check "admin sign-in" 200 "$(login admin@openfamily.local "$APP_PASSWORD")"
T=$(jq -r .access_token /tmp/login.json)
AUTH=(-H "Authorization: Bearer $T")
check "signup without invite" 403 "$(code -X POST "$B/auth/register" -H 'Content-Type: application/json' \
  -d '{"email":"someone@example.com","password":"supersecret123","name":"Someone"}')"

echo "== Admin from home or the tailnet"
check "/admin/ from LAN" 200 "$(code "$B/admin/")"
check "admin API from LAN" 200 "$(code "${AUTH[@]}" "$B/api/admin/families")"
check "admin API from a tailnet IP" 200 "$(code "${AUTH[@]}" -H 'X-Forwarded-For: 100.101.102.103' "$B/api/admin/families")"

echo "== Admin through Funnel (with a valid admin token)"
FUNNEL=(-H 'Tailscale-Funnel-Request: ?1' -H 'X-Forwarded-For: 203.0.113.10')
body=$(curl -s "${FUNNEL[@]}" "$B/admin/")
case "$body" in *"only available at home"*) echo "ok    funnel /admin/ shows the lockout message" ;; *) echo "FAIL  funnel /admin/ body: $body"; fail=1 ;; esac
for path in /admin /admin/ /admin/index.html /api/admin/families /api/admin/ws /API/admin/families \
  //api/admin/families /api//admin/families /api/admin/./families /api/./admin/families \
  /x/../api/admin/families /admin/../api/admin/families /api/admin%2Ffamilies /%61pi/admin/families; do
  not200 "funnel $path" "$(code --path-as-is "${AUTH[@]}" "${FUNNEL[@]}" "$B$path")"
done
not200 "funnel header alone (private IP)" "$(code "${AUTH[@]}" -H 'Tailscale-Funnel-Request: ?1' "$B/api/admin/families")"
not200 "public IP without funnel header" "$(code "${AUTH[@]}" -H 'X-Forwarded-For: 203.0.113.11' "$B/api/admin/families")"
not200 "public IP hidden behind a private one" "$(code "${AUTH[@]}" -H 'X-Forwarded-For: 203.0.113.12, 127.0.0.1' "$B/api/admin/families")"

echo "== Phone app through Funnel"
check "funnel /healthz" 200 "$(code "${FUNNEL[@]}" "$B/healthz")"
check "funnel /config" 200 "$(code "${FUNNEL[@]}" "$B/config")"
check "funnel sign-in" 200 "$(login admin@openfamily.local "$APP_PASSWORD" "${FUNNEL[@]}")"
check "funnel /me" 200 "$(code "${AUTH[@]}" "${FUNNEL[@]}" "$B/me")"
check "funnel /family" 200 "$(code "${AUTH[@]}" "${FUNNEL[@]}" "$B/family")"

echo "== Sign-in limits use the real visitor IP"
for i in $(seq 1 20); do login "nobody$i@example.com" wrong -H 'X-Forwarded-For: 198.51.100.1' >/dev/null; done
check "21st sign-in from one IP" 429 "$(login nobody21@example.com wrong -H 'X-Forwarded-For: 198.51.100.1')"
check "spoofed True-Client-IP / X-Real-IP ignored" 429 "$(login nobody22@example.com wrong \
  -H 'X-Forwarded-For: 198.51.100.1' -H 'True-Client-IP: 198.51.100.99' -H 'X-Real-IP: 198.51.100.98')"
check "made-up left X-Forwarded-For entry ignored" 429 "$(login nobody23@example.com wrong -H 'X-Forwarded-For: 198.51.100.97, 198.51.100.1')"
check "proxy hop on the right skipped" 429 "$(login nobody24@example.com wrong -H 'X-Forwarded-For: 198.51.100.1, 127.0.0.1')"
check "another visitor unaffected" 401 "$(login nobody25@example.com wrong -H 'X-Forwarded-For: 198.51.100.2')"
check "your own sign-in unaffected" 200 "$(login admin@openfamily.local "$APP_PASSWORD")"

echo "== Restart"
$COMPOSE restart
$COMPOSE up -d --wait --wait-timeout 120
check "sign-in after restart" 200 "$(login admin@openfamily.local "$APP_PASSWORD")"
sudo ls -la "$APP_DATA_DIR/data/db"

exit $fail
