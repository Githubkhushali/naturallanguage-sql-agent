# NL2SQL Agent

A natural language to SQL agent using **Ollama (LLaMA3)**, **PostgreSQL**, **Spring Boot**, and **React**.

---

## Architecture

```mermaid
graph TD
    A[👤 User - React :3000] -->|POST /api/query| B[Spring Boot :8081]
    B -->|POST /nl-to-sql| C[FastAPI AI Service :8001]
    C -->|ollama.chat| D[Ollama llama3]
    C -->|psycopg2 schema fetch| E[(PostgreSQL :5432)]
    B -->|JdbcTemplate execute| E
    B -->|INSERT query_history| E
    A -->|GET /api/history| B
```

---

## Prerequisites

| Tool | Version |
|---|---|
| Java | 21+ |
| Node.js | 18+ |
| Python | 3.10+ |
| Docker | any recent |
| Ollama | any recent |

---

## Setup

### 1. Start PostgreSQL

```bash
docker compose up -d
```

---

### 2. Start Ollama

```bash
ollama run llama3
```

---

### 3. Start AI Service (Python)

```bash
cd ai-service-python
source .venv/bin/activate
uvicorn main:app --reload --port 8001
```

---

### 4. Start Backend (Java)

```bash
cd backend-java/demo
./mvnw spring-boot:run
```

---

### 5. Start Frontend (React)

```bash
cd frontend
npm start
```

Open:

```text
http://localhost:3000
```

---

## API Reference

### POST /api/query

Request:

```json
{
  "question": "top 5 customers by spend"
}
```

Response:

```json
{
  "sql": "...",
  "notes": "...",
  "durationMs": 123,
  "rowCount": 5,
  "rows": []
}
```

---

### GET /api/history

Returns last 20 queries from database.

---

## Environment Variables

### ai-service-python/.env

```env
OLLAMA_MODEL=llama3
```

---

### Root .env

```env
DB_HOST=127.0.0.1
DB_PORT=5432
DB_NAME=nl2sql_db
DB_USER=nl2sql_user
DB_PASS=nl2sql_pass
```

---

## Running Evaluations

```bash
cd ai-service-python
source .venv/bin/activate
python run_eval.py
```

Results saved to:

```text
eval_results.csv
```

---

## Features

- Natural language to SQL conversion
- Local LLM inference using Ollama
- PostgreSQL execution
- SQL safety validation
- Query history logging
- React frontend
- Evaluation benchmarking

---

## Tech Stack

- React
- Spring Boot
- FastAPI
- PostgreSQL
- Ollama
- Llama3
- Docker