# IndexHood

**Permissionless stock-token indexes on Robinhood Chain.**

IndexHood lets anyone compose Robinhood's tokenized stocks into index tokens with custom weights — powered by the audited Set Protocol / Index Protocol core, wrapped in a minimal, bounded governance layer.

![IndexHood](brand/logo.svg)

## Monorepo layout

| Path | What |
|---|---|
| `contracts/core` | **Unmodified** audited core vendored from [IndexCoop/index-protocol](https://github.com/IndexCoop/index-protocol) (Solidity 0.6.10). See `contracts/core/UPSTREAM_COMMIT`. |
| `contracts/periphery` | IndexHood contracts: bounded governance config, gated factory, shared index manager, NAV lens, treasury (Solidity 0.8.21) + full Foundry test suite |
| `indexer` | Ponder indexer — leaderboard & explorer data (GraphQL) |
| `app` | Web app — Leaderboard, Explorer, Index Builder |
| `docs` | Docs site (protocol, governance, deployment, integration) |
| `brand` | Brand guidelines + logo |

## The protocol in one paragraph

Users create **index tokens** (Set tokens) from an allowlist of Robinhood stock tokens (ERC-20, 18 decimals, ERC-8056 corporate-action multipliers). Composition is fixed at creation — the index's manager is a shared, restricted contract that can only initialize modules and sync the fee. Each index pays an annual **streaming fee** to the protocol treasury. Governance is minimized to exactly three powers, each hard-bounded in immutable code:

1. Set the streaming fee within `[0%, 5%]`/yr.
2. **Add** tokens (with their Chainlink feed) to the allowlist — add-only, never remove.
3. Set the future governance token and the minimum value-weight (≤ 25%) new indexes must allocate to it.

## Quick start

```bash
# contracts
cd contracts/core && npm i && forge build
cd ../periphery && npm i && forge build && forge test

# app
cd app && npm i && npm run dev

# indexer
cd indexer && npm i && npm run dev

# docs
cd docs && npm i && npm run dev
```

## Docs

Full documentation lives in [`docs/`](docs/) — including [Brand Guidelines](brand/BRAND.md), governance spec, and the deployment runbook for Robinhood Chain.

## Chain

- Network: Robinhood Chain (mainnet)
- Canonical stock-token & feed addresses: [docs.robinhood.com/chain/contracts](https://docs.robinhood.com/chain/contracts)
