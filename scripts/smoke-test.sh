#!/usr/bin/env bash
# Smoke test for the local playground (docker-compose.yml + examples/kong.yml).
# Uses HTTPie. Run with: make smoke   (or ./scripts/smoke-test.sh)
set -uo pipefail

PROXY="${PROXY:-localhost:8000}"
ADMIN="${ADMIN:-localhost:8001}"
FAILURES=0

green() { printf '\033[32m%s\033[0m\n' "$*"; }
red()   { printf '\033[31m%s\033[0m\n' "$*"; }
step()  { printf '\n\033[1m☕ %s\033[0m\n' "$*"; }

check() { # check "<description>" <command...>
  local desc="$1"; shift
  if "$@" >/dev/null 2>&1; then green "  ✔ $desc"; else red "  ✘ $desc"; FAILURES=$((FAILURES + 1)); fi
}

command -v http >/dev/null || { red "HTTPie not found. Install it with: brew install httpie"; exit 1; }

step "Kong is up and the plugin is loaded"
check "Admin API answers" http --check-status --quiet GET "$ADMIN/status"
check "cafezinho is in the list of enabled plugins" \
  bash -c "http --body GET '$ADMIN/' | grep -q '\"cafezinho\"'"

step "GET /cafe/anything (default config, pt-BR)"
H1="$(http --headers GET "$PROXY/cafe/anything")"
echo "$H1" | grep -iE '^HTTP/|^x-cafezinho' | sed 's/^/    /'
check "status 200"                    grep -q 'HTTP/1.1 200' <<<"$H1"
check "X-Cafezinho greeting present"  grep -qi '^X-Cafezinho: ' <<<"$H1"
check "served by Willian Leite"       grep -qi '^X-Cafezinho-Served-By: Willian Leite' <<<"$H1"
check "brew time in ms"               grep -Eqi '^X-Cafezinho-Brew-Time-Ms: [0-9]+' <<<"$H1"

step "GET /teapot/anything (English, custom header X-Coffee)"
H2="$(http --headers GET "$PROXY/teapot/anything")"
echo "$H2" | grep -iE '^HTTP/|^x-coffee' | sed 's/^/    /'
check "status 200"                    grep -q 'HTTP/1.1 200' <<<"$H2"
check "X-Coffee greeting present"     grep -qi '^X-Coffee: ' <<<"$H2"

step "GET /teapot/anything with X-Brew: coffee (RFC 2324 easter egg)"
R3="$(http --print=hb GET "$PROXY/teapot/anything" X-Brew:coffee)"
echo "$R3" | tail -n 4 | sed 's/^/    /'
check "status 418 I'm a teapot"       grep -q 'HTTP/1.1 418' <<<"$R3"
check "teapot message in the body"    grep -q 'teapot' <<<"$R3"

echo
if [ "$FAILURES" -eq 0 ]; then
  green "All good. Bom cafezinho! ☕"
else
  red "$FAILURES check(s) failed. Look at: docker compose logs kong"
  exit 1
fi
