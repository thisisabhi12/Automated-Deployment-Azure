#!/usr/bin/env bash
###############################################################################
# tests/smoke_test.sh
#
# Smoke test suite for the Blue-Green app.
# Runs against BASE_URL (the Green slot URL during CI).
#
# Usage:
#   BASE_URL=https://<app>-green.azurewebsites.net ./tests/smoke_test.sh
#
# Exit codes:
#   0 — all checks passed
#   1 — one or more checks failed
###############################################################################

set -euo pipefail

# ── Config ────────────────────────────────────────────────────────────────────
BASE_URL="${BASE_URL:?BASE_URL environment variable is required}"
APP_VERSION="${APP_VERSION:-}"          # optional: validate version matches
MAX_RETRIES=5
RETRY_DELAY=10
PASS=0
FAIL=0

# ── Colors ────────────────────────────────────────────────────────────────────
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

# ── Helpers ───────────────────────────────────────────────────────────────────
pass() { echo -e "${GREEN}  ✔ PASS${NC} — $1"; ((PASS++)); }
fail() { echo -e "${RED}  ✖ FAIL${NC} — $1"; ((FAIL++)); }
info() { echo -e "${YELLOW}  ℹ${NC} $1"; }

# Curl with retry logic
http_get() {
  local url="$1"
  local attempt=1
  local http_code body

  while [[ $attempt -le $MAX_RETRIES ]]; do
    body=$(curl -sf --max-time 10 -w "\n%{http_code}" "$url" 2>/dev/null || true)
    http_code=$(echo "$body" | tail -1)
    body=$(echo "$body" | head -n -1)

    if [[ "$http_code" =~ ^2 ]]; then
      echo "${http_code}|${body}"
      return 0
    fi

    info "Attempt $attempt/$MAX_RETRIES — HTTP $http_code. Retrying in ${RETRY_DELAY}s..."
    sleep "$RETRY_DELAY"
    ((attempt++))
  done

  echo "${http_code}|"
  return 1
}

# ── Header ────────────────────────────────────────────────────────────────────
echo ""
echo "╔══════════════════════════════════════════════════════╗"
echo "║           Blue-Green Smoke Test Suite                ║"
echo "╚══════════════════════════════════════════════════════╝"
echo ""
info "Target: ${BASE_URL}"
[[ -n "$APP_VERSION" ]] && info "Expected version: ${APP_VERSION}"
echo ""

# ── Test 1: Health endpoint returns 200 ──────────────────────────────────────
echo "▶ Test 1: GET /health"
result=$(http_get "${BASE_URL}/health") || { fail "/health endpoint unreachable after ${MAX_RETRIES} attempts"; result=""; }

if [[ -n "$result" ]]; then
  http_code=$(echo "$result" | cut -d'|' -f1)
  body=$(echo "$result" | cut -d'|' -f2-)

  if [[ "$http_code" == "200" ]]; then
    pass "HTTP 200 OK"
  else
    fail "Expected 200, got $http_code"
  fi

  # Validate JSON status field
  status_field=$(echo "$body" | grep -o '"status":"ok"' || true)
  if [[ -n "$status_field" ]]; then
    pass "Response contains {\"status\":\"ok\"}"
  else
    fail "Response missing {\"status\":\"ok\"} — got: $body"
  fi

  # Validate color field is "green"
  color_field=$(echo "$body" | grep -o '"color":"green"' || true)
  if [[ -n "$color_field" ]]; then
    pass "Slot color correctly reported as \"green\""
  else
    fail "Color field is not \"green\" — got: $body"
  fi

  # Optionally validate version
  if [[ -n "$APP_VERSION" ]]; then
    version_field=$(echo "$body" | grep -o "\"version\":\"${APP_VERSION}\"" || true)
    if [[ -n "$version_field" ]]; then
      pass "Version matches expected: ${APP_VERSION}"
    else
      fail "Version mismatch. Expected: ${APP_VERSION} — got: $body"
    fi
  fi
fi

echo ""

# ── Test 2: Root endpoint returns 200 ────────────────────────────────────────
echo "▶ Test 2: GET /"
result=$(http_get "${BASE_URL}/") || { fail "Root endpoint unreachable after ${MAX_RETRIES} attempts"; result=""; }

if [[ -n "$result" ]]; then
  http_code=$(echo "$result" | cut -d'|' -f1)
  body=$(echo "$result" | cut -d'|' -f2-)

  if [[ "$http_code" == "200" ]]; then
    pass "HTTP 200 OK"
  else
    fail "Expected 200, got $http_code"
  fi

  # Response should contain "green"
  if echo "$body" | grep -qi "green"; then
    pass "Response body references green environment"
  else
    fail "Root response does not mention 'green' — got: $body"
  fi
fi

echo ""

# ── Test 3: Metrics endpoint returns 200 ─────────────────────────────────────
echo "▶ Test 3: GET /metrics"
result=$(http_get "${BASE_URL}/metrics") || { fail "/metrics endpoint unreachable after ${MAX_RETRIES} attempts"; result=""; }

if [[ -n "$result" ]]; then
  http_code=$(echo "$result" | cut -d'|' -f1)
  body=$(echo "$result" | cut -d'|' -f2-)

  if [[ "$http_code" == "200" ]]; then
    pass "HTTP 200 OK"
  else
    fail "Expected 200, got $http_code"
  fi

  if echo "$body" | grep -q "http_requests_total"; then
    pass "Prometheus metric 'http_requests_total' present"
  else
    fail "Expected Prometheus metric 'http_requests_total' in response"
  fi
fi

echo ""

# ── Summary ───────────────────────────────────────────────────────────────────
TOTAL=$((PASS + FAIL))
echo "══════════════════════════════════════════════════════"
echo -e "Results: ${GREEN}${PASS} passed${NC} / ${RED}${FAIL} failed${NC} / ${TOTAL} total"
echo "══════════════════════════════════════════════════════"
echo ""

if [[ $FAIL -gt 0 ]]; then
  echo -e "${RED}❌ Smoke tests FAILED — slot swap will NOT proceed.${NC}"
  exit 1
else
  echo -e "${GREEN}✅ All smoke tests passed — slot swap approved.${NC}"
  exit 0
fi
