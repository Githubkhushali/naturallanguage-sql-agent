#!/usr/bin/env bash

# demo.sh — Start all NL2SQL Agent services

set -e

PROJECT_ROOT="$(cd "$(dirname "$0")" && pwd)"

echo "=== NL2SQL Agent Demo Startup ==="

# 1. PostgreSQL
echo "[1/4] Starting PostgreSQL..."
docker compose -f "$PROJECT_ROOT/docker-compose.yml" up -d

sleep 3

# 2. Ollama
echo "[2/4] Starting Ollama llama3..."
ollama run llama3 &

OLLAMA_PID=$!

sleep 5

# 3. AI Service
echo "[3/4] Starting Python AI Service on :8001..."

cd "$PROJECT_ROOT/ai-service-python"

source .venv/bin/activate

uvicorn main:app --port 8001 &

AI_PID=$!

sleep 3

# 4. Java Backend
echo "[4/4] Starting Spring Boot Backend on :8081..."

cd "$PROJECT_ROOT/backend-java/demo"

./mvnw spring-boot:run &

BACKEND_PID=$!

sleep 10

echo ""
echo "✅ All services started!"
echo "Frontend: cd frontend && npm start"
echo "Backend:  http://localhost:8081"
echo "AI:       http://localhost:8001/health"

echo ""
echo "Press Ctrl+C to stop all background services."

trap "kill $OLLAMA_PID $AI_PID $BACKEND_PID 2>/dev/null; echo 'Stopped.'" INT TERM

wait