import { createConfig } from "ponder";
import { factoryAbi, streamingFeeModuleAbi } from "./abis";

const START_BLOCK = Number(process.env.START_BLOCK ?? 0);
const SNAPSHOT_INTERVAL = Number(process.env.SNAPSHOT_INTERVAL ?? 1800);

export default createConfig({
  chains: {
    robinhood: {
      id: 46011,
      rpc: process.env.PONDER_RPC_URL_46011!,
    },
  },
  contracts: {
    IndexHoodFactory: {
      chain: "robinhood",
      abi: factoryAbi,
      address: (process.env.FACTORY_ADDRESS ?? "0x0000000000000000000000000000000000000000") as `0x${string}`,
      startBlock: START_BLOCK,
    },
    StreamingFeeModule: {
      chain: "robinhood",
      abi: streamingFeeModuleAbi,
      address: (process.env.STREAMING_FEE_MODULE_ADDRESS ?? "0x0000000000000000000000000000000000000000") as `0x${string}`,
      startBlock: START_BLOCK,
    },
  },
  blocks: {
    NavSnapshot: {
      chain: "robinhood",
      interval: SNAPSHOT_INTERVAL,
      startBlock: START_BLOCK,
    },
  },
});
