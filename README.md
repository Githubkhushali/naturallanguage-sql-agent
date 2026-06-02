# NL2SQL Agent

A natural language to SQL agent using **Ollama (LLaMA3)**, **PostgreSQL**, **Spring Boot**, and **React**.

All inference runs **locally** — no OpenAI key, no cloud calls.

---

## Architecture

```
  User (Browser :3000)
       │
       │  POST /api/query  { "question": "..." }
       ▼
  Spring Boot (:8081)          ← orchestration, SQL safety, history
       │                │
       │ POST /nl-to-sql │ JDBC execute SELECT
       ▼                ▼
  FastAPI (:8001)    PostgreSQL (:5432)
       │                ↑
       │ schema fetch   │
       └────────────────┘
       │
       │ ollama.chat()
       ▼
  Ollama llama3 (local LLM)
```

Full diagram: [ARCHITECTURE.md](ARCHITECTURE.md)

---

## Prerequisites

| Tool    | Version   |
|---------|-----------|
| Java    | 21+       |
| Node.js | 18+       |
| Python  | 3.10+     |
| Docker  | any recent |
| Ollama  | any recent |

---

## Quick Start (One Command)

```bash
# From the project root:
bash demo.sh
```

This will start PostgreSQL (Docker), Ollama, the AI service, Spring Boot, and React — in order, with health checks.

```bash
bash demo.sh --status    # check all services
bash demo.sh --stop      # stop all background services
```

---

## Manual Setup

### 1. Start PostgreSQL

```bash
docker compose up -d
```

### 2. Start Ollama

```bash
ollama pull llama3
ollama serve
```

### 3. Start AI Service (Python)

```bash
cd ai-service-python
source .venv/bin/activate
uvicorn main:app --reload --port 8001
```

### 4. Start Backend (Java)

```bash
cd backend-java/demo
./mvnw spring-boot:run
```

### 5. Start Frontend (React)

```bash
cd frontend
npm start
```

Open: `http://localhost:3000`

---

## API Reference

### POST /api/query

```json
{ "question": "top 5 customers by spend" }
```

Response:
```json
{
  "sql": "SELECT ...",
  "notes": "...",
  "durationMs": 1234,
  "rowCount": 5,
  "rows": [...]
}
```

### GET /api/history

Returns last 20 queries from the `query_history` table.

---

## Port Map

| Service        | Port  |
|----------------|-------|
| React          | 3000  |
| Spring Boot    | 8081  |
| FastAPI        | 8001  |
| PostgreSQL     | 5432  |
| Ollama         | 11434 |

---

## Testing

Run the full integration test suite (all services must be running):

```bash
bash test_all.sh
```

Tests cover:
- Health checks on all services
- AI service `/nl-to-sql` endpoint
- Backend `/api/query` and `/api/history`
- SQL safety validation (no DDL/DML)
- 4 end-to-end sample queries
- PostgreSQL schema verification

---

## Evaluation

```bash
cd ai-service-python
source .venv/bin/activate
python run_eval.py
```

Results saved to `ai-service-python/eval_results.csv`.

---

## Cleanup

```bash
bash cleanup.sh           # dry run — shows what would be removed
bash cleanup.sh --confirm # actually removes build artifacts and caches
```

---

## Environment Variables

### `ai-service-python/.env`
```env
OLLAMA_MODEL=llama3
```

### Root `.env`
```env
DB_HOST=127.0.0.1
DB_PORT=5432
DB_NAME=nl2sql_db
DB_USER=nl2sql_user
DB_PASS=nl2sql_pass
```

---

## Features

- Natural language → SQL via local LLM (Ollama + LLaMA3)
- Live PostgreSQL schema injection into prompts
- Multi-layer SQL safety validation
- Query history logging with timestamps and error tracking
- CSV download of query results
- Friendly error messages with fix hints
- Evaluation benchmarking via `run_eval.py`
- One-command demo startup with health checks

---

## Tech Stack

| Layer     | Technology              |
|-----------|-------------------------|
| Frontend  | React 18                |
| Backend   | Spring Boot 3, Java 21  |
| AI Service| FastAPI, Python 3.10    |
| LLM       | Ollama + LLaMA3 (local) |
| Database  | PostgreSQL 16           |
| Container | Docker + Compose        |
