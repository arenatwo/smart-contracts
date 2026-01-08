#!/usr/bin/env node
/*
  Export ABIs from Foundry out/ into deployments/abi/
  Aggregate deployed addresses from Foundry broadcast/ into deployments/addresses/<chainId>.json
  Optionally mirror Solidity scripts to deployments/scripts/ for discoverability.
*/

const fs = require("fs");
const path = require("path");
const cp = require("child_process");

// Resolve path to cast once
let CAST_PATH = process.env.CAST_BIN || null;
if (!CAST_PATH) {
  try {
    CAST_PATH = cp
      .execSync("command -v cast", { stdio: ["ignore", "pipe", "ignore"] })
      .toString()
      .trim();
  } catch {}
}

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
  // Map contractName -> array of created addresses
  const nameToCreateAddrs = new Map();
  // List of proxies (address and implementation)
  const proxies = [];

  for (const tx of txs) {
    if (tx.transactionType === "CREATE") {
      const cn = tx.contractName || "Unknown";
      const ca = tx.contractAddress || null;
      if (ca) {
        if (!nameToCreateAddrs.has(cn)) {
          nameToCreateAddrs.set(cn, []);
        }
        nameToCreateAddrs.get(cn).push(ca);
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
          arguments: args,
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
  for (const [name, addrs] of nameToCreateAddrs.entries()) {
    if (!mapping[name] && addrs.length > 0) {
      mapping[name] = addrs[addrs.length - 1]; // Use last address for other contracts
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

  // Normalize internal contract names to external alias keys used in addresses files
  function normalizeName(rawName) {
    const map = {
      ATWO: "ATWO",
      ArenaTwo: "ATWO", // Handle legacy/alternative naming from broadcast files
      // Keep full contract names with ATWO prefix
      ATWOVoting: "ATWOVoting",
      Voting: "ATWOVoting", // Handle legacy naming from broadcast files
      ATWOStaking: "ATWOStaking",
      Staking: "ATWOStaking", // Handle legacy naming from broadcast files
      ATWOPresale: "ATWOPresale",
      Presale: "ATWOPresale", // Handle legacy naming from broadcast files
      ATWODistributor: "ATWODistributor",
      Distributor: "ATWODistributor", // Handle legacy naming from broadcast files
      ATWOPublicSale: "ATWOPublicSale",
      PublicSale: "ATWOPublicSale", // Handle legacy naming from broadcast files
      ATWOVesting: "ATWOVesting",
      Vesting: "ATWOVesting", // Handle legacy naming from broadcast files
    };
    return map[rawName] || rawName;
  }

  for (const f of files) {
    try {
      const { chainId, mapping, sources } = parseBroadcastFile(f);
      if (!chainId) continue;
      const key = String(chainId);
      const state = chainToState.get(key) || { values: {}, kinds: {} };

      for (const [rawName, addr] of Object.entries(mapping)) {
        const name = normalizeName(rawName);
        const incomingKind =
          (sources && sources[rawName]) === "proxy" ? "proxy" : "impl";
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
    "ATWO",
    "ATWOStaking",
    "ATWOVoting",
    "ATWOPresale",
    "ATWODistributor",
    "ATWOPublicSale",
    "ATWOVesting",
  ]);
  // Enforce deterministic order in output files
  const ORDER = [
    "StableCoinMock",
    "ATWO",
    "ATWOStaking",
    "ATWOVoting",
    "ATWOPresale",
    "ATWODistributor",
    "ATWOPublicSale",
    "ATWOVesting",
  ];

  for (const [chain, state] of chainToState.entries()) {
    const outDirPerChain = path.join(outputDir, "addresses");
    // Only write human-friendly alias files (no numeric id files)
    const CHAIN_ALIASES = {
      56: ["bsc"],
      97: ["bsc_testnet"],
      8453: ["base"],
      84532: ["base_testnet"],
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

/**
 * Update script/NetworkAddresses.sol with addresses from deployments/addresses/*.json
 * - Maps deployment keys to function names in NetworkAddresses
 * - Supports BSC mainnet/testnet aliases
 */
function updateNetworkAddresses({ outputDir }) {
  try {
    const networkAddressesPath = path.join(
      process.cwd(),
      "script",
      "NetworkAddresses.sol"
    );
    if (!fs.existsSync(networkAddressesPath)) {
      return false;
    }

    const CONTRACT_TO_FUNCTION = {
      ATWO: "atwoToken",
      StableCoinMock: "stableToken",
      ATWOStaking: "staking",
      ATWOVoting: "voting",
      ATWOPresale: "presale",
      ATWODistributor: "distributor",
      ATWOPublicSale: "publicSale",
      ATWOVesting: "vesting",
    };

    const CHAIN_NAME_TO_ID = {
      bsc: 56,
      bsc_testnet: 97,
      base: 8453,
      base_testnet: 84532,
    };

    // Gather addresses per chain alias file
    const addressesDir = path.join(outputDir, "addresses");
    const files = listFilesRec(addressesDir).filter((f) => f.endsWith(".json"));
    const chainIdToAddresses = new Map();

    for (const file of files) {
      try {
        const data = readJson(file);
        const chainName = path.basename(file, ".json");
        const chainId = CHAIN_NAME_TO_ID[chainName];
        if (chainId) {
          chainIdToAddresses.set(chainId, data || {});
        }
      } catch (e) {
        console.error(`[export] Failed reading ${file}:`, e.message);
      }
    }

    if (chainIdToAddresses.size === 0) return false;

    const current = fs.readFileSync(networkAddressesPath, "utf8");
    let updated = current;

    // Compute EIP-55 checksum using cast if available
    function toChecksumAddress(addr) {
      try {
        if (!addr || typeof addr !== "string") return addr;
        const clean = addr.trim();
        if (!/^0x[0-9a-fA-F]{40}$/.test(clean)) return addr;
        if (!CAST_PATH) return addr;
        const out = cp
          .execSync(`${CAST_PATH} --to-checksum-address ${clean}`, {
            stdio: ["ignore", "pipe", "ignore"],
          })
          .toString()
          .trim();
        if (/^0x[0-9a-fA-F]{40}$/.test(out)) return out;
        return addr;
      } catch {
        return addr;
      }
    }

    // Helper to extract existing address from current NetworkAddresses.sol for a given chainId
    function extractExistingAddress(functionName, chainId) {
      const funcRegex = new RegExp(
        `function\\s+${functionName}\\(\\)\\s+internal\\s+view\\s+returns\\s*\\(address\\)\\s*\\{[\\s\\S]*?\\}`,
        "m"
      );
      const match = current.match(funcRegex);
      if (!match) return null;
      const funcBody = match[0];
      const chainRegex = new RegExp(
        `if\\s*\\(block\\.chainid\\s*==\\s*${chainId}\\)\\s*return\\s+([^;]+);`,
        "m"
      );
      const chainMatch = funcBody.match(chainRegex);
      if (!chainMatch) return null;
      const addrStr = chainMatch[1].trim();
      // If it's address(0), return null to allow override
      if (addrStr === "address(0)") return null;
      return addrStr;
    }

    // Helper to build function body for a given function name from contract key
    function buildFunctionBody(functionName, contractKey) {
      const lines = [];
      lines.push(
        `    function ${functionName}() internal view returns (address) {`
      );
      // Write deterministic order: 97 (BSC testnet), 56 (BSC mainnet), 84532 (Base Sepolia), 8453 (Base Mainnet)
      const ORDER = [97, 56, 84532, 8453];
      for (const chainId of ORDER) {
        const raw = (chainIdToAddresses.get(chainId) || {})[contractKey];
        const addr = toChecksumAddress(raw);
        if (addr) {
          // Use address from deployments
          lines.push(
            `        if (block.chainid == ${chainId}) return ${addr};`
          );
        } else {
          // Preserve existing address if it exists and is not address(0)
          const existing = extractExistingAddress(functionName, chainId);
          if (existing) {
            lines.push(
              `        if (block.chainid == ${chainId}) return ${existing};`
            );
          } else {
            lines.push(
              `        if (block.chainid == ${chainId}) return address(0);`
            );
          }
        }
      }
      lines.push("");
      lines.push("        revert UnsupportedChain(block.chainid);");
      lines.push("    }");
      return lines.join("\n");
    }

    // Replace each mapped function if it exists
    for (const [contractKey, functionName] of Object.entries(
      CONTRACT_TO_FUNCTION
    )) {
      const funcRegex = new RegExp(
        `^\\s*function\\s+${functionName}\\(\\)\\s+internal\\s+view\\s+returns\\s*\\(address\\)\\s*\\{[\\s\\S]*?\\}`,
        "m"
      );
      if (funcRegex.test(updated)) {
        const replacement = buildFunctionBody(functionName, contractKey);
        updated = updated.replace(funcRegex, "\n" + replacement);
      }
    }

    if (updated !== current) {
      fs.writeFileSync(networkAddressesPath, updated, "utf8");
      return true;
    } else {
      return false;
    }
  } catch (e) {
    console.error("[export] Failed to update NetworkAddresses.sol:", e.message);
    return false;
  }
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
  // Update NetworkAddresses.sol after addresses are written
  const updatedNA = updateNetworkAddresses({ outputDir });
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
    `[export] ok: abis=${exportedAbis.length} addresses_files=${writtenAddresses.length} network_addresses_updated=${updatedNA}`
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
