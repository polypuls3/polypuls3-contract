const { ethers, upgrades } = require("hardhat");

async function main() {
  console.log("Deploying Treasury contract...\n");

  // Deploy Treasury contract
  console.log("Deploying Treasury...");
  const Treasury = await ethers.getContractFactory("Treasury");
  const treasury = await upgrades.deployProxy(Treasury, [], {
    initializer: "initialize",
    kind: "uups",
  });
  await treasury.waitForDeployment();
  const treasuryAddress = await treasury.getAddress();
  const implementationAddress = await upgrades.erc1967.getImplementationAddress(treasuryAddress);

  console.log("\n=== Deployment Summary ===");
  console.log(`Treasury Proxy: ${treasuryAddress}`);
  console.log(`Treasury Implementation: ${implementationAddress}`);

  console.log("\n=== Next Steps ===");
  console.log("1. Run configuration script to set treasury address in PolyPuls3Poll:");
  console.log(`   TREASURY_ADDRESS=${treasuryAddress} npx hardhat run scripts/configure_platform_fee.js --network polygon-amoy`);
  console.log("\n2. Update your .env or environment variables:");
  console.log(`   TREASURY_ADDRESS=${treasuryAddress}`);
  console.log("\n3. Verify the contract on PolygonScan (optional):");
  console.log(`   npx hardhat verify --network polygon-amoy ${treasuryAddress}`);
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
