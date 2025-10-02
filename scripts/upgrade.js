const { ethers, upgrades } = require("hardhat");

async function main() {
  // Replace with your deployed proxy address
  const PROXY_ADDRESS = process.env.PROXY_ADDRESS || "";

  if (!PROXY_ADDRESS) {
    console.error("Error: PROXY_ADDRESS not set in environment variables");
    console.log("Usage: PROXY_ADDRESS=0x... npx hardhat run scripts/upgrade.js --network <network>");
    process.exit(1);
  }

  console.log(`Upgrading PolyPuls3 at proxy address: ${PROXY_ADDRESS}`);

  const PolyPuls3V2 = await ethers.getContractFactory("PolyPuls3");
  const upgraded = await upgrades.upgradeProxy(PROXY_ADDRESS, PolyPuls3V2);

  await upgraded.waitForDeployment();

  const newImplementationAddress = await upgrades.erc1967.getImplementationAddress(PROXY_ADDRESS);

  console.log(`PolyPuls3 upgraded successfully!`);
  console.log(`Proxy address (unchanged): ${PROXY_ADDRESS}`);
  console.log(`New Implementation address: ${newImplementationAddress}`);
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
