import { createPublicClient, http, formatUnits } from "viem";
import { ADDRESSES, DEMO_MODE, INDEXER_URL, STOCK_TOKENS, robinhoodChain } from "../config";
import { factoryAbi, lensAbi, setTokenAbi } from "../abi";
import type { IndexInfo, Holding } from "./types";

export const publicClient = createPublicClient({ chain: robinhoodChain, transport: http() });

/* ---------------------------------- live ---------------------------------- */

async function loadLive(): Promise<IndexInfo[]> {
  const factory = ADDRESSES.factory as `0x${string}`;
  const lens = ADDRESSES.lens as `0x${string}`;

  const addrs = await publicClient.readContract({
    address: factory,
    abi: factoryAbi,
    functionName: "getAllIndexes",
  });

  const out: IndexInfo[] = [];
  for (const address of addrs) {
    const [name, symbol, supply, creator, nav, comps] = await Promise.all([
      publicClient.readContract({ address, abi: setTokenAbi, functionName: "name" }),
      publicClient.readContract({ address, abi: setTokenAbi, functionName: "symbol" }),
      publicClient.readContract({ address, abi: setTokenAbi, functionName: "totalSupply" }),
      publicClient.readContract({ address: factory, abi: factoryAbi, functionName: "creatorOf", args: [address] }),
      publicClient.readContract({ address: lens, abi: lensAbi, functionName: "navPerTokenUsdWad", args: [address] }),
      publicClient.readContract({ address: lens, abi: lensAbi, functionName: "breakdown", args: [address] }),
    ]);

    const holdings: Holding[] = comps.map((c) => ({
      symbol: c.symbol,
      name: STOCK_TOKENS.find((t) => t.address.toLowerCase() === c.token.toLowerCase())?.name ?? c.symbol,
      address: c.token,
      weightBps: Number(c.weightBps),
      priceUsd: Number(formatUnits(c.priceUsdWad, 18)),
      unitsPerToken: Number(formatUnits(c.unitWad, 18)),
    }));

    const navUsd = Number(formatUnits(nav[0], 18));
    out.push({
      address,
      name,
      symbol,
      creator,
      navUsd,
      totalNavUsd: navUsd * Number(formatUnits(supply, 18)),
      perfSinceInceptionPct: null, // filled from indexer below
      perf30dPct: null,
      createdAt: 0,
      holdings,
      navSeries: [],
    });
  }

  if (INDEXER_URL) await enrichFromIndexer(out);
  return out;
}

async function enrichFromIndexer(indexes: IndexInfo[]) {
  try {
    const q = `{ indexs(limit: 200) { items { id createdAt firstNavUsd } } navSnapshots(limit: 1000, orderBy: "timestamp", orderDirection: "asc") { items { index navUsd timestamp } } }`;
    const res = await fetch(INDEXER_URL, {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ query: q }),
    });
    const { data } = await res.json();
    for (const ix of indexes) {
      const meta = data?.indexs?.items?.find((r: any) => r.id.toLowerCase() === ix.address.toLowerCase());
      const snaps = (data?.navSnapshots?.items ?? []).filter(
        (s: any) => s.index.toLowerCase() === ix.address.toLowerCase(),
      );
      if (meta) {
        ix.createdAt = Number(meta.createdAt) * 1000;
        const first = Number(meta.firstNavUsd);
        if (first > 0) ix.perfSinceInceptionPct = ((ix.navUsd - first) / first) * 100;
      }
      ix.navSeries = snaps.map((s: any) => Number(s.navUsd));
      const cutoff = Date.now() / 1000 - 30 * 86400;
      const old = snaps.find((s: any) => Number(s.timestamp) >= cutoff);
      if (old && Number(old.navUsd) > 0) ix.perf30dPct = ((ix.navUsd - Number(old.navUsd)) / Number(old.navUsd)) * 100;
    }
  } catch {
    /* indexer optional */
  }
}

/* ---------------------------------- demo ---------------------------------- */

function seeded(seed: number) {
  return () => {
    seed = (seed * 16807) % 2147483647;
    return seed / 2147483647;
  };
}

function demoIndex(
  name: string,
  symbol: string,
  picks: [string, number][], // [ticker, weight %]
  seed: number,
  ageDays: number,
): IndexInfo {
  const rand = seeded(seed);
  const holdings: Holding[] = picks.map(([sym, w]) => {
    const t = STOCK_TOKENS.find((s) => s.symbol === sym)!;
    return {
      symbol: t.symbol,
      name: t.name,
      address: t.address,
      weightBps: Math.round(w * 100),
      priceUsd: t.price,
      unitsPerToken: 0, // derived visually from weights in demo
    };
  });
  const navStart = 100;
  const drift = (rand() - 0.35) * 0.004;
  const series: number[] = [navStart];
  for (let i = 1; i < 90; i++) {
    const shock = (rand() - 0.5) * 0.03;
    series.push(Math.max(20, series[i - 1] * (1 + drift + shock)));
  }
  const nav = series[series.length - 1];
  const supply = 500 + rand() * 20000;
  return {
    address: `0xDEMO${symbol.padEnd(36, "0")}`,
    name,
    symbol,
    creator: `0x${Math.floor(rand() * 1e15).toString(16).padStart(40, "a")}`,
    navUsd: nav,
    totalNavUsd: nav * supply,
    perfSinceInceptionPct: ((nav - navStart) / navStart) * 100,
    perf30dPct: ((nav - series[59]) / series[59]) * 100,
    createdAt: Date.now() - ageDays * 86400e3,
    holdings,
    navSeries: series,
  };
}

const DEMO_INDEXES: IndexInfo[] = [
  demoIndex("AI Infrastructure", "AINFRA", [["NVDA", 35], ["CRWV", 20], ["MU", 15], ["AMD", 15], ["MSFT", 15]], 42, 84),
  demoIndex("Mag Seven Classic", "MAG7", [["AAPL", 15], ["MSFT", 15], ["GOOGL", 14], ["AMZN", 14], ["NVDA", 16], ["META", 13], ["TSLA", 13]], 7, 120),
  demoIndex("Crypto Equities", "CRYPEQ", [["COIN", 40], ["CRCL", 35], ["PLTR", 25]], 1337, 61),
  demoIndex("Hard Assets", "HARD", [["SLV", 40], ["CUSO", 30], ["USAR", 30]], 99, 45),
  demoIndex("Boring & Beautiful", "STEADY", [["SPY", 50], ["SGOV", 30], ["QQQ", 20]], 5, 200),
  demoIndex("Space Age", "ORBIT", [["SPCX", 45], ["USAR", 20], ["BE", 20], ["INTC", 15]], 271, 30),
  demoIndex("Chips Only", "CHIPS", [["NVDA", 30], ["AMD", 25], ["MU", 20], ["INTC", 15], ["SNDK", 10]], 314, 97),
  demoIndex("East Meets West", "EWX", [["BABA", 35], ["AMZN", 35], ["GOOGL", 30]], 88, 150),
];

/* --------------------------------- entry ---------------------------------- */

export async function loadIndexes(): Promise<{ indexes: IndexInfo[]; demo: boolean }> {
  if (DEMO_MODE) return { indexes: DEMO_INDEXES, demo: true };
  try {
    return { indexes: await loadLive(), demo: false };
  } catch (e) {
    console.error("live load failed, falling back to demo", e);
    return { indexes: DEMO_INDEXES, demo: true };
  }
}
