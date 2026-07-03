import { onchainTable } from "ponder";

/** One row per index token created through the IndexHoodFactory. */
export const index = onchainTable("index", (t) => ({
  id: t.hex().primaryKey(), // set token address
  name: t.text().notNull(),
  symbol: t.text().notNull(),
  creator: t.hex().notNull(),
  createdAt: t.bigint().notNull(), // unix seconds
  createdBlock: t.bigint().notNull(),
  streamingFeeWadAtCreation: t.bigint().notNull(),
  currentStreamingFeeWad: t.bigint().notNull(),
  components: t.json().notNull(), // [{ token, symbol, unitWad, weightBps }]
  firstNavUsd: t.doublePrecision().notNull(), // leaderboard baseline
}));

/** Periodic NAV snapshots (leaderboard history / sparklines). */
export const navSnapshot = onchainTable("nav_snapshot", (t) => ({
  id: t.text().primaryKey(), // `${index}-${blockNumber}`
  index: t.hex().notNull(),
  navUsd: t.doublePrecision().notNull(),
  totalNavUsd: t.doublePrecision().notNull(),
  timestamp: t.bigint().notNull(),
  blockNumber: t.bigint().notNull(),
}));

/** Streaming-fee accruals to the treasury. */
export const feeAccrual = onchainTable("fee_accrual", (t) => ({
  id: t.text().primaryKey(), // `${txHash}-${logIndex}`
  index: t.hex().notNull(),
  managerFee: t.bigint().notNull(), // index tokens minted to treasury
  protocolFee: t.bigint().notNull(),
  timestamp: t.bigint().notNull(),
}));

/** Governance fee changes applied to an index. */
export const feeUpdate = onchainTable("fee_update", (t) => ({
  id: t.text().primaryKey(),
  index: t.hex().notNull(),
  newFeeWad: t.bigint().notNull(),
  timestamp: t.bigint().notNull(),
}));
