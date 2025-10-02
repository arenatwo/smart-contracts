#!/usr/bin/env node
/*
  Export ABIs from Foundry out/ into deployments/abi/
  Aggregate deployed addresses from Foundry broadcast/ into deployments/addresses/<chainId>.json
  Optionally mirror Solidity scripts to deployments/scripts/ for discoverability.
*/

const fs = require("fs");
const path = require("path");

/** Utility: ensure directory exists */
function ensureDir(dirPath) {
  if (!fs.existsSync(dirPath)) {
    fs.mkdirSync(dirPath, { recursive: true });
  }
}

/** Utility: read JSON file safely */
function readJson(filePath) {
  const content = fs.readFileSync(filePath, "utf8");
  return JSON.parse(content);
}

/** Utility: write JSON with stable formatting */
function writeJson(filePath, data) {
  ensureDir(path.dirname(filePath));
  fs.writeFileSync(filePath, JSON.stringify(data, null, 2) + "\n", "utf8");
}

/** List all files recursively under a dir (non-dot files) */
function listFilesRec(dirPath) {
  const results = [];
  if (!fs.existsSync(dirPath)) return results;
  const entries = fs.readdirSync(dirPath, { withFileTypes: true });
  for (const entry of entries) {
    if (entry.name.startsWith(".")) continue;
    const full = path.join(dirPath, entry.name);
    if (entry.isDirectory()) {
      results.push(...listFilesRec(full));
    } else {
      results.push(full);
    }
  }
  return results;
}

/** Derive contract names directly from src/contracts/*.sol */
function getPrimaryContractNames(srcContractsDir) {
  if (!fs.existsSync(srcContractsDir)) return [];
  const files = fs
    .readdirSync(srcContractsDir, { withFileTypes: true })
    .filter((e) => e.isFile() && e.name.endsWith(".sol"))
    .map((e) => e.name);
  return files.map((f) => path.basename(f, ".sol"));
}

/** Export ABIs into deployments/abi/<Contract>.json */
function exportAbis({ outDir, srcContractsDir, outputDir }) {
  const contractNames = getPrimaryContractNames(srcContractsDir);
  const exported = [];
  // Ensure abi dir exists
  const abiDir = path.join(outputDir, "abi");
  ensureDir(abiDir);
  for (const name of contractNames) {
    const artifactPath = path.join(outDir, `${name}.sol`, `${name}.json`);
    if (!fs.existsSync(artifactPath)) {
      // Skip if not compiled yet
      continue;
    }
    try {
      const artifact = readJson(artifactPath);
      const abi = artifact.abi || [];
      const outPath = path.join(abiDir, `${name}.json`);
      writeJson(outPath, { abi });
      exported.push(name);
    } catch (err) {
      console.error(
        `[export-abis] Failed to process ${artifactPath}:`,
        err.message
      );
    }
  }
  // Prune stale ABIs not corresponding to current contracts
  try {
    const files = fs.readdirSync(abiDir).filter((f) => f.endsWith(".json"));
    const valid = new Set(contractNames.map((n) => `${n}.json`));
    for (const f of files) {
      if (!valid.has(f)) {
        try {
          fs.unlinkSync(path.join(abiDir, f));
        } catch {}
      }
    }
  } catch (e) {
    console.error("[export-abis] prune failed:", e.message);
  }
  return exported;
}

/**
 * Parse Foundry broadcast run JSON to map contract deployments.
 * - Prefer proxy address when an ERC1967Proxy was deployed pointing to the implementation
 */
function parseBroadcastFile(filePath) {
  const j = readJson(filePath);
  const chainId = j.chain ?? j.receipts?.[0]?.chainId ?? null;
  const txs = Array.isArray(j.transactions) ? j.transactions : [];

  // Map implementation address -> contractName
  const implAddressToName = new Map();
  // Map contractName -> last created address
  const nameToCreateAddr = new Map();
  // List of proxies (address and implementation)
  const proxies = [];

  for (const tx of txs) {
    if (tx.transactionType === "CREATE") {
      const cn = tx.contractName || "Unknown";
      const ca = tx.contractAddress || null;
      if (ca) {
        nameToCreateAddr.set(cn, ca);
        // Track implementation by name
        implAddressToName.set(ca.toLowerCase(), cn);
      }

      if (cn === "ERC1967Proxy") {
        const args = Array.isArray(tx.arguments) ? tx.arguments : [];
        // Typical args[0] is implementation
        const implementation = args[0];
        proxies.push({
          proxyAddress: tx.contractAddress,
          implementationAddress: implementation,
        });
      }
    }
  }

  // Build mapping of logical contract name -> preferred address, plus source kind
  const mapping = {};
  const sources = {}; // name -> 'proxy' | 'impl'

  // Attach proxies to their implementation names when possible
  for (const p of proxies) {
    const impl = (p.implementationAddress || "").toLowerCase();
    const implName = implAddressToName.get(impl);
    if (implName && p.proxyAddress) {
      mapping[implName] = p.proxyAddress;
      sources[implName] = "proxy";
    }
  }

  // For any created contract without a proxy, expose its own address
  for (const [name, addr] of nameToCreateAddr.entries()) {
    if (!mapping[name]) {
      mapping[name] = addr;
      sources[name] = "impl";
    }
  }

  return { chainId, mapping, sources };
}

