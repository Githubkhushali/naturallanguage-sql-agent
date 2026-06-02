# NL2SQL Agent — Architecture

> **Day 18 Deliverable**: Full system architecture diagram and data flow documentation.

---

## System Overview

The NL2SQL Agent converts plain English questions into executable PostgreSQL queries using a local LLM, a Python AI microservice, a Java orchestration layer, and a React frontend.

```
┌─────────────────────────────────────────────────────────────────────────────────┐
│                             NL2SQL Agent — System Architecture                  │
└─────────────────────────────────────────────────────────────────────────────────┘

  ┌───────────────────┐
  │   👤  User        │
  │   Browser         │
  │   localhost:3000  │
  └────────┬──────────┘
           │  POST /api/query  { "question": "top 5 customers by spend" }
           │  GET  /api/history
           ▼
  ┌───────────────────────────────────────────────────────────┐
  │              React Frontend  (localhost:3000)             │
  │                                                           │
  │  • Textarea for natural language input                    │
  │  • Sample question chips                                  │
  │  • Generated SQL display (pre block)                      │
  │  • Results table with CSV download                        │
  │  • Query history panel                                    │
  │  • Friendly error hints (service-specific)                │
  └────────────────────────────┬──────────────────────────────┘
                               │  HTTP REST
                               ▼
  ┌───────────────────────────────────────────────────────────┐
  │            Spring Boot Backend  (localhost:8081)          │
  │                                                           │
  │  AgentQueryController                                     │
  │    POST /api/query  →  QueryService.runQuestion()         │
  │    GET  /api/history →  QueryService.getHistory()         │
  │                                                           │
  │  QueryService                                             │
  │    1. Call AI service  →  get SQL + notes                 │
  │    2. SqlSafetyValidator  →  block non-SELECT             │
  │    3. applyRequestedLimit()  →  honour "top N" in text    │
  │    4. JdbcTemplate.queryForList()  →  execute SQL         │
  │    5. logSuccess() / logFailure()  →  query_history table │
  └──────┬─────────────────────────────────┬──────────────────┘
         │  POST /nl-to-sql                │  JdbcTemplate (JDBC)
         │  { "question": "..." }          │  Execute SELECT
         ▼                                 ▼
  ┌──────────────────────────────┐   ┌─────────────────────────────┐
  │  FastAPI AI Service          │   │  PostgreSQL  (localhost:5432)│
  │  (localhost:8001)            │   │                             │
  │                              │   │  Tables:                    │
  │  1. load_schema_text()       │   │    customers                │
  │     → fetch live schema      │◄──┤    products                 │
  │       from information_schema│   │    orders                   │
  │                              │   │    order_items              │
  │  2. Build system prompt +    │   │    payments                 │
  │     user prompt with schema  │   │    query_history            │
  │                              │   │                             │
  │  3. ollama.chat(llama3)      │   │  Seeded with:               │
  │     → generate SQL + notes   │   │    demo customers, orders,  │
  │                              │   │    products & payments      │
  │  4. parse_json_response()    │   └─────────────────────────────┘
  │  5. Safety: must start SELECT│
  │  6. Return { sql, notes }    │
  └──────────────┬───────────────┘
                 │  ollama.chat()  (local IPC)
                 ▼
  ┌───────────────────────────────┐
  │  Ollama  (llama3)             │
  │  Local LLM inference          │
  │  temperature=0.1, format=json │
  └───────────────────────────────┘
```

---

## Data Flow — Single Query

```
User types:  "top 5 customers by delivered order spend"

Step 1  React          POST /api/query  →  Spring Boot
Step 2  Spring Boot    POST /nl-to-sql  →  FastAPI
Step 3  FastAPI        SELECT schema    →  PostgreSQL  (information_schema)
Step 4  FastAPI        ollama.chat()    →  LLaMA3      (local)
Step 5  LLaMA3         returns JSON     →  FastAPI     { sql, notes }
Step 6  FastAPI        returns          →  Spring Boot { sql, notes }
Step 7  Spring Boot    validates SQL    (SqlSafetyValidator)
Step 8  Spring Boot    applies limit    (applyRequestedLimit → LIMIT 5)
Step 9  Spring Boot    executes SQL     →  PostgreSQL
Step 10 Spring Boot    logs to DB       →  query_history INSERT
Step 11 Spring Boot    returns          →  React       { sql, notes, rows, rowCount, durationMs }
Step 12 React          renders table    →  User
```

---

## Database Schema

```
customers          products
──────────         ──────────
customer_id  PK    product_id  PK
full_name          product_name
email              category
city               price
created_at
     │                   │
     │                   │
     ▼                   ▼
  orders          order_items
  ──────          ───────────
  order_id  PK    order_item_id  PK
  customer_id FK  order_id  FK
  order_date      product_id FK
  status          quantity
     │             unit_price
     │
     ▼
  payments
  ────────
  payment_id  PK
  order_id  FK
  payment_date
  amount
  payment_method

  query_history  (audit log)
  ─────────────
  id
  question
  sql_text
  notes
  row_count
  status          (SUCCESS / FAILED)
  error_message
  created_at
```

---

## Port Map

| Service          | Technology         | Port  |
|------------------|--------------------|-------|
| React Frontend   | Create React App   | 3000  |
| Spring Boot API  | Java 21 + Maven    | 8081  |
| FastAPI AI Svc   | Python 3.10+       | 8001  |
| PostgreSQL       | Docker (pg:16)     | 5432  |
| Ollama (LLaMA3)  | Local binary       | 11434 |

---

## Safety Layers

| Layer              | What it blocks                                      |
|--------------------|-----------------------------------------------------|
| AI System Prompt   | Instructs model: SELECT only, no DDL/DML            |
| FastAPI validation | Rejects if SQL doesn't start with SELECT            |
| SqlSafetyValidator | Java regex: blocks INSERT/UPDATE/DELETE/DROP etc.   |
| JdbcTemplate       | `setMaxRows(100)` — hard cap on returned rows       |
| LIMIT enforcement  | applyRequestedLimit() caps user-requested N at 100  |

---

## Tech Stack

| Component  | Technology          |
|------------|---------------------|
| Frontend   | React 18            |
| Backend    | Spring Boot 3, Java 21 |
| AI Service | FastAPI, Python 3.10 |
| LLM        | Ollama + LLaMA3 (local) |
| Database   | PostgreSQL 16       |
| Container  | Docker + Docker Compose |
| Build      | Maven (mvnw)        |
