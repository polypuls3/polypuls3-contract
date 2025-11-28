const { ethers, upgrades } = require("hardhat");

async function main() {
  console.log("Starting Treasury contract upgrade...\n");

  // Get Treasury proxy address from environment variable or use default
  const TREASURY_PROXY = process.env.TREASURY_PROXY || "0x0000000000000000000000000000000000000000";

  if (TREASURY_PROXY === "0x0000000000000000000000000000000000000000") {
    console.error("ERROR: Please set TREASURY_PROXY environment variable");
    console.log("Example: TREASURY_PROXY=0x... npm run upgrade-treasury");
    process.exit(1);
  }

  // Upgrade Treasury
  console.log(`Upgrading Treasury at ${TREASURY_PROXY}...`);
  const Treasury = await ethers.getContractFactory("Treasury");
  const treasuryUpgraded = await upgrades.upgradeProxy(TREASURY_PROXY, Treasury);
  await treasuryUpgraded.waitForDeployment();
  const treasuryImpl = await upgrades.erc1967.getImplementationAddress(TREASURY_PROXY);
  console.log(`✓ Treasury upgraded`);
  console.log(`  Proxy: ${TREASURY_PROXY}`);
  console.log(`  New Implementation: ${treasuryImpl}\n`);

  console.log("=".repeat(50));
  console.log("Treasury contract upgraded successfully!");
  console.log("=".repeat(50));

  console.log("\n=== Next Steps ===");
  console.log("1. Set PULSE token address in Treasury:");
  console.log(`   npx hardhat console --network polygonAmoy`);
  console.log(`   > const treasury = await ethers.getContractAt("Treasury", "${TREASURY_PROXY}")`);
  console.log(`   > await treasury.setPulseToken("0x25718cf963455f09081EA27C5DfAd6CE4CF4292C")`);
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
