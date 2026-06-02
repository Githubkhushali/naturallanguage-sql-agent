import json
import os
from pathlib import Path

import ollama
import psycopg2
from dotenv import load_dotenv
from fastapi import FastAPI, HTTPException
from psycopg2.extras import RealDictCursor
from pydantic import BaseModel


# Load environment variables
load_dotenv(Path(__file__).resolve().parent / ".env")

# FastAPI app
app = FastAPI()
OLLAMA_MODEL = os.getenv("OLLAMA_MODEL", "llama3")


# Request model
class QueryRequest(BaseModel):
    question: str


# Response model
class SqlResponse(BaseModel):
    sql: str
    notes: str


# Database configuration
DB_CONFIG = {
    "host": "127.0.0.1",
    "port": 5432,
    "dbname": "nl2sql_db",
    "user": "nl2sql_user",
    "password": "nl2sql_pass",
}


# System prompt
SYSTEM_PROMPT = """
You are an NL-to-SQL assistant for PostgreSQL.

Rules:
1. Return ONLY valid JSON.
2. Use exactly these keys:
   - sql
   - notes
3. SQL must contain ONLY one SELECT query.
4. Never generate INSERT, UPDATE, DELETE, DROP, ALTER, TRUNCATE, CREATE, GRANT, or REVOKE.
5. Use only tables and columns from the provided schema.
6. Add LIMIT 100 unless the user asks for a smaller specific limit.
7. If the question is ambiguous, choose the safest common interpretation and explain it in notes.
8. Do NOT end SQL with semicolon.
9. For spending or revenue, calculate SUM(order_items.quantity * order_items.unit_price).
10. orders has no unit_price column. Use order_items.unit_price.
11. Valid order status values include DELIVERED, PENDING, and CANCELLED.
"""


# Load database schema dynamically
def load_schema_text() -> str:
    query = """
    SELECT table_name, column_name, data_type
    FROM information_schema.columns
    WHERE table_schema = 'public'
    ORDER BY table_name, ordinal_position;
    """

    with psycopg2.connect(**DB_CONFIG) as conn:
        with conn.cursor(cursor_factory=RealDictCursor) as cur:
            cur.execute(query)
            rows = cur.fetchall()

    grouped = {}

    for row in rows:
        table = row["table_name"]
        column = f"{row['column_name']} {row['data_type']}"

        if table not in grouped:
            grouped[table] = []

        grouped[table].append(column)

    schema_lines = []

    for table, cols in grouped.items():
        schema_lines.append(f"{table}({', '.join(cols)})")

    return "\n".join(schema_lines)


# Parse model JSON safely
def parse_json_response(text: str) -> dict:
    cleaned = text.strip()

    if cleaned.startswith("```"):
        cleaned = (
            cleaned.replace("```json", "")
            .replace("```", "")
            .strip()
        )

    return json.loads(cleaned)


# Health endpoint
@app.get("/health")
def health():
    return {
        "status": "ok",
        "service": "ai-service"
    }


# Main NL to SQL endpoint
@app.post("/nl-to-sql", response_model=SqlResponse)
def nl_to_sql(req: QueryRequest):

    question = req.question.strip()

    if not question:
        raise HTTPException(
            status_code=400,
            detail="Question cannot be empty."
        )

    # Load schema
    schema_text = load_schema_text()

    # Build user prompt
    user_prompt = f"""
Database schema:
{schema_text}

Important relationships:
customers.customer_id = orders.customer_id
orders.order_id = order_items.order_id
products.product_id = order_items.product_id
orders.order_id = payments.order_id

Example for delivered customer spend:
SELECT c.customer_id, c.full_name, SUM(oi.quantity * oi.unit_price) AS total_spend
FROM customers c
JOIN orders o ON c.customer_id = o.customer_id
JOIN order_items oi ON o.order_id = oi.order_id
WHERE o.status = 'DELIVERED'
GROUP BY c.customer_id, c.full_name
ORDER BY total_spend DESC
LIMIT 5

User question:
{question}

Return JSON exactly like this:
{{"sql":"SELECT ...","notes":"short explanation"}}
"""

    try:
        # Call Ollama
        response = ollama.chat(
            model=OLLAMA_MODEL,
            messages=[
                {
                    "role": "system",
                    "content": SYSTEM_PROMPT,
                },
                {
                    "role": "user",
                    "content": user_prompt,
                },
            ],
            format="json",
            options={
                "temperature": 0.1,
            },
        )

        # Extract content
        content = response["message"]["content"]

        # Parse JSON
        data = parse_json_response(content)

    except json.JSONDecodeError as exc:
        raise HTTPException(
            status_code=500,
            detail="Model returned invalid JSON."
        ) from exc

    except Exception as exc:
        raise HTTPException(
            status_code=500,
            detail=f"LLM error: {exc}"
        ) from exc

    # Extract SQL + notes
    sql = str(data.get("sql", "")).strip()
    sql = sql.rstrip(";")
    notes = str(data.get("notes", "")).strip()

    # Safety check
    if not sql.lower().startswith("select"):
        raise HTTPException(
            status_code=422,
            detail="Model returned non-SELECT SQL."
        )

    # Return response
    return SqlResponse(
        sql=sql,
        notes=notes or "Generated SQL from the user question."
    )
