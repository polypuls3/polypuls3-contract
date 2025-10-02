const { ethers, upgrades } = require("hardhat");

async function main() {
  console.log("Deploying PolyPuls3 upgradeable contract...");

  const PolyPuls3 = await ethers.getContractFactory("PolyPuls3");
  const polyPuls3 = await upgrades.deployProxy(PolyPuls3, [], {
    initializer: "initialize",
    kind: "uups",
  });

  await polyPuls3.waitForDeployment();

  const proxyAddress = await polyPuls3.getAddress();
  const implementationAddress = await upgrades.erc1967.getImplementationAddress(proxyAddress);

  console.log(`PolyPuls3 Proxy deployed to: ${proxyAddress}`);
  console.log(`PolyPuls3 Implementation deployed to: ${implementationAddress}`);
  console.log("\nSave the Proxy address to interact with the contract.");
  console.log("The Implementation address is for reference only.");
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
