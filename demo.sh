#!/usr/bin/env bash
# =============================================================================
# demo.sh — NL2SQL Agent: One-command startup + health verification
# Day 18 deliverable
#
# Usage:
#   ./demo.sh           — start all services
#   ./demo.sh --stop    — kill all background services
#   ./demo.sh --status  — check which services are alive
# =============================================================================

set -euo pipefail

# ── colours ─────────────────────────────────────────────────────────────────
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
CYAN='\033[0;36m'
BOLD='\033[1m'
RESET='\033[0m'

info()    { echo -e "${CYAN}[INFO]${RESET}  $*"; }
success() { echo -e "${GREEN}[OK]${RESET}    $*"; }
warn()    { echo -e "${YELLOW}[WARN]${RESET}  $*"; }
error()   { echo -e "${RED}[ERROR]${RESET} $*"; }
header()  { echo -e "\n${BOLD}$*${RESET}"; }

# ── paths ────────────────────────────────────────────────────────────────────
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

PID_FILE="$PROJECT_ROOT/.demo_pids"

# ── helpers ──────────────────────────────────────────────────────────────────
wait_for_http() {
  local url="$1"
  local label="$2"
  local max_attempts=30
  local attempt=0

  info "Waiting for $label to be ready..."
  while [[ $attempt -lt $max_attempts ]]; do
    if curl -sf "$url" > /dev/null 2>&1; then
      success "$label is up ✓"
      return 0
    fi
    attempt=$((attempt + 1))
    sleep 2
  done

  error "$label did not respond at $url after $((max_attempts * 2))s"
  return 1
}

# ── --status ─────────────────────────────────────────────────────────────────
cmd_status() {
  header "=== Service Status ==="
  local all_ok=true

  check_url() {
    local url="$1" label="$2"
    if curl -sf "$url" > /dev/null 2>&1; then
      success "$label  →  $url"
    else
      error  "$label  →  $url  (not responding)"
      all_ok=false
    fi
  }

  check_url "http://localhost:8001/health"  "AI Service  (FastAPI  :8001)"
  check_url "http://localhost:8081/api/history" "Backend     (Spring   :8081)"
  check_url "http://localhost:3000"         "Frontend    (React    :3000)"

  if docker ps --format '{{.Names}}' 2>/dev/null | grep -q "nl2sql-postgres"; then
    success "PostgreSQL  (Docker   :5432)  →  container running"
  else
    error  "PostgreSQL  (Docker   :5432)  →  container not found"
    all_ok=false
  fi

  if ollama list 2>/dev/null | grep -q "llama3"; then
    success "Ollama llama3  →  model available"
  else
    warn   "Ollama llama3  →  model not found (run: ollama pull llama3)"
  fi

  echo ""
  $all_ok && success "All services are healthy." || warn "Some services are not running."
}

# ── --stop ───────────────────────────────────────────────────────────────────
cmd_stop() {
  header "=== Stopping NL2SQL Agent ==="

  if [[ -f "$PID_FILE" ]]; then
    while IFS= read -r pid; do
      if kill -0 "$pid" 2>/dev/null; then
        kill "$pid" && info "Killed PID $pid"
      fi
    done < "$PID_FILE"
    rm -f "$PID_FILE"
  else
    warn "No PID file found. Services may have been started manually."
  fi

  info "Stopping Docker containers..."
  docker compose -f "$PROJECT_ROOT/docker-compose.yml" stop 2>/dev/null || true

  success "All services stopped."
}

