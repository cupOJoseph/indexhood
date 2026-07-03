import { ponder } from "ponder:registry";
import * as schema from "ponder:schema";
import { formatUnits } from "viem";
import { lensAbi, setTokenAbi } from "../abis";

const LENS = (process.env.LENS_ADDRESS ?? "0x0000000000000000000000000000000000000000") as `0x${string}`;

/* ------------------------- new index registered ------------------------- */

ponder.on("IndexHoodFactory:IndexCreated", async ({ event, context }) => {
  const setToken = event.args.setToken;

  // Composition + creation NAV straight from the lens at the creation block.
  const [breakdown, nav] = await Promise.all([
    context.client.readContract({ abi: lensAbi, address: LENS, functionName: "breakdown", args: [setToken] }),
    context.client.readContract({ abi: lensAbi, address: LENS, functionName: "navPerTokenUsdWad", args: [setToken] }),
  ]);

  await context.db.insert(schema.index).values({
    id: setToken,
    name: event.args.name,
    symbol: event.args.symbol,
    creator: event.args.creator,
    createdAt: event.block.timestamp,
    createdBlock: event.block.number,
    streamingFeeWadAtCreation: event.args.streamingFeeWad,
    currentStreamingFeeWad: event.args.streamingFeeWad,
    components: breakdown.map((c) => ({
      token: c.token,
      symbol: c.symbol,
      unitWad: c.unitWad.toString(),
      weightBps: Number(c.weightBps),
    })),
    firstNavUsd: Number(formatUnits(nav[0], 18)),
  });
});

/* ------------------------------ fee events ------------------------------ */

ponder.on("StreamingFeeModule:FeeActualized", async ({ event, context }) => {
  await context.db.insert(schema.feeAccrual).values({
    id: `${event.transaction.hash}-${event.log.logIndex}`,
    index: event.args._setToken,
    managerFee: event.args._managerFee,
    protocolFee: event.args._protocolFee,
    timestamp: event.block.timestamp,
  });
});

ponder.on("StreamingFeeModule:StreamingFeeUpdated", async ({ event, context }) => {
  await context.db.insert(schema.feeUpdate).values({
    id: `${event.transaction.hash}-${event.log.logIndex}`,
    index: event.args._setToken,
    newFeeWad: event.args._newStreamingFee,
    timestamp: event.block.timestamp,
  });
  await context.db
    .update(schema.index, { id: event.args._setToken })
    .set({ currentStreamingFeeWad: event.args._newStreamingFee });
});

/* --------------------------- periodic snapshots -------------------------- */

ponder.on("NavSnapshot:block", async ({ event, context }) => {
  const rows = await context.db.sql.select().from(schema.index);
  for (const row of rows) {
    try {
      const [nav, supply] = await Promise.all([
        context.client.readContract({ abi: lensAbi, address: LENS, functionName: "navPerTokenUsdWad", args: [row.id] }),
        context.client.readContract({ abi: setTokenAbi, address: row.id, functionName: "totalSupply" }),
      ]);
      const navUsd = Number(formatUnits(nav[0], 18));
      await context.db.insert(schema.navSnapshot).values({
        id: `${row.id}-${event.block.number}`,
        index: row.id,
        navUsd,
        totalNavUsd: navUsd * Number(formatUnits(supply, 18)),
        timestamp: event.block.timestamp,
        blockNumber: event.block.number,
      });
    } catch {
      // a paused oracle (corporate action) makes the lens revert — skip this round
    }
  }
});