/** Aggregate addresses across all broadcast run-latest files by chain */
function exportAddresses({ broadcastDir, outputDir }) {
  const files = listFilesRec(broadcastDir).filter((p) =>
    /run-latest\.json$/.test(p)
  );
  // Track both value and whether it came from a proxy or implementation
  const chainToState = new Map(); // chain -> { values: Record<string,string>, kinds: Record<string,'proxy'|'impl'> }

  for (const f of files) {
    try {
      const { chainId, mapping, sources } = parseBroadcastFile(f);
      if (!chainId) continue;
      const key = String(chainId);
      const state = chainToState.get(key) || { values: {}, kinds: {} };

      for (const [name, addr] of Object.entries(mapping)) {
        const incomingKind =
          (sources && sources[name]) === "proxy" ? "proxy" : "impl";
        const existingKind = state.kinds[name];

        if (incomingKind === "proxy") {
          // Always prefer proxy
          state.values[name] = addr;
          state.kinds[name] = "proxy";
        } else {
          // Implementation-only: set if nothing exists or existing isn't a proxy
          if (!existingKind || existingKind !== "proxy") {
            state.values[name] = addr;
            state.kinds[name] = "impl";
          }
        }
      }

      chainToState.set(key, state);
    } catch (err) {
      console.error(`[export-addresses] Failed to parse ${f}:`, err.message);
    }
  }

  const written = [];
  // Only keep a curated subset of contract addresses in alias files
  const ALLOWED_KEYS = new Set([
    "StableCoinMock",
    "ArenaTwo",
    "Staking",
    "Voting",
    "Presale",
    "Distributor",
    "PublicSale",
  ]);
  // Enforce deterministic order in output files
  const ORDER = [
    "StableCoinMock",
    "ArenaTwo",
    "Staking",
    "Voting",
    "Presale",
    "Distributor",
    "PublicSale",
  ];

  for (const [chain, state] of chainToState.entries()) {
    const outDirPerChain = path.join(outputDir, "addresses");
    // Only write human-friendly alias files (no numeric id files)
    const CHAIN_ALIASES = {
      56: ["bscMainnet"],
      97: ["bscTestnet"],
    };
    const aliases = CHAIN_ALIASES[String(chain)] || [];
    for (const alias of aliases) {
      const aliasPath = path.join(outDirPerChain, `${alias}.json`);
      const filtered = {};
      for (const key of ORDER) {
        if (ALLOWED_KEYS.has(key) && state.values[key]) {
          filtered[key] = state.values[key];
        }
      }
      writeJson(aliasPath, filtered);
      written.push(aliasPath);
    }
  }
  return written;
}

// scripts mirroring removed as per request

function main() {
  const repoRoot = process.cwd();
  const outDir = path.join(repoRoot, "out");
  const broadcastDir = path.join(repoRoot, "broadcast");
  const srcContractsDir = path.join(repoRoot, "src", "contracts");
  const outputDir = path.join(repoRoot, "deployments");

  ensureDir(outputDir);

  const exportedAbis = exportAbis({ outDir, srcContractsDir, outputDir });
  const writtenAddresses = exportAddresses({ broadcastDir, outputDir });
  // no scripts mirroring

  // Simple index file to aid consumption
  const index = {
    notice:
      "Auto-generated by tools/export-deployments.js. Do not edit manually.",
    generatedAt: new Date().toISOString(),
    abis: exportedAbis,
    addressesFiles: writtenAddresses.map((p) => path.relative(outputDir, p)),
  };
  writeJson(path.join(outputDir, "index.json"), index);

  console.log(
    "[export] ABIs:",
    exportedAbis.length,
    "| address files:",
    writtenAddresses.length
  );
}

if (require.main === module) {
  try {
    main();
  } catch (err) {
    console.error("[export] Failed:", err);
    process.exit(1);
  }
}
