import type { IndexInfo } from "../lib/types";
import { fmtUsd, Perf, Sparkline, WeightBar } from "./bits";
import { PROTOCOL } from "../config";

export function IndexDetail({ ix, onClose }: { ix: IndexInfo; onClose: () => void }) {
  const isDemo = ix.address.startsWith("0xDEMO");
  return (
    <div className="overlay" onClick={onClose}>
      <div className="sheet" onClick={(e) => e.stopPropagation()}>
        <div style={{ display: "flex", alignItems: "baseline", gap: 12, flexWrap: "wrap" }}>
          <h2>{ix.name}</h2>
          <span className="pill green">${ix.symbol}</span>
          <span style={{ flex: 1 }} />
          <button className="btn" style={{ padding: "4px 12px" }} onClick={onClose}>
            ✕
          </button>
        </div>

        <div className="statgrid">
          <div className="stat">
            <div className="k">NAV / token</div>
            <div className="v">{fmtUsd(ix.navUsd)}</div>
          </div>
          <div className="stat">
            <div className="k">TVL</div>
            <div className="v">{fmtUsd(ix.totalNavUsd)}</div>
          </div>
          <div className="stat">
            <div className="k">All-time</div>
            <div className="v">
              <Perf v={ix.perfSinceInceptionPct} />
            </div>
          </div>
          <div className="stat">
            <div className="k">Streaming fee</div>
            <div className="v">{PROTOCOL.streamingFeePct}%/yr</div>
          </div>
        </div>

        {ix.navSeries.length > 1 && (
          <div style={{ margin: "6px 0 16px" }}>
            <Sparkline series={ix.navSeries} width={660} height={90} />
          </div>
        )}

        <h3 style={{ marginBottom: 10 }}>Composition</h3>
        <WeightBar holdings={ix.holdings} />

        <table className="ih" style={{ marginTop: 14 }}>
          <thead>
            <tr>
              <th>Asset</th>
              <th>Weight</th>
              <th>Price</th>
              {!isDemo && <th>Units / token</th>}
            </tr>
          </thead>
          <tbody>
            {ix.holdings.map((h) => (
              <tr key={h.symbol}>
                <td>
                  <b>{h.symbol}</b> <span className="muted">{h.name}</span>
                </td>
                <td className="mono">{(h.weightBps / 100).toFixed(2)}%</td>
                <td className="mono">{fmtUsd(h.priceUsd)}</td>
                {!isDemo && <td className="mono">{h.unitsPerToken.toPrecision(4)}</td>}
              </tr>
            ))}
          </tbody>
        </table>

        <div className="callout info" style={{ marginTop: 18 }}>
          Composition is <b>fixed at creation</b> — the manager contract can't change holdings, fees flow
          only to the protocol treasury, and the fee is capped at {PROTOCOL.maxFeePct}%/yr in immutable code.
        </div>

        {!isDemo && (
          <div className="muted mono" style={{ marginTop: 12, fontSize: 12.5 }}>
            {ix.address} · creator {ix.creator.slice(0, 10)}…
          </div>
        )}
      </div>
    </div>
  );
}
