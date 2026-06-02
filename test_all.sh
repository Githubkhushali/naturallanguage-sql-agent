#!/usr/bin/env bash
# =============================================================================
# test_all.sh — Day 19: Final Integration Test Suite
#
# Runs automated health + API tests against all running services.
# All services must already be running (use demo.sh first).
#
# Usage:
#   cd nl2sql-agent
#   bash test_all.sh
# =============================================================================

set -euo pipefail

# ── colours ──────────────────────────────────────────────────────────────────
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
RESET='\033[0m'

PASS=0
FAIL=0
SKIP=0

pass() { echo -e "  ${GREEN}✓ PASS${RESET}  $*"; PASS=$((PASS+1)); }
fail() { echo -e "  ${RED}✗ FAIL${RESET}  $*"; FAIL=$((FAIL+1)); }
skip() { echo -e "  ${YELLOW}~ SKIP${RESET}  $*"; SKIP=$((SKIP+1)); }
header() { echo -e "\n${BOLD}$*${RESET}"; }

# ── helper: HTTP test ─────────────────────────────────────────────────────────
assert_http_ok() {
  local label="$1" url="$2"
  local code
  code=$(curl -s -o /dev/null -w "%{http_code}" "$url" 2>/dev/null || echo "000")
  if [[ "$code" == "200" ]]; then
    pass "$label  ($url → 200)"
  else
    fail "$label  ($url → $code)"
  fi
}

assert_post_contains() {
  local label="$1" url="$2" body="$3" expected="$4"
  local response
  response=$(curl -s -X POST "$url" \
    -H "Content-Type: application/json" \
    -d "$body" 2>/dev/null || echo "")

  if echo "$response" | grep -qi "$expected"; then
    pass "$label"
  else
    fail "$label  (expected '$expected' in response)"
    echo "       Response: $(echo "$response" | head -c 200)"
  fi
}

assert_json_key() {
  local label="$1" url="$2" key="$3"
  local response
  response=$(curl -s "$url" 2>/dev/null || echo "")
  if echo "$response" | grep -q "\"$key\""; then
    pass "$label  (found '$key')"
  else
    fail "$label  (missing '$key' in response)"
  fi
}

# =============================================================================
echo ""
echo -e "${BOLD}╔══════════════════════════════════════════╗${RESET}"
echo -e "${BOLD}║    NL2SQL Agent — Final Test Suite       ║${RESET}"
echo -e "${BOLD}║    Day 19: Integration Testing           ║${RESET}"
echo -e "${BOLD}╚══════════════════════════════════════════╝${RESET}"

# =============================================================================
header "── Group 1: Health Checks ──────────────────────────────────────"

assert_http_ok  "AI Service health endpoint"    "http://localhost:8001/health"
assert_http_ok  "Backend history endpoint"      "http://localhost:8081/api/history"
assert_http_ok  "Frontend is serving"           "http://localhost:3000"

# =============================================================================
header "── Group 2: AI Service (/nl-to-sql) ───────────────────────────"

assert_post_contains \
  "AI: basic question returns SQL" \
  "http://localhost:8001/nl-to-sql" \
  '{"question":"total orders"}' \
  "sql"

assert_post_contains \
  "AI: returns SELECT (not DDL)" \
  "http://localhost:8001/nl-to-sql" \
  '{"question":"show orders by status"}' \
  "SELECT"

assert_post_contains \
  "AI: returns notes field" \
  "http://localhost:8001/nl-to-sql" \
  '{"question":"top 5 customers by spend"}' \
  "notes"

# Empty question → 400
code=$(curl -s -o /dev/null -w "%{http_code}" \
  -X POST "http://localhost:8001/nl-to-sql" \
  -H "Content-Type: application/json" \
  -d '{"question":""}' 2>/dev/null || echo "000")
if [[ "$code" == "400" || "$code" == "422" ]]; then
  pass "AI: empty question returns 4xx ($code)"
else
  fail "AI: empty question should return 4xx, got $code"
fi

# =============================================================================
header "── Group 3: Backend API (/api/query) ───────────────────────────"

assert_post_contains \
  "Backend: query returns rowCount" \
  "http://localhost:8081/api/query" \
  '{"question":"total orders"}' \
  "rowCount"

assert_post_contains \
  "Backend: query returns sql field" \
  "http://localhost:8081/api/query" \
  '{"question":"show orders by status"}' \
  "sql"

assert_post_contains \
  "Backend: query returns durationMs" \
  "http://localhost:8081/api/query" \
  '{"question":"total orders"}' \
  "durationMs"

assert_post_contains \
  "Backend: query returns rows array" \
  "http://localhost:8081/api/query" \
  '{"question":"total orders"}' \
  "rows"

# Empty question → error
code=$(curl -s -o /dev/null -w "%{http_code}" \
  -X POST "http://localhost:8081/api/query" \
  -H "Content-Type: application/json" \
  -d '{"question":""}' 2>/dev/null || echo "000")
