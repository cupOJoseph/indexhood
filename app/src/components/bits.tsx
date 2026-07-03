import type { Holding } from "../lib/types";

export const PALETTE = ["#29CC6A", "#FFD23F", "#4D9DE0", "#FF5A5F", "#B78FE0", "#F49E4C", "#7FD8D8", "#E0709E", "#9ACD32", "#C0B283"];

export function fmtUsd(v: number): string {
  if (v >= 1e9) return `$${(v / 1e9).toFixed(2)}B`;
  if (v >= 1e6) return `$${(v / 1e6).toFixed(2)}M`;
  if (v >= 1e3) return `$${(v / 1e3).toFixed(1)}K`;
  return `$${v.toFixed(2)}`;
}

export function Perf({ v }: { v: number | null }) {
  if (v === null) return <span className="muted">—</span>;
  const cls = v >= 0 ? "up" : "down";
  return (
    <span className={`mono ${cls}`}>
      {v >= 0 ? "▲" : "▼"} {Math.abs(v).toFixed(1)}%
    </span>
  );
}

export function Sparkline({ series, width = 120, height = 34 }: { series: number[]; width?: number; height?: number }) {
  if (!series || series.length < 2) return <span className="muted">—</span>;
  const min = Math.min(...series);
  const max = Math.max(...series);
  const span = max - min || 1;
  const pts = series
    .map((v, i) => `${((i / (series.length - 1)) * (width - 4) + 2).toFixed(1)},${(height - 3 - ((v - min) / span) * (height - 6)).toFixed(1)}`)
    .join(" ");
  const up = series[series.length - 1] >= series[0];
  return (
    <svg width={width} height={height} aria-hidden>
      <polyline points={pts} fill="none" stroke={up ? "#1FA659" : "#FF5A5F"} strokeWidth="2.5" strokeLinejoin="round" strokeLinecap="round" />
    </svg>
  );
}

export function WeightBar({ holdings }: { holdings: Holding[] }) {
  return (
    <>
      <div className="wbar">
        {holdings.map((h, i) => (
          <div key={h.symbol} title={`${h.symbol} ${(h.weightBps / 100).toFixed(1)}%`} style={{ width: `${h.weightBps / 100}%`, background: PALETTE[i % PALETTE.length] }} />
        ))}
      </div>
      <div className="legend">
        {holdings.map((h, i) => (
          <span key={h.symbol}>
            <span className="dot" style={{ background: PALETTE[i % PALETTE.length] }} />
            <b>{h.symbol}</b> <span className="mono">{(h.weightBps / 100).toFixed(1)}%</span>
          </span>
        ))}
      </div>
    </>
  );
}

export function Mark({ size = 34 }: { size?: number }) {
  return (
    <svg width={size} height={size} viewBox="0 0 140 140" aria-hidden>
      <rect x="20" y="20" width="112" height="112" rx="14" fill="#111" />
      <rect x="8" y="8" width="112" height="112" rx="14" fill="#FAF7F0" stroke="#111" strokeWidth="5" />
      <rect x="24" y="64" width="36" height="36" rx="7" fill="#fff" stroke="#111" strokeWidth="4.5" />
      <rect x="68" y="64" width="36" height="36" rx="7" fill="#FFD23F" stroke="#111" strokeWidth="4.5" />
      <rect x="24" y="22" width="36" height="36" rx="7" fill="#fff" stroke="#111" strokeWidth="4.5" />
      <rect x="68" y="12" width="36" height="46" rx="7" fill="#29CC6A" stroke="#111" strokeWidth="4.5" />
      <path d="M78 42 L86 30 L94 38" fill="none" stroke="#111" strokeWidth="4.5" strokeLinecap="round" strokeLinejoin="round" />
    </svg>
  );
}
