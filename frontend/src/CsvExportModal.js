import { useState, useMemo } from "react";

// ─────────────────────────────────────────────────────────────
// CsvExportModal
// Props:
//   columns  — string[]           all column names from query result
//   rows     — object[]           all rows from query result
//   onClose  — () => void         called when modal is dismissed
// ─────────────────────────────────────────────────────────────
export default function CsvExportModal({ columns, rows, onClose }) {

  // ── Column selection & ordering ──────────────────────────────
  // selectedCols keeps the ordered list of chosen column names
  const [selectedCols, setSelectedCols] = useState([...columns]);

  // ── Filter / sort / limit ────────────────────────────────────
  const [searchFilter, setSearchFilter] = useState("");
  const [sortCol, setSortCol]           = useState("");
  const [sortDir, setSortDir]           = useState("asc");
  const [rowLimit, setRowLimit]         = useState("");

  // ── Export options ───────────────────────────────────────────
  const [filename, setFilename]         = useState("nl2sql_export");
  const [showPreview, setShowPreview]   = useState(false);
  const [isExporting, setIsExporting]   = useState(false);

  // ── Derived: processed rows (filter → sort → limit) ─────────
  const processedRows = useMemo(() => {
    let result = [...rows];

    // 1. Search filter — check all columns for match
    if (searchFilter.trim()) {
      const q = searchFilter.trim().toLowerCase();
      result = result.filter((row) =>
        columns.some((col) =>
          String(row[col] ?? "").toLowerCase().includes(q)
        )
      );
    }

    // 2. Sort by selected column
    if (sortCol) {
      result = result.slice().sort((a, b) => {
        const va = a[sortCol] ?? "";
        const vb = b[sortCol] ?? "";
        const numA = Number(va);
        const numB = Number(vb);
        const isNumeric = !isNaN(numA) && !isNaN(numB);
        const cmp = isNumeric ? numA - numB : String(va).localeCompare(String(vb));
        return sortDir === "asc" ? cmp : -cmp;
      });
    }

    // 3. Apply row limit
    const limit = parseInt(rowLimit, 10);
    if (!isNaN(limit) && limit > 0) {
      result = result.slice(0, limit);
    }

    return result;
  }, [rows, columns, searchFilter, sortCol, sortDir, rowLimit]);

  // ── Column toggle ─────────────────────────────────────────────
  const toggleCol = (col) => {
    setSelectedCols((prev) =>
      prev.includes(col) ? prev.filter((c) => c !== col) : [...prev, col]
    );
  };

  // ── Move column up/down in order ─────────────────────────────
  const moveCol = (col, direction) => {
    setSelectedCols((prev) => {
      const idx = prev.indexOf(col);
      if (idx === -1) return prev;
      const next = [...prev];
      const swapIdx = direction === "up" ? idx - 1 : idx + 1;
      if (swapIdx < 0 || swapIdx >= next.length) return prev;
      [next[idx], next[swapIdx]] = [next[swapIdx], next[idx]];
      return next;
    });
  };

  // ── Select / Clear all ───────────────────────────────────────
  const selectAll = () => setSelectedCols([...columns]);
  const clearAll  = () => setSelectedCols([]);

  // ── CSV escape helper ─────────────────────────────────────────
  const escapeCell = (val) => {
    const str = String(val ?? "");
    return str.includes(",") || str.includes("\n") || str.includes('"')
      ? `"${str.replace(/"/g, '""')}"`
      : str;
  };

  // ── Generate & download CSV ───────────────────────────────────
  const handleExport = () => {
    if (selectedCols.length === 0) return;
    setIsExporting(true);

    // Use only selected columns in their ordered sequence
    const header = selectedCols.map(escapeCell).join(",");
    const rowLines = processedRows.map((row) =>
      selectedCols.map((col) => escapeCell(row[col])).join(",")
    );

    const csvContent = [header, ...rowLines].join("\n");
    const blob = new Blob([csvContent], { type: "text/csv;charset=utf-8;" });
    const url  = URL.createObjectURL(blob);

    const a = document.createElement("a");
    a.href     = url;
    a.download = `${filename || "nl2sql_export"}_${Date.now()}.csv`;
    a.click();
    URL.revokeObjectURL(url);

    setIsExporting(false);
    onClose(); // auto-close after successful export
  };

  // ── Ordered list of only the selected columns ─────────────────
  // (so preview and count reflect correct order)
  const previewCols = selectedCols;
  const previewRows = processedRows.slice(0, 5); // show max 5 rows in preview

  return (
    // Full-screen overlay
    <div className="modal-overlay" onClick={(e) => e.target === e.currentTarget && onClose()}>
      <div className="csv-modal">

        {/* ── Header ─────────────────────────────────────────── */}
        <div className="csv-modal-header">
          <h3>⬇ Export CSV</h3>
          <button className="csv-modal-close" onClick={onClose} title="Close">✕</button>
        </div>

        <div className="csv-modal-body">

          {/* ── Left Panel: Column Selection ─────────────────── */}
          <div className="csv-panel">
            <div className="csv-panel-title">
              Columns
              <span className="csv-badge">{selectedCols.length} / {columns.length}</span>
            </div>

            <div className="csv-col-actions">
              <button className="csv-link-btn" onClick={selectAll}>Select All</button>
              <span className="csv-divider">|</span>
              <button className="csv-link-btn" onClick={clearAll}>Clear All</button>
            </div>

            {/* Column checkboxes */}
            <div className="csv-col-list">
              {columns.map((col) => (
                <label key={col} className="csv-col-item">
                  <input
                    type="checkbox"
                    checked={selectedCols.includes(col)}
                    onChange={() => toggleCol(col)}
                  />
                  <span className="csv-col-name">{col}</span>
                </label>
              ))}
            </div>
          </div>

          {/* ── Right Panel: Order + Filters + Options ───────── */}
          <div className="csv-panel">

            {/* Column order */}
            <div className="csv-panel-title">Column Order</div>
            <div className="csv-order-list">
              {selectedCols.length === 0 ? (
                <p className="csv-empty">No columns selected.</p>
              ) : (
                selectedCols.map((col, idx) => (
                  <div key={col} className="csv-order-item">
                    <span className="csv-order-name">{col}</span>
                    <div className="csv-order-btns">
                      <button
                        disabled={idx === 0}
                        onClick={() => moveCol(col, "up")}
                        title="Move up"
                      >▲</button>
                      <button
                        disabled={idx === selectedCols.length - 1}
                        onClick={() => moveCol(col, "down")}
                        title="Move down"
                      >▼</button>
                    </div>
                  </div>
                ))
              )}
            </div>

            {/* Filter / Sort / Limit */}
            <div className="csv-panel-title" style={{ marginTop: "16px" }}>Filters</div>

            <div className="csv-filter-grid">
              <label className="csv-filter-label">
                Search rows
                <input
                  className="csv-input"
                  type="text"
                  placeholder="Filter any value..."
                  value={searchFilter}
                  onChange={(e) => setSearchFilter(e.target.value)}
                />
              </label>

              <label className="csv-filter-label">
                Sort by
                <select
                  className="csv-input"
                  value={sortCol}
                  onChange={(e) => setSortCol(e.target.value)}
                >
                  <option value="">— None —</option>
                  {columns.map((col) => (
                    <option key={col} value={col}>{col}</option>
                  ))}
                </select>
              </label>

              <label className="csv-filter-label">
                Sort direction
                <select
                  className="csv-input"
                  value={sortDir}
                  onChange={(e) => setSortDir(e.target.value)}
                  disabled={!sortCol}
                >
                  <option value="asc">Ascending ↑</option>
                  <option value="desc">Descending ↓</option>
                </select>
              </label>

              <label className="csv-filter-label">
                Row limit
                <input
                  className="csv-input"
                  type="number"
                  min={1}
                  placeholder={`All (${processedRows.length})`}
                  value={rowLimit}
                  onChange={(e) => setRowLimit(e.target.value)}
                />
              </label>
            </div>

            {/* Filename */}
            <div className="csv-panel-title" style={{ marginTop: "16px" }}>Filename</div>
            <div style={{ display: "flex", alignItems: "center", gap: "6px" }}>
              <input
                className="csv-input"
                type="text"
                value={filename}
                onChange={(e) => setFilename(e.target.value)}
                placeholder="nl2sql_export"
                style={{ flex: 1 }}
              />
              <span className="csv-ext">_timestamp.csv</span>
            </div>
          </div>
        </div>

        {/* ── Summary bar ──────────────────────────────────────── */}
        <div className="csv-summary">
          <span>
            <strong>{processedRows.length}</strong> rows ×{" "}
            <strong>{selectedCols.length}</strong> columns will be exported
            {searchFilter && ` (filtered from ${rows.length})`}
          </span>
          <button
            className="csv-preview-btn"
            onClick={() => setShowPreview((p) => !p)}
          >
            {showPreview ? "Hide Preview" : "Show Preview"}
          </button>
        </div>

        {/* ── Preview Table ─────────────────────────────────────── */}
        {showPreview && previewCols.length > 0 && (
          <div className="csv-preview-wrap">
            <div className="csv-preview-label">Preview (first 5 rows)</div>
            <div className="csv-preview-scroll">
              <table className="csv-preview-table">
                <thead>
                  <tr>
                    {previewCols.map((col) => (
                      <th key={col}>{col}</th>
                    ))}
                  </tr>
                </thead>
                <tbody>
                  {previewRows.map((row, i) => (
                    <tr key={i}>
                      {previewCols.map((col) => (
                        <td key={col}>{row[col] ?? ""}</td>
                      ))}
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        )}

        {/* ── Footer actions ────────────────────────────────────── */}
        <div className="csv-modal-footer">
          <button className="btn-cancel" onClick={onClose}>
            Cancel
          </button>
          <button
            className="btn-download"
            onClick={handleExport}
            disabled={selectedCols.length === 0 || processedRows.length === 0 || isExporting}
          >
            {isExporting
              ? "Generating..."
              : `⬇ Generate CSV (${processedRows.length} rows, ${selectedCols.length} cols)`}
          </button>
        </div>

      </div>
    </div>
  );
}
