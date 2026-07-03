export interface Holding {
  symbol: string;
  name: string;
  address: string;
  weightBps: number;
  priceUsd: number;
  unitsPerToken: number;
}

export interface IndexInfo {
  address: string;
  name: string;
  symbol: string;
  creator: string;
  navUsd: number;
  totalNavUsd: number;
  holders?: number;
  perfSinceInceptionPct: number | null;
  perf30dPct: number | null;
  createdAt: number;
  holdings: Holding[];
  navSeries: number[]; // sparkline (oldest -> newest)
}
