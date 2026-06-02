#!/usr/bin/env bash
# =============================================================================
# cleanup.sh — Day 19: Final Project Cleanup
#
# Removes dev artifacts, caches, compiled files, and temp files.
# Safe to run — never deletes source code or config.
#
# Usage:
#   bash cleanup.sh           — preview what will be removed (dry run)
#   bash cleanup.sh --confirm — actually remove the files
# =============================================================================

set -euo pipefail

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
CYAN='\033[0;36m'
BOLD='\033[1m'
RESET='\033[0m'

DRY_RUN=true
[[ "${1:-}" == "--confirm" ]] && DRY_RUN=false

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

removed=0
skipped=0

maybe_remove() {
  local path="$1"
  local reason="${2:-}"
  if [[ -e "$path" ]]; then
    if $DRY_RUN; then
      echo -e "  ${YELLOW}[DRY RUN]${RESET} Would remove: $path  ${CYAN}($reason)${RESET}"
    else
      rm -rf "$path"
      echo -e "  ${RED}[REMOVED]${RESET} $path  ${CYAN}($reason)${RESET}"
    fi
    removed=$((removed+1))
  else
    skipped=$((skipped+1))
  fi
}

echo ""
echo -e "${BOLD}╔══════════════════════════════════════════╗${RESET}"
echo -e "${BOLD}║     NL2SQL Agent — Final Cleanup         ║${RESET}"
echo -e "${BOLD}║     Day 19                               ║${RESET}"
echo -e "${BOLD}╚══════════════════════════════════════════╝${RESET}"

$DRY_RUN && echo -e "\n${YELLOW}DRY RUN mode — nothing will be deleted.${RESET}"
$DRY_RUN && echo -e "${YELLOW}Run with --confirm to actually clean up.${RESET}\n"

# ── macOS junk ────────────────────────────────────────────────────────────────
echo -e "${BOLD}macOS artefacts:${RESET}"
find "$PROJECT_ROOT" -name ".DS_Store" | while read -r f; do maybe_remove "$f" ".DS_Store"; done

# ── Python ────────────────────────────────────────────────────────────────────
echo -e "\n${BOLD}Python cache:${RESET}"
find "$PROJECT_ROOT" -type d -name "__pycache__" | while read -r d; do maybe_remove "$d" "Python bytecode cache"; done
find "$PROJECT_ROOT" -name "*.pyc" | while read -r f; do maybe_remove "$f" "compiled Python"; done
find "$PROJECT_ROOT" -name "*.pyo" | while read -r f; do maybe_remove "$f" "compiled Python"; done
maybe_remove "$PROJECT_ROOT/ai-service-python/.pytest_cache"     "pytest cache"

# ── Java / Maven ──────────────────────────────────────────────────────────────
echo -e "\n${BOLD}Java/Maven build outputs:${RESET}"
maybe_remove "$PROJECT_ROOT/backend-java/demo/target"            "Maven build output"
maybe_remove "$PROJECT_ROOT/backend-java/demo/.mvn/wrapper/maven-wrapper.jar.tmp" "temp Maven file"

# ── React / Node ──────────────────────────────────────────────────────────────
echo -e "\n${BOLD}React build cache:${RESET}"
maybe_remove "$PROJECT_ROOT/frontend/build"                       "React production build"
maybe_remove "$PROJECT_ROOT/frontend/.cache"                      "Webpack cache"
maybe_remove "$PROJECT_ROOT/frontend/node_modules/.cache"         "CRA cache"

# ── Demo PID file ─────────────────────────────────────────────────────────────
echo -e "\n${BOLD}Demo artefacts:${RESET}"
maybe_remove "$PROJECT_ROOT/.demo_pids"                           "demo PID file"

# ── Log files ─────────────────────────────────────────────────────────────────
echo -e "\n${BOLD}Log files:${RESET}"
find "$PROJECT_ROOT" -name "*.log" -not -path "*/.venv/*" -not -path "*/node_modules/*" | \
  while read -r f; do maybe_remove "$f" "log file"; done

# ── IDE artefacts ─────────────────────────────────────────────────────────────
echo -e "\n${BOLD}IDE artefacts:${RESET}"
maybe_remove "$PROJECT_ROOT/.idea"                                ".idea (IntelliJ project dir)"

# ── Summary ───────────────────────────────────────────────────────────────────
echo ""
echo -e "${BOLD}═══════════════════════════════════════════${RESET}"
if $DRY_RUN; then
  echo -e "  Would remove ${RED}$removed${RESET} items (run with --confirm to apply)"
else
  echo -e "  ${GREEN}Removed $removed items.${RESET} ($skipped not present, skipped)"
  echo -e "\n  ${GREEN}${BOLD}✅ Cleanup complete!${RESET}"
fi
echo -e "${BOLD}═══════════════════════════════════════════${RESET}"
echo ""

# ── What was intentionally kept ───────────────────────────────────────────────
if ! $DRY_RUN; then
  echo -e "${CYAN}Kept (intentionally):${RESET}"
  echo "  • frontend/node_modules/   (dependency tree)"
  echo "  • ai-service-python/.venv/ (Python virtual env)"
  echo "  • ai-service-python/eval_results.csv (evaluation results)"
  echo "  • All source code, configs, SQL schemas"
  echo ""
fi
