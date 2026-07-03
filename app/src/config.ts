import { defineChain } from "viem";

/** Fill after deployment (deployments/robinhood-mainnet.json). Empty => demo mode. */
export const ADDRESSES = {
  factory: "" as `0x${string}` | "",
  lens: "" as `0x${string}` | "",
  config: "" as `0x${string}` | "",
  basicIssuanceModule: "" as `0x${string}` | "",
};

export const RPC_URL =
  import.meta.env.VITE_RPC_URL ?? "https://robinhood-mainnet.g.alchemy.com/v2/demo";

/** Optional Ponder indexer GraphQL endpoint (leaderboard history). */
export const INDEXER_URL = import.meta.env.VITE_INDEXER_URL ?? "";

export const robinhoodChain = defineChain({
  id: Number(import.meta.env.VITE_CHAIN_ID ?? 46011),
  name: "Robinhood Chain",
  nativeCurrency: { name: "Ether", symbol: "ETH", decimals: 18 },
  rpcUrls: { default: { http: [RPC_URL] } },
  blockExplorers: {
    default: { name: "Blockscout", url: "https://robinhoodchain.blockscout.com" },
  },
});

export const DEMO_MODE = !ADDRESSES.factory;

/** Canonical Robinhood Chain stock tokens (docs.robinhood.com/chain/contracts). */
export const STOCK_TOKENS: { symbol: string; name: string; address: `0x${string}`; price: number }[] = [
  { symbol: "AAPL", name: "Apple", address: "0xaF3D76f1834A1d425780943C99Ea8A608f8a93f9", price: 263.4 },
  { symbol: "AMD", name: "AMD", address: "0x86923f96303D656E4aa86D9d42D1e57ad2023fdC", price: 172.1 },
  { symbol: "AMZN", name: "Amazon", address: "0x12f190a9F9d7D37a250758b26824B97CE941bF54", price: 231.8 },
  { symbol: "BABA", name: "Alibaba", address: "0xad25Ac6C84D497db898fa1E8387bf6Af3532a1c4", price: 118.6 },
  { symbol: "BE", name: "Bloom Energy", address: "0x822CC93fFD030293E9842c30BBD678F530701867", price: 27.9 },
  { symbol: "COIN", name: "Coinbase", address: "0x6330D8C3178a418788dF01a47479c0ce7CCF450b", price: 342.5 },
  { symbol: "CRCL", name: "Circle", address: "0xdF0992E440dD0be65BD8439b609d6D4366bf1CB5", price: 189.2 },
  { symbol: "CRWV", name: "CoreWeave", address: "0x5f10A1C971B69e47e059e1dC91901B59b3fB49C3", price: 141.7 },
  { symbol: "GOOGL", name: "Alphabet", address: "0x2e0847E8910a9732eB3fb1bb4b70a580ADAD4FE3", price: 212.3 },
  { symbol: "INTC", name: "Intel", address: "0xc72b96e0E48ecd4DC75E1e45396e26300BC39681", price: 33.4 },
  { symbol: "META", name: "Meta", address: "0xc0D6457C16Cc70d6790Dd43521C899C87ce02f35", price: 745.0 },
  { symbol: "MSFT", name: "Microsoft", address: "0xe93237C50D904957Cf27E7B1133b510C669c2e74", price: 512.9 },
  { symbol: "MU", name: "Micron", address: "0xfF080c8ce2E5feadaCa0Da81314Ae59D232d4afD", price: 129.5 },
  { symbol: "NVDA", name: "NVIDIA", address: "0xd0601CE157Db5bdC3162BbaC2a2C8aF5320D9EEC", price: 188.9 },
  { symbol: "ORCL", name: "Oracle", address: "0xb0992820E760d836549ba69BC7598b4af75dEE03", price: 244.6 },
  { symbol: "PLTR", name: "Palantir", address: "0x894E1EC2D74FFE5AEF8Dc8A9e84686acCB964F2A", price: 158.2 },
  { symbol: "SNDK", name: "Sandisk", address: "0xB90A19fF0Af67f7779afF50A882A9CfF42446400", price: 61.3 },
  { symbol: "SPCX", name: "SpaceX*", address: "0x4a0E65A3EcceC6dBe60AE065F2e7bb85Fae35eEa", price: 84.0 },
  { symbol: "TSLA", name: "Tesla", address: "0x322F0929c4625eD5bAd873c95208D54E1c003b2d", price: 331.7 },
  { symbol: "USAR", name: "USA Rare Earth", address: "0xd917B029C761D264c6A312BBbcDA868658eF86a6", price: 19.4 },
  { symbol: "QQQ", name: "Invesco QQQ", address: "0xD5f3879160bc7c32ebb4dC785F8a4F505888de68", price: 568.2 },
  { symbol: "SGOV", name: "iShares 0-3mo Treasury", address: "0x92FD66527192E3e61d4DDd13322Aa222DE86F9B5", price: 100.6 },
  { symbol: "SLV", name: "iShares Silver", address: "0x411eFb0E7f985935DAec3D4C3ebaEa0d0AD7D89f", price: 34.8 },
  { symbol: "SPY", name: "SPDR S&P 500", address: "0x117cc2133c37B721F49dE2A7a74833232B3B4C0C", price: 634.1 },
  { symbol: "CUSO", name: "Copper ETF", address: "0xa30FA36Db767ad9eD3f7a60fC79526fB4d56D344", price: 41.2 },
];

export const PROTOCOL = {
  streamingFeePct: 0.95, // synced from HoodConfig on-chain when configured
  maxFeePct: 5,
  maxGovWeightPct: 25,
  govToken: null as null | { symbol: string; minWeightBps: number },
};
