import { useEffect, useState } from "react";
import { loadIndexes } from "./lib/data";
import type { IndexInfo } from "./lib/types";
import { Leaderboard } from "./components/Leaderboard";
import { Explorer } from "./components/Explorer";
import { Builder } from "./components/Builder";
import { IndexDetail } from "./components/IndexDetail";
import { Mark } from "./components/bits";

type Tab = "leaderboard" | "explorer" | "builder";

export default function App() {
  const [tab, setTab] = useState<Tab>("leaderboard");
  const [indexes, setIndexes] = useState<IndexInfo[]>([]);
  const [demo, setDemo] = useState(false);
  const [open, setOpen] = useState<IndexInfo | null>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    loadIndexes().then(({ indexes, demo }) => {
      setIndexes(indexes);
      setDemo(demo);
      setLoading(false);
    });
  }, []);

  return (
    <div className="shell">
      <header className="header">
        <div className="logo">
          <Mark />
          <span>
            Index<span className="hood">Hood</span>
          </span>
        </div>
        <span className="pill blue">Robinhood Chain</span>
        {demo && <span className="pill yellow">demo data — contracts not wired yet</span>}
        <span className="spacer" />
        <nav className="tabs">
          <button className={`tab ${tab === "leaderboard" ? "active" : ""}`} onClick={() => setTab("leaderboard")}>
            Leaderboard
          </button>
          <button className={`tab ${tab === "explorer" ? "active" : ""}`} onClick={() => setTab("explorer")}>
            Explorer
          </button>
          <button className={`tab ${tab === "builder" ? "active" : ""}`} onClick={() => setTab("builder")}>
            Index Builder
          </button>
        </nav>
      </header>

      {loading ? (
        <div className="card" style={{ textAlign: "center" }}>
          Loading indexes…
        </div>
      ) : (
        <>
          {tab === "leaderboard" && <Leaderboard indexes={indexes} onOpen={setOpen} />}
          {tab === "explorer" && <Explorer indexes={indexes} onOpen={setOpen} />}
          {tab === "builder" && <Builder />}
        </>
      )}

      {open && <IndexDetail ix={open} onClose={() => setOpen(null)} />}

      <footer className="footer">
        Anyone can build an index from Robinhood's tokenized stocks. Composition locks at creation · fees capped
        at 5%/yr in immutable code · governance can only add tokens, tune the fee, and set the gov-token policy.{" "}
        <a href="https://docs.robinhood.com/chain/building-with-stock-tokens" target="_blank" rel="noreferrer">
          Chain docs
        </a>
      </footer>
    </div>
  );
}
