import { useEffect, useMemo, useState } from "react";
import "./App.css";
import CsvExportModal from "./CsvExportModal";


const API_BASE = "http://127.0.0.1:8081/api";

const SAMPLE_QUESTIONS = [
  "top 5 customers by delivered order spend",
  "show orders by status",
  "show total revenue by product",
  "show 3 latest orders",
];

const SERVICE_HINTS = {
  backend: {
    title: "Backend is not reachable",
    message: "Spring Boot on port 8081 may be stopped.",
    fix: "cd backend-java/demo && ./mvnw spring-boot:run",
  },
  ai: {
    title: "AI service failed",
    message: "FastAPI on port 8001, Ollama, or PostgreSQL may be stopped.",
    fix: "cd ai-service-python && source .venv/bin/activate && uvicorn main:app --reload --port 8001",
  },
  request: {
    title: "Request failed",
    message: "The backend rejected or could not complete the request.",
    fix: "Check the Spring Boot terminal for the exact error.",
  },
};

function friendlyError(error, status) {
  if (error instanceof TypeError && error.message === "Failed to fetch") {
    return SERVICE_HINTS.backend;
  }

  if (status >= 500) {
    return SERVICE_HINTS.ai;
  }

  return {
    ...SERVICE_HINTS.request,
    message: error.message || SERVICE_HINTS.request.message,
  };
}

function App() {
  const [question, setQuestion] = useState("");
  const [loading, setLoading] = useState(false);
  const [historyLoading, setHistoryLoading] = useState(false);
  const [result, setResult] = useState(null);
  const [history, setHistory] = useState([]);
  const [error, setError] = useState(null);
  const [showColumnPicker, setShowColumnPicker] = useState(false);
  const [darkMode, setDarkMode] = useState(
    () => localStorage.getItem("nl2sql-theme") === "dark"
  );

  useEffect(() => {
    document.body.classList.toggle("dark", darkMode);
    localStorage.setItem("nl2sql-theme", darkMode ? "dark" : "light");
  }, [darkMode]);

  const columns = useMemo(() => {
    if (!result?.rows?.length) {
      return [];
    }
    return Object.keys(result.rows[0]);
  }, [result]);


const askAgent = async () => {
  setLoading(true);
  setError(null);
  setResult(null);

  try {
    const res = await fetch(`${API_BASE}/query`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ question }),
    });

    if (!res.ok) {
      const text = await res.text();
      throw Object.assign(new Error(text || "Request failed"), { status: res.status });
    }

    const data = await res.json();
    setResult(data);
  } catch (e) {
    setError(friendlyError(e, e.status));
  } finally {
    setLoading(false);
  }
};

const loadHistory = async () => {
  setHistoryLoading(true);
  setError(null);

  try {
    const res = await fetch(`${API_BASE}/history`);

    if (!res.ok) {
      const text = await res.text();
      throw Object.assign(new Error(text || "History request failed"), { status: res.status });
    }

    const data = await res.json();
    setHistory(data);
  } catch (e) {
    setError(friendlyError(e, e.status));
  } finally {
    setHistoryLoading(false);
  }
};

return (
  <main className="shell">
    <div className="theme-toggle-wrap">
      <button
        className="theme-toggle"
        onClick={() => setDarkMode((prev) => !prev)}
        title={darkMode ? "Switch to light mode" : "Switch to dark mode"}
      >
        {darkMode ? "☀️ Light" : "🌙 Dark"}
      </button>
    </div>
    <section className="panel query-panel">
      <div className="eyebrow">Local Ollama + PostgreSQL</div>
      <h1>NL → SQL Agent</h1>

      <textarea
        rows={4}
        value={question}
        onChange={(e) => setQuestion(e.target.value)}
        placeholder="Ask: top customers by total spent"
      />

      <div className="sample-row">
        {SAMPLE_QUESTIONS.map((sample) => (
          <button
            className="sample-button"
            key={sample}
            onClick={() => setQuestion(sample)}
            type="button"
          >
            {sample}
          </button>
        ))}
      </div>

      <div className="actions">
        <button onClick={askAgent} disabled={loading || !question.trim()}>
          {loading ? "Running..." : "Run Query"}
        </button>

        <button onClick={loadHistory} disabled={historyLoading}>
          {historyLoading ? "Loading..." : "Load History"}
        </button>
      </div>

      {error && (
        <div className="error-box">
          <strong>{error.title}</strong>
          <p>{error.message}</p>
          <code>{error.fix}</code>
        </div>
      )}
    </section>

    {result && (
      <section className="panel">
        <div className="section-head">
          <h2>Generated SQL</h2>
          <div style={{ display: "flex", gap: "12px", alignItems: "center" }}>
            <span>{result.rowCount} rows | {result.durationMs} ms</span>
            {columns.length > 0 && (
              <button
                className="csv-btn"
                onClick={() => setShowColumnPicker(true)}
                type="button"
              >
                ⬇ Download CSV
              </button>
            )}
          </div>
        </div>

        <pre className="sql-block">{result.sql}</pre>

        <h2>Notes</h2>
        <p className="notes">{result.notes}</p>

        <h2>Results</h2>
        {columns.length > 0 ? (
          <div className="table-wrap">
            <table>
              <thead>
                <tr>
                  {columns.map((column) => (
                    <th key={column}>{column}</th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {result.rows.map((row, index) => (
                  <tr key={index}>
                    {columns.map((column) => (
                      <td key={column}>{row[column] ?? ""}</td>
                    ))}
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        ) : (
          <p className="empty-state">No rows returned.</p>
        )}
      </section>
    )}

    {/* Advanced CSV Export Modal */}
    {showColumnPicker && (
      <CsvExportModal
        columns={columns}
        rows={result.rows}
        onClose={() => setShowColumnPicker(false)}
      />
    )}

    {history.length > 0 && (
      <section className="panel">
        <div className="section-head">
          <h2>Recent Queries</h2>
          <span>Last {history.length}</span>
        </div>

        <div className="history-list">
          {history.map((item) => (
            <article className="history-item" key={item.id}>
              <div>
                <strong>{item.question}</strong>
                <p>
                  {item.status} | Rows: {item.row_count} | {item.created_at}
                </p>
              </div>
              <pre>{item.sql_text}</pre>
              {item.error_message && (
                <p className="history-error">{item.error_message}</p>
              )}
            </article>
          ))}
        </div>
      </section>
    )}
  </main>
);
}

export default App;
