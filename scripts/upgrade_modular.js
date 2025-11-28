const { ethers, upgrades } = require("hardhat");
const fs = require("fs");
const path = require("path");

// Clean stale implementation references from manifest
function cleanManifest() {
  const manifestPath = path.join(__dirname, "../.openzeppelin/unknown-80002.json");

  if (!fs.existsSync(manifestPath)) {
    console.log("No manifest file found, skipping cleanup");
    return;
  }

  try {
    const manifest = JSON.parse(fs.readFileSync(manifestPath, "utf8"));

    // Keep only the proxies we care about
    const KNOWN_PROXIES = [
      "0x23044915b2922847950737c8dF5fCCaebCFe6ECe", // Poll
      "0x30924935b734EEE64B8f6CA4644d77e2E40DC4A9", // Survey
      "0xe9ef5cAA2DC556a62d82A79A9f27d2E4f6CCc0f9", // Project
      "0xBBF4c391478f4aDfC550C19a7121a5B055048FAd", // Dapp
    ].map(a => a.toLowerCase());

    // Create a clean manifest with just the proxy addresses
    const cleanedManifest = {
      manifestVersion: manifest.manifestVersion || "3.2",
      proxies: KNOWN_PROXIES.map(addr => ({
        address: addr,
        kind: "uups"
      })),
      impls: {} // Clear all implementation references - they'll be re-registered
    };

    // Backup original manifest
    const backupPath = manifestPath.replace(".json", `.backup-${Date.now()}.json`);
    fs.writeFileSync(backupPath, JSON.stringify(manifest, null, 2));
    console.log(`Backed up manifest to ${backupPath}`);

    // Write cleaned manifest
    fs.writeFileSync(manifestPath, JSON.stringify(cleanedManifest, null, 2));
    console.log("Cleaned manifest - removed stale implementation references\n");
  } catch (error) {
    console.log(`Warning: Could not clean manifest: ${error.message}`);
  }
}

async function safeUpgrade(proxyAddress, contractFactory, contractName) {
  console.log(`  Attempting upgrade for ${contractName}...`);

  // First, always try to force import to ensure manifest is in sync
  try {
    await upgrades.forceImport(proxyAddress, contractFactory, { kind: "uups" });
    console.log(`  Force import successful for ${contractName}`);
  } catch (importError) {
    const msg = importError.message || "";
    if (msg.includes("already been used") || msg.includes("already registered") || msg.includes("already imported")) {
      console.log(`  ${contractName} already registered in manifest`);
    } else {
      console.log(`  Force import note: ${msg}`);
    }
  }

  // Now perform the upgrade
  const upgraded = await upgrades.upgradeProxy(proxyAddress, contractFactory);
  await upgraded.waitForDeployment();
  return upgraded;
}

async function main() {
  console.log("Starting modular contract upgrades...\n");

  // Clean manifest before starting
  cleanManifest();

  // Get proxy addresses
  const POLL_PROXY = process.env.POLL_PROXY || "0x23044915b2922847950737c8dF5fCCaebCFe6ECe";
  const SURVEY_PROXY = process.env.SURVEY_PROXY || "0x30924935b734EEE64B8f6CA4644d77e2E40DC4A9";
  const PROJECT_PROXY = process.env.PROJECT_PROXY || "0xe9ef5cAA2DC556a62d82A79A9f27d2E4f6CCc0f9";
  const DAPP_PROXY = process.env.DAPP_PROXY || "0xBBF4c391478f4aDfC550C19a7121a5B055048FAd";

  // Upgrade PolyPuls3Poll
  console.log(`Upgrading PolyPuls3Poll at ${POLL_PROXY}...`);
  const PolyPuls3Poll = await ethers.getContractFactory("PolyPuls3Poll");
  await safeUpgrade(POLL_PROXY, PolyPuls3Poll, "PolyPuls3Poll");
  const pollImpl = await upgrades.erc1967.getImplementationAddress(POLL_PROXY);
  console.log(`✓ PolyPuls3Poll upgraded`);
  console.log(`  Proxy: ${POLL_PROXY}`);
  console.log(`  New Implementation: ${pollImpl}\n`);

  // Upgrade PolyPuls3Survey
  console.log(`Upgrading PolyPuls3Survey at ${SURVEY_PROXY}...`);
  const PolyPuls3Survey = await ethers.getContractFactory("PolyPuls3Survey");
  await safeUpgrade(SURVEY_PROXY, PolyPuls3Survey, "PolyPuls3Survey");
  const surveyImpl = await upgrades.erc1967.getImplementationAddress(SURVEY_PROXY);
  console.log(`✓ PolyPuls3Survey upgraded`);
  console.log(`  Proxy: ${SURVEY_PROXY}`);
  console.log(`  New Implementation: ${surveyImpl}\n`);

  // Upgrade PolyPuls3Project
  console.log(`Upgrading PolyPuls3Project at ${PROJECT_PROXY}...`);
  const PolyPuls3Project = await ethers.getContractFactory("PolyPuls3Project");
  await safeUpgrade(PROJECT_PROXY, PolyPuls3Project, "PolyPuls3Project");
  const projectImpl = await upgrades.erc1967.getImplementationAddress(PROJECT_PROXY);
  console.log(`✓ PolyPuls3Project upgraded`);
  console.log(`  Proxy: ${PROJECT_PROXY}`);
  console.log(`  New Implementation: ${projectImpl}\n`);

  // Upgrade PolyPuls3Dapp
  console.log(`Upgrading PolyPuls3Dapp at ${DAPP_PROXY}...`);
  const PolyPuls3Dapp = await ethers.getContractFactory("PolyPuls3Dapp");
  await safeUpgrade(DAPP_PROXY, PolyPuls3Dapp, "PolyPuls3Dapp");
  const dappImpl = await upgrades.erc1967.getImplementationAddress(DAPP_PROXY);
  console.log(`✓ PolyPuls3Dapp upgraded`);
  console.log(`  Proxy: ${DAPP_PROXY}`);
  console.log(`  New Implementation: ${dappImpl}\n`);

  console.log("=".repeat(50));
  console.log("All contracts upgraded successfully!");
  console.log("=".repeat(50));
  console.log("\nProxy addresses (unchanged):");
  console.log(`  PolyPuls3Poll:    ${POLL_PROXY}`);
  console.log(`  PolyPuls3Survey:  ${SURVEY_PROXY}`);
  console.log(`  PolyPuls3Project: ${PROJECT_PROXY}`);
  console.log(`  PolyPuls3Dapp:    ${DAPP_PROXY}`);
  console.log("\nNew Implementation addresses:");
  console.log(`  PolyPuls3Poll:    ${pollImpl}`);
  console.log(`  PolyPuls3Survey:  ${surveyImpl}`);
  console.log(`  PolyPuls3Project: ${projectImpl}`);
  console.log(`  PolyPuls3Dapp:    ${dappImpl}`);
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
