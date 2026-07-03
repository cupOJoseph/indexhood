export const factoryAbi = [
  {
    type: "function",
    name: "createIndex",
    stateMutability: "nonpayable",
    inputs: [
      { name: "_components", type: "address[]" },
      { name: "_units", type: "uint256[]" },
      { name: "_name", type: "string" },
      { name: "_symbol", type: "string" },
    ],
    outputs: [{ type: "address" }],
  },
  { type: "function", name: "getAllIndexes", stateMutability: "view", inputs: [], outputs: [{ type: "address[]" }] },
  { type: "function", name: "creatorOf", stateMutability: "view", inputs: [{ type: "address" }], outputs: [{ type: "address" }] },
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

export const configAbi = [
  { type: "function", name: "streamingFeeWad", stateMutability: "view", inputs: [], outputs: [{ type: "uint256" }] },
  { type: "function", name: "govToken", stateMutability: "view", inputs: [], outputs: [{ type: "address" }] },
  { type: "function", name: "govTokenMinWeightBps", stateMutability: "view", inputs: [], outputs: [{ type: "uint256" }] },
  { type: "function", name: "getAllowedTokens", stateMutability: "view", inputs: [], outputs: [{ type: "address[]" }] },
  { type: "function", name: "isAllowed", stateMutability: "view", inputs: [{ type: "address" }], outputs: [{ type: "bool" }] },
] as const;

export const setTokenAbi = [
  { type: "function", name: "name", stateMutability: "view", inputs: [], outputs: [{ type: "string" }] },
  { type: "function", name: "symbol", stateMutability: "view", inputs: [], outputs: [{ type: "string" }] },
  { type: "function", name: "totalSupply", stateMutability: "view", inputs: [], outputs: [{ type: "uint256" }] },
] as const;