# ── --start (default) ────────────────────────────────────────────────────────
cmd_start() {
  echo ""
  echo -e "${BOLD}╔══════════════════════════════════════════╗${RESET}"
  echo -e "${BOLD}║       NL2SQL Agent — Demo Startup        ║${RESET}"
  echo -e "${BOLD}╚══════════════════════════════════════════╝${RESET}"
  echo ""

  # ── pre-flight checks ──────────────────────────────────────────────────────
  header "=== Pre-flight Checks ==="

  for cmd in docker ollama java python3 node; do
    if command -v "$cmd" &>/dev/null; then
      success "$cmd found"
    else
      error  "$cmd is not installed or not on PATH"
      exit 1
    fi
  done

  # ── 1. PostgreSQL ──────────────────────────────────────────────────────────
  header "=== [1/5] PostgreSQL (Docker) ==="
  docker compose -f "$PROJECT_ROOT/docker-compose.yml" up -d
  sleep 3

  if docker ps --format '{{.Names}}' | grep -q "nl2sql-postgres"; then
    success "PostgreSQL container is running on :5432"
  else
    error "PostgreSQL failed to start. Check docker-compose.yml."
    exit 1
  fi

  # ── 2. Ollama ──────────────────────────────────────────────────────────────
  header "=== [2/5] Ollama (LLaMA3) ==="
  if ollama list 2>/dev/null | grep -q "llama3"; then
    success "llama3 model already available"
  else
    warn "llama3 not found — pulling now (this may take a few minutes)..."
    ollama pull llama3
  fi

  # Start ollama serve if not already running
  if ! curl -sf "http://localhost:11434" > /dev/null 2>&1; then
    info "Starting ollama serve..."
    ollama serve &
    OLLAMA_PID=$!
    echo "$OLLAMA_PID" >> "$PID_FILE"
    sleep 3
  else
    success "Ollama already running on :11434"
    OLLAMA_PID=""
  fi

  # ── 3. Python AI Service ───────────────────────────────────────────────────
  header "=== [3/5] Python AI Service (FastAPI :8001) ==="
  cd "$PROJECT_ROOT/ai-service-python"

  if [[ ! -d ".venv" ]]; then
    warn ".venv not found — creating virtual environment..."
    python3 -m venv .venv
    source .venv/bin/activate
    pip install -q -r requirements.txt 2>/dev/null || pip install -q fastapi uvicorn psycopg2-binary python-dotenv ollama
  else
    source .venv/bin/activate
  fi

  uvicorn main:app --port 8001 &
  AI_PID=$!
  echo "$AI_PID" >> "$PID_FILE"

  wait_for_http "http://localhost:8001/health" "AI Service"

  # ── 4. Java Spring Boot Backend ────────────────────────────────────────────
  header "=== [4/5] Spring Boot Backend (:8081) ==="
  cd "$PROJECT_ROOT/backend-java/demo"
  ./mvnw -q spring-boot:run &
  BACKEND_PID=$!
  echo "$BACKEND_PID" >> "$PID_FILE"

  wait_for_http "http://localhost:8081/api/history" "Spring Boot Backend"

  # ── 5. React Frontend ──────────────────────────────────────────────────────
  header "=== [5/5] React Frontend (:3000) ==="
  cd "$PROJECT_ROOT/frontend"

  if [[ ! -d "node_modules" ]]; then
    warn "node_modules not found — running npm install..."
    npm install --silent
  fi

  npm start &
  FRONTEND_PID=$!
  echo "$FRONTEND_PID" >> "$PID_FILE"

  # React takes ~10s to compile
  sleep 12

  # ── Summary ────────────────────────────────────────────────────────────────
  echo ""
  echo -e "${BOLD}╔══════════════════════════════════════════╗${RESET}"
  echo -e "${BOLD}║          ✅  All Services Running!       ║${RESET}"
  echo -e "${BOLD}╚══════════════════════════════════════════╝${RESET}"
  echo ""
  echo -e "  ${GREEN}Frontend${RESET}    →  http://localhost:3000"
  echo -e "  ${GREEN}Backend API${RESET} →  http://localhost:8081/api/history"
  echo -e "  ${GREEN}AI Service${RESET}  →  http://localhost:8001/health"
  echo -e "  ${GREEN}PostgreSQL${RESET}  →  localhost:5432  (nl2sql_db)"
  echo ""
  echo -e "  ${CYAN}Sample queries to try:${RESET}"
  echo -e "    • top 5 customers by delivered order spend"
  echo -e "    • show orders by status"
  echo -e "    • show total revenue by product"
  echo -e "    • show 3 latest orders"
  echo ""
  echo -e "  ${YELLOW}Press Ctrl+C to stop all services.${RESET}"
  echo ""

  # ── Cleanup on exit ────────────────────────────────────────────────────────
  cleanup() {
    echo ""
    header "=== Shutting down ==="
    [[ -n "${FRONTEND_PID:-}" ]] && kill "$FRONTEND_PID" 2>/dev/null && info "React stopped"
    [[ -n "${BACKEND_PID:-}"  ]] && kill "$BACKEND_PID"  2>/dev/null && info "Spring Boot stopped"
    [[ -n "${AI_PID:-}"       ]] && kill "$AI_PID"       2>/dev/null && info "AI service stopped"
    [[ -n "${OLLAMA_PID:-}"   ]] && kill "$OLLAMA_PID"   2>/dev/null && info "Ollama stopped"
    docker compose -f "$PROJECT_ROOT/docker-compose.yml" stop 2>/dev/null && info "PostgreSQL stopped"
    rm -f "$PID_FILE"
    success "Done. Goodbye!"
  }

  trap cleanup INT TERM
  wait
}

# ── Entry point ───────────────────────────────────────────────────────────────
case "${1:-}" in
  --stop)   cmd_stop   ;;
  --status) cmd_status ;;
  *)        cmd_start  ;;
esac
