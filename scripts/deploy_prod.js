const { ethers } = require("hardhat");

async function main() {
  console.log("Deploying PolyPuls3 contract...");

  // Deploy all contracts
  const polyPuls3Contract = await ethers.deployContract("PolyPuls3");
  await polyPuls3Contract.waitForDeployment();

  const address = await polyPuls3Contract.getAddress();
  console.log(`PolyPuls3 deployed to: ${address}`);
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