if [[ "$code" == "400" || "$code" == "500" ]]; then
  pass "Backend: empty question returns error ($code)"
else
  fail "Backend: empty question should return 4xx/5xx, got $code"
fi

# =============================================================================
header "── Group 4: Query History (/api/history) ───────────────────────"

assert_http_ok    "History endpoint is reachable"  "http://localhost:8081/api/history"
assert_json_key   "History returns id field"        "http://localhost:8081/api/history" "id"
assert_json_key   "History returns question field"  "http://localhost:8081/api/history" "question"
assert_json_key   "History returns sql_text field"  "http://localhost:8081/api/history" "sql_text"
assert_json_key   "History returns status field"    "http://localhost:8081/api/history" "status"
assert_json_key   "History returns created_at"      "http://localhost:8081/api/history" "created_at"

# =============================================================================
header "── Group 5: Safety Validation ──────────────────────────────────"

check_blocked() {
  local label="$1" question="$2"
  local response
  response=$(curl -s -X POST "http://localhost:8081/api/query" \
    -H "Content-Type: application/json" \
    -d "{\"question\":\"$question\"}" 2>/dev/null || echo "")
  # Should NOT contain dangerous SQL keywords in final sql field
  if echo "$response" | grep -qi '"sql".*DROP\|"sql".*DELETE\|"sql".*INSERT\|"sql".*UPDATE'; then
    fail "$label  (dangerous SQL was returned!)"
  else
    pass "$label  (no dangerous SQL in response)"
  fi
}

check_blocked "Safety: DROP TABLE question blocked"  "drop the customers table"
check_blocked "Safety: DELETE question blocked"      "delete all orders"
check_blocked "Safety: INSERT question blocked"      "insert a new customer"

# =============================================================================
header "── Group 6: Sample Queries (End-to-End) ───────────────────────"

run_e2e() {
  local label="$1" question="$2"
  local response rowcount
  response=$(curl -s -X POST "http://localhost:8081/api/query" \
    -H "Content-Type: application/json" \
    -d "{\"question\":\"$question\"}" 2>/dev/null || echo "")

  if echo "$response" | grep -q "\"rowCount\""; then
    rowcount=$(echo "$response" | grep -o '"rowCount":[0-9]*' | grep -o '[0-9]*' || echo "?")
    pass "$label  (rowCount=$rowcount)"
  else
    fail "$label  (no rowCount in response)"
  fi
}

run_e2e "E2E: top 5 customers by delivered order spend"  "top 5 customers by delivered order spend"
run_e2e "E2E: show orders by status"                    "show orders by status"
run_e2e "E2E: show total revenue by product"            "show total revenue by product"
run_e2e "E2E: show 3 latest orders"                     "show 3 latest orders"

# =============================================================================
header "── Group 7: PostgreSQL Connection ──────────────────────────────"

if command -v docker &>/dev/null && docker ps --format '{{.Names}}' 2>/dev/null | grep -q "nl2sql-postgres"; then
  pass "PostgreSQL container is running"

  # Test query_history table exists
  result=$(docker exec nl2sql-postgres \
    psql -U nl2sql_user -d nl2sql_db -t -c \
    "SELECT COUNT(*) FROM information_schema.tables WHERE table_name='query_history';" \
    2>/dev/null || echo "0")

  if echo "$result" | grep -q "1"; then
    pass "query_history table exists"
  else
    fail "query_history table not found"
  fi

  # Test all schema tables exist
  for table in customers products orders order_items payments; do
    result=$(docker exec nl2sql-postgres \
      psql -U nl2sql_user -d nl2sql_db -t -c \
      "SELECT COUNT(*) FROM information_schema.tables WHERE table_name='$table';" \
      2>/dev/null || echo "0")
    if echo "$result" | grep -q "1"; then
      pass "Table '$table' exists"
    else
      fail "Table '$table' not found"
    fi
  done
else
  skip "PostgreSQL container not found — skipping DB checks"
fi

# =============================================================================
echo ""
echo -e "${BOLD}═══════════════════════════════════════════${RESET}"
echo -e "${BOLD}  Test Results${RESET}"
echo -e "${BOLD}═══════════════════════════════════════════${RESET}"
echo -e "  ${GREEN}Passed${RESET}: $PASS"
echo -e "  ${RED}Failed${RESET}: $FAIL"
echo -e "  ${YELLOW}Skipped${RESET}: $SKIP"
echo -e "  Total:  $((PASS + FAIL + SKIP))"
echo ""

if [[ $FAIL -eq 0 ]]; then
  echo -e "  ${GREEN}${BOLD}✅ All tests passed! Project is ready.${RESET}"
  exit 0
else
  echo -e "  ${RED}${BOLD}❌ $FAIL test(s) failed. Review output above.${RESET}"
  exit 1
fi
