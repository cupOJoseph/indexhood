export const factoryAbi = [
  {
    type: "event",
    name: "IndexCreated",
    inputs: [
      { name: "setToken", type: "address", indexed: true },
      { name: "creator", type: "address", indexed: true },
      { name: "name", type: "string", indexed: false },
      { name: "symbol", type: "string", indexed: false },
      { name: "streamingFeeWad", type: "uint256", indexed: false },
    ],
  },
  { type: "function", name: "getAllIndexes", stateMutability: "view", inputs: [], outputs: [{ type: "address[]" }] },
] as const;

export const streamingFeeModuleAbi = [
  {
    type: "event",
    name: "FeeActualized",
    inputs: [
      { name: "_setToken", type: "address", indexed: true },
      { name: "_managerFee", type: "uint256", indexed: false },
      { name: "_protocolFee", type: "uint256", indexed: false },
    ],
  },
  {
    type: "event",
    name: "StreamingFeeUpdated",
    inputs: [
      { name: "_setToken", type: "address", indexed: true },
      { name: "_newStreamingFee", type: "uint256", indexed: false },
    ],
  },
] as const;

export const lensAbi = [
  {
    type: "function",
    name: "navPerTokenUsdWad",
    stateMutability: "view",
    inputs: [{ type: "address" }],
    outputs: [
      { name: "navWad", type: "uint256" },
      { name: "oldestUpdatedAt", type: "uint256" },
    ],
  },
  {
    type: "function",
    name: "breakdown",
    stateMutability: "view",
    inputs: [{ type: "address" }],
    outputs: [
      {
        type: "tuple[]",
        components: [
          { name: "token", type: "address" },
          { name: "symbol", type: "string" },
          { name: "unitWad", type: "uint256" },
          { name: "priceUsdWad", type: "uint256" },
          { name: "valueUsdWad", type: "uint256" },
          { name: "weightBps", type: "uint256" },
          { name: "priceUpdatedAt", type: "uint256" },
        ],
      },
    ],
  },
] as const;

export const setTokenAbi = [
  { type: "function", name: "totalSupply", stateMutability: "view", inputs: [], outputs: [{ type: "uint256" }] },
] as const;
