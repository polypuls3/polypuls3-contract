const { ethers, upgrades } = require("hardhat");

async function main() {
  console.log("Starting Treasury contract upgrade...\n");

  // Get Treasury proxy address from environment variable or .env
  const TREASURY_PROXY = process.env.TREASURY_PROXY || process.env.TREASURY_ADDRESS || "0xe6e08972043B31597c27feD13c5B3093ff019a7A";

  console.log(`Upgrading Treasury at ${TREASURY_PROXY}...`);
  const Treasury = await ethers.getContractFactory("Treasury");

  // Get current implementation before upgrade
  const oldImpl = await upgrades.erc1967.getImplementationAddress(TREASURY_PROXY);
  console.log(`  Current implementation: ${oldImpl}`);

  // Force import first to ensure manifest is in sync
  try {
    await upgrades.forceImport(TREASURY_PROXY, Treasury, { kind: "uups" });
    console.log("  Force import successful for Treasury");
  } catch (importError) {
    const msg = importError.message || "";
    if (msg.includes("already been used") || msg.includes("already registered") || msg.includes("already imported")) {
      console.log("  Treasury already registered in manifest");
    } else {
      console.log(`  Force import note: ${msg}`);
    }
  }

  // Upgrade Treasury with redeployImplementation option to force new deployment
  const treasuryUpgraded = await upgrades.upgradeProxy(TREASURY_PROXY, Treasury, {
    redeployImplementation: 'always'
  });
  await treasuryUpgraded.waitForDeployment();
  const treasuryImpl = await upgrades.erc1967.getImplementationAddress(TREASURY_PROXY);
  console.log(`✓ Treasury upgraded`);
  console.log(`  Proxy: ${TREASURY_PROXY}`);
  console.log(`  New Implementation: ${treasuryImpl}`);

  if (oldImpl.toLowerCase() === treasuryImpl.toLowerCase()) {
    console.log(`  WARNING: Implementation address unchanged!`);
  } else {
    console.log(`  Implementation changed from ${oldImpl} to ${treasuryImpl}`);
  }

  console.log("=".repeat(50));
  console.log("Treasury contract upgraded successfully!");
  console.log("=".repeat(50));

  console.log("\n=== Next Steps ===");
  console.log("Run: npm run configure-pulse");
  console.log("(Make sure TREASURY_PROXY is set in .env)");
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
