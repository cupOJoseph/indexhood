import { useMemo, useState } from "react";
import { createWalletClient, custom, parseUnits } from "viem";
import { ADDRESSES, DEMO_MODE, PROTOCOL, STOCK_TOKENS, robinhoodChain } from "../config";
import { factoryAbi } from "../abi";
import { publicClient } from "../lib/data";
import { fmtUsd, PALETTE } from "./bits";
import type { Holding } from "../lib/types";
import { WeightBar } from "./bits";

interface Pick {
  symbol: string;
  weight: number; // relative weight, normalized on the fly
}

export function Builder() {
  const [picks, setPicks] = useState<Pick[]>([]);
  const [name, setName] = useState("");
  const [symbol, setSymbol] = useState("");
  const [targetNav, setTargetNav] = useState(100);
  const [status, setStatus] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  const totalW = picks.reduce((s, p) => s + p.weight, 0) || 1;

  const holdings: Holding[] = useMemo(
    () =>
      picks.map((p) => {
        const t = STOCK_TOKENS.find((s) => s.symbol === p.symbol)!;
        return {
          symbol: t.symbol,
          name: t.name,
          address: t.address,
          weightBps: Math.round((p.weight / totalW) * 10000),
          priceUsd: t.price,
          unitsPerToken: ((p.weight / totalW) * targetNav) / t.price,
        };
      }),
    [picks, totalW, targetNav],
  );

  function toggle(sym: string) {
    setPicks((ps) => (ps.some((p) => p.symbol === sym) ? ps.filter((p) => p.symbol !== sym) : [...ps, { symbol: sym, weight: 10 }]));
  }

  function setWeight(sym: string, w: number) {
    setPicks((ps) => ps.map((p) => (p.symbol === sym ? { ...p, weight: w } : p)));
  }

  const valid = picks.length >= 1 && picks.length <= 20 && name.trim().length >= 3 && /^[A-Z0-9]{2,10}$/.test(symbol);

  async function create() {
    if (DEMO_MODE) return;
    const eth = (window as any).ethereum;
    if (!eth) {
      setStatus("No wallet found — install a browser wallet to create indexes.");
      return;
    }
    setBusy(true);
    setStatus(null);
    try {
      const wallet = createWalletClient({ chain: robinhoodChain, transport: custom(eth) });
      const [account] = await wallet.requestAddresses();
      const components = holdings.map((h) => h.address as `0x${string}`);
      const units = holdings.map((h) => parseUnits(h.unitsPerToken.toFixed(18), 18));
      const { request } = await publicClient.simulateContract({
        account,
        address: ADDRESSES.factory as `0x${string}`,
        abi: factoryAbi,
        functionName: "createIndex",
        args: [components, units, name.trim(), symbol],
      });
      const hash = await wallet.writeContract(request);
      setStatus(`Submitted! tx ${hash.slice(0, 18)}… — your index appears on the leaderboard once mined.`);
      setPicks([]);
      setName("");
      setSymbol("");
    } catch (e: any) {
      setStatus(`Reverted or rejected: ${e?.shortMessage ?? e?.message ?? String(e)}`);
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="builder-grid">
      <div className="card">
        <h2 style={{ marginBottom: 4 }}>Pick your assets</h2>
        <p className="muted" style={{ marginTop: 0 }}>
          Every Robinhood stock token on the governance allowlist. Tap to add.
        </p>
        <div className="token-grid">
          {STOCK_TOKENS.map((t) => {
            const on = picks.some((p) => p.symbol === t.symbol);
            return (
              <div key={t.symbol} className={`token-chip ${on ? "on" : ""}`} onClick={() => toggle(t.symbol)}>
                <div className="sym">{t.symbol}</div>
                <div className="px mono">${t.price.toFixed(0)}</div>
              </div>
            );
          })}
        </div>
        <div className="callout info">
          Prices at creation come from each token's <b>Chainlink feed</b> (corporate-action adjusted). Composition
          locks forever at creation — choose thoughtfully.
        </div>
      </div>

      <div className="card">
        <h2 style={{ marginBottom: 4 }}>Set your weights</h2>
        {picks.length === 0 ? (
          <p className="muted">Pick at least one asset on the left.</p>
        ) : (
          <>
            {picks.map((p, i) => (
              <div className="slider-row" key={p.symbol}>
                <b style={{ fontFamily: "var(--ih-font-display)" }}>
                  <span className="dot" style={{ background: PALETTE[i % PALETTE.length], display: "inline-block", width: 11, height: 11, border: "2px solid #111", borderRadius: 3, marginRight: 6 }} />
                  {p.symbol}
                </b>
                <input type="range" min={1} max={100} value={p.weight} onChange={(e) => setWeight(p.symbol, Number(e.target.value))} />
                <span className="mono">{((p.weight / totalW) * 100).toFixed(1)}%</span>
                <button className="xbtn" onClick={() => toggle(p.symbol)}>
                  ✕
                </button>
              </div>
            ))}
            <WeightBar holdings={holdings} />
          </>
        )}

        <div style={{ display: "grid", gridTemplateColumns: "2fr 1fr", gap: 10, marginTop: 18 }}>
          <input type="text" placeholder="Index name (e.g. AI Infrastructure)" value={name} onChange={(e) => setName(e.target.value)} />
          <input type="text" placeholder="SYMBOL" value={symbol} onChange={(e) => setSymbol(e.target.value.toUpperCase())} />
        </div>

        <div style={{ display: "flex", gap: 12, alignItems: "center", marginTop: 14, flexWrap: "wrap" }}>
          <span className="muted">Target NAV per token:</span>
          {[10, 100, 1000].map((v) => (
            <button key={v} className={`tab ${targetNav === v ? "active" : ""}`} style={{ padding: "4px 12px", fontSize: 13 }} onClick={() => setTargetNav(v)}>
              ${v}
            </button>
          ))}
        </div>

        {PROTOCOL.govToken && (
          <div className="callout warn">
            Governance policy: new indexes must allocate ≥ {(PROTOCOL.govToken.minWeightBps / 100).toFixed(1)}% to{" "}
            <b>{PROTOCOL.govToken.symbol}</b>.
          </div>
        )}

        <div className="callout ok">
          Streaming fee: <b>{PROTOCOL.streamingFeePct}%/yr</b> to the protocol treasury (hard-capped at{" "}
          {PROTOCOL.maxFeePct}%). No other fees. No manager powers. Redeemable 1:1 for the underlying, always.
        </div>

        <div style={{ marginTop: 18 }}>
          <button className="btn primary" style={{ width: "100%", fontSize: 17, padding: "13px" }} disabled={!valid || busy || DEMO_MODE} onClick={create}>
            {DEMO_MODE ? "Create index (available after deployment)" : busy ? "Creating…" : `Create $${symbol || "…"} →`}
          </button>
          {!valid && picks.length > 0 && (
            <p className="muted" style={{ fontSize: 13 }}>
              Needs: 1–20 assets, a name (3+ chars), and a 2–10 char A–Z symbol.
            </p>
          )}
          {status && <div className="callout info">{status}</div>}
        </div>
      </div>
    </div>
  );
}
