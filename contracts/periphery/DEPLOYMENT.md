# IndexHood — Robinhood Chain deployment runbook

## Prerequisites

- Foundry installed (`curl -L https://foundry.paradigm.xyz | bash && foundryup`)
- A funded deployer key. A dedicated deployer was generated for this project:

  **Deployer address: `0x2b5de3aBcCa960FFa7232577e264566382FE17A6`**

  Send it a small amount of gas (ETH on Robinhood Chain) before deploying.
  ~0.02 ETH is more than enough for the full system (9 contracts + allowlist txs).

## 1. Fill in Chainlink feed addresses

Edit `script/config/robinhood-mainnet.json`. Every token entry needs its Chainlink
feed **proxy** address from the source of truth:
<https://docs.chain.link/data-feeds/price-feeds/addresses?network=robinhood>

Tokens left with `feed = 0x0` are skipped at deploy time and can be allowlisted
later by governance via `HoodConfig.addAllowedToken(token, feed)`.

Set `governance` to the address that should own `HoodConfig` + `HoodTreasury`
(a Safe or timelock is strongly recommended; ownership transfer is two-step,
so governance must call `acceptOwnership()` on both after deployment).

## 2. Build both compilation units

```bash
cd contracts/core && forge build        # audited core, solc 0.6.10
cd ../periphery && forge build          # IndexHood periphery, solc 0.8.x
```

> Note: the checked-in `foundry.toml` files pin `solc` to a sandbox path.
> On your machine, delete the `solc = ...` line from both files (Foundry will
> auto-download 0.6.10 / 0.8.26) — or point it at your local solc binaries.

## 3. Dress rehearsal (local fork)

```bash
anvil --chain-id 46011 &                # or: anvil --fork-url "$RPC_URL"
export RPC_URL=http://127.0.0.1:8545
export PRIVATE_KEY=<anvil key #0>
RENOUNCE_CONTROLLER=false forge script script/Deploy.s.sol \
  --rpc-url "$RPC_URL" --private-key "$PRIVATE_KEY" --broadcast
```

## 4. Mainnet deploy

```bash
export RPC_URL=https://robinhood-mainnet.g.alchemy.com/v2/<your-key>
export PRIVATE_KEY=<deployer key>
forge script script/Deploy.s.sol \
  --rpc-url "$RPC_URL" --private-key "$PRIVATE_KEY" --broadcast --slow
```

The script:

1. deploys `HoodTreasury`, `HoodConfig`;
2. deploys the unmodified audited core (`Controller`, `BasicIssuanceModule`,
   `StreamingFeeModule`) from the 0.6.10 artifacts, plus `GatedSetTokenCreator`;
3. wires `IndexHoodFactory` + `HoodIndexManager` (one-shot setters);
4. initializes the Controller with the gated creator as the **only** factory,
   then **renounces Controller ownership** (governance minimization — no new
   modules or factories can ever be added). Set `RENOUNCE_CONTROLLER=false`
   to skip during rehearsals;
5. allowlists every token with a configured feed;
6. transfers `HoodConfig`/`HoodTreasury` ownership to `governance` (two-step);
7. writes all addresses to `deployments/robinhood-mainnet.json`.

## 5. Post-deploy checklist

- [ ] Governance calls `acceptOwnership()` on `HoodConfig` and `HoodTreasury`.
- [ ] `Controller.owner() == address(0)` (renounced).
- [ ] `GatedSetTokenCreator.factory() == IndexHoodFactory` and factory cannot be re-set.
- [ ] Create a smoke-test index via the app or `cast`, issue 1 unit, redeem it.
- [ ] Update `indexer/.env` and `app/.env` with the deployed addresses + start block.
- [ ] Verify contracts on Blockscout (`forge verify-contract`, verifier url
      `https://robinhoodchain.blockscout.com/api`).

## Notes

- **Verification:** WASM-compiled artifacts are byte-identical to native solc
  output for the same version/settings, so standard Blockscout verification works.
- **Sequencer uptime:** the factory checks feed freshness (3-day bound covering
  weekends). For stricter reads, the app/indexer should also consult Chainlink's
  L2 Sequencer Uptime Feed per Robinhood docs.
- The deployer key file is kept outside the repo. Never commit keys.
