# IndexHood Indexer (Ponder)

Indexes the IndexHoodFactory + StreamingFeeModule and snapshots NAV per index
on a block interval — powers the app's leaderboard (all-time / 30d performance,
sparklines) and explorer metadata. Serves GraphQL at `http://localhost:42069`.

## Run

```bash
cp .env.example .env.local   # fill RPC + deployed addresses + start block
npm i
npm run dev                  # or: npm start (production)
```

Tables: `index` (creation metadata, composition, first NAV baseline),
`nav_snapshot` (periodic NAV/TVL), `fee_accrual`, `fee_update`.

Note: NAV snapshots read `IndexNAVLens` on-chain; rounds where a stock token's
oracle is paused for a corporate action are skipped for that index.
