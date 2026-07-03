import { useState } from "react";
import type { IndexInfo } from "../lib/types";
import { fmtUsd, Perf, Sparkline } from "./bits";

type SortKey = "perf" | "perf30" | "tvl";

export function Leaderboard({ indexes, onOpen }: { indexes: IndexInfo[]; onOpen: (ix: IndexInfo) => void }) {
  const [sort, setSort] = useState<SortKey>("perf");

  const sorted = [...indexes].sort((a, b) => {
    if (sort === "tvl") return b.totalNavUsd - a.totalNavUsd;
    if (sort === "perf30") return (b.perf30dPct ?? -1e9) - (a.perf30dPct ?? -1e9);
    return (b.perfSinceInceptionPct ?? -1e9) - (a.perfSinceInceptionPct ?? -1e9);
  });

  return (
    <div className="card">
      <div style={{ display: "flex", alignItems: "center", gap: 12, flexWrap: "wrap", marginBottom: 14 }}>
        <h2>Leaderboard</h2>
        <span className="pill green">{indexes.length} live indexes</span>
        <span style={{ flex: 1 }} />
        <span className="muted" style={{ fontSize: 13 }}>Sort by</span>
        {(
          [
            ["perf", "All-time"],
            ["perf30", "30 days"],
            ["tvl", "TVL"],
          ] as [SortKey, string][]
        ).map(([k, label]) => (
          <button key={k} className={`tab ${sort === k ? "active" : ""}`} style={{ padding: "5px 12px", fontSize: 13 }} onClick={() => setSort(k)}>
            {label}
          </button>
        ))}
      </div>

      <table className="ih">
        <thead>
          <tr>
            <th>#</th>
            <th>Index</th>
            <th>90d</th>
            <th>NAV</th>
            <th>All-time</th>
            <th>30d</th>
            <th>TVL</th>
          </tr>
        </thead>
        <tbody>
          {sorted.map((ix, i) => (
            <tr key={ix.address} className="clickable" onClick={() => onOpen(ix)}>
              <td>
                <span className={`rank ${i < 3 ? `r${i + 1}` : ""}`}>{i + 1}</span>
              </td>
              <td>
                <div style={{ fontFamily: "var(--ih-font-display)", fontWeight: 700 }}>{ix.name}</div>
                <div className="muted mono" style={{ fontSize: 12.5 }}>
                  ${ix.symbol} · {ix.holdings.length} assets
                </div>
              </td>
              <td>
                <Sparkline series={ix.navSeries} />
              </td>
              <td className="mono">{fmtUsd(ix.navUsd)}</td>
              <td>
                <Perf v={ix.perfSinceInceptionPct} />
              </td>
              <td>
                <Perf v={ix.perf30dPct} />
              </td>
              <td className="mono">{fmtUsd(ix.totalNavUsd)}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}
