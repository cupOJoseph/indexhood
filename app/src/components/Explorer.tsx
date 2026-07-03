import { useState } from "react";
import type { IndexInfo } from "../lib/types";
import { fmtUsd, Perf, WeightBar } from "./bits";

export function Explorer({ indexes, onOpen }: { indexes: IndexInfo[]; onOpen: (ix: IndexInfo) => void }) {
  const [q, setQ] = useState("");
  const filtered = indexes.filter(
    (ix) =>
      ix.name.toLowerCase().includes(q.toLowerCase()) ||
      ix.symbol.toLowerCase().includes(q.toLowerCase()) ||
      ix.holdings.some((h) => h.symbol.toLowerCase().includes(q.toLowerCase())),
  );

  return (
    <>
      <div className="card" style={{ display: "flex", gap: 14, alignItems: "center", flexWrap: "wrap" }}>
        <h2>Explorer</h2>
        <span className="muted">every index token, inside out</span>
        <span style={{ flex: 1 }} />
        <div style={{ width: 260 }}>
          <input type="text" placeholder="Search name, symbol, or asset…" value={q} onChange={(e) => setQ(e.target.value)} />
        </div>
      </div>

      {filtered.map((ix) => (
        <div key={ix.address} className="card">
          <div style={{ display: "flex", alignItems: "baseline", gap: 12, flexWrap: "wrap", marginBottom: 12 }}>
            <h3 style={{ fontSize: 20 }}>{ix.name}</h3>
            <span className="pill">${ix.symbol}</span>
            <span className="mono muted" style={{ fontSize: 13 }}>
              NAV {fmtUsd(ix.navUsd)}
            </span>
            <Perf v={ix.perfSinceInceptionPct} />
            <span style={{ flex: 1 }} />
            <button className="btn" style={{ padding: "6px 14px", fontSize: 13.5 }} onClick={() => onOpen(ix)}>
              Details →
            </button>
          </div>
          <WeightBar holdings={ix.holdings} />
        </div>
      ))}
      {filtered.length === 0 && (
        <div className="card muted" style={{ textAlign: "center" }}>
          No indexes match “{q}”.
        </div>
      )}
    </>
  );
}
