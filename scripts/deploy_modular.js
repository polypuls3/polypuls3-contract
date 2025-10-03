const { ethers, upgrades } = require("hardhat");

async function main() {
  console.log("Deploying PolyPuls3 modular contracts...");

  // Deploy Poll contract
  console.log("\n1. Deploying PolyPuls3Poll...");
  const PolyPuls3Poll = await ethers.getContractFactory("PolyPuls3Poll");
  const pollContract = await upgrades.deployProxy(PolyPuls3Poll, [], {
    initializer: "initialize",
    kind: "uups",
  });
  await pollContract.waitForDeployment();
  const pollAddress = await pollContract.getAddress();
  console.log(`PolyPuls3Poll deployed to: ${pollAddress}`);

  // Deploy Survey contract
  console.log("\n2. Deploying PolyPuls3Survey...");
  const PolyPuls3Survey = await ethers.getContractFactory("PolyPuls3Survey");
  const surveyContract = await upgrades.deployProxy(PolyPuls3Survey, [], {
    initializer: "initialize",
    kind: "uups",
  });
  await surveyContract.waitForDeployment();
  const surveyAddress = await surveyContract.getAddress();
  console.log(`PolyPuls3Survey deployed to: ${surveyAddress}`);

  // Deploy Project contract
  console.log("\n3. Deploying PolyPuls3Project...");
  const PolyPuls3Project = await ethers.getContractFactory("PolyPuls3Project");
  const projectContract = await upgrades.deployProxy(PolyPuls3Project, [], {
    initializer: "initialize",
    kind: "uups",
  });
  await projectContract.waitForDeployment();
  const projectAddress = await projectContract.getAddress();
  console.log(`PolyPuls3Project deployed to: ${projectAddress}`);

  // Deploy main Dapp contract
  console.log("\n4. Deploying PolyPuls3Dapp...");
  const PolyPuls3Dapp = await ethers.getContractFactory("PolyPuls3Dapp");
  const dappContract = await upgrades.deployProxy(
    PolyPuls3Dapp,
    [pollAddress, surveyAddress, projectAddress],
    {
      initializer: "initialize",
      kind: "uups",
    }
  );
  await dappContract.waitForDeployment();
  const dappAddress = await dappContract.getAddress();
  const implementationAddress = await upgrades.erc1967.getImplementationAddress(dappAddress);

  console.log("\n=== Deployment Summary ===");
  console.log(`PolyPuls3Poll: ${pollAddress}`);
  console.log(`PolyPuls3Survey: ${surveyAddress}`);
  console.log(`PolyPuls3Project: ${projectAddress}`);
  console.log(`PolyPuls3Dapp Proxy: ${dappAddress}`);
  console.log(`PolyPuls3Dapp Implementation: ${implementationAddress}`);

  console.log("\n=== Frontend Configuration ===");
  console.log(`Update NEXT_PUBLIC_POLYPULS3_CONTRACT_ADDRESS to: ${dappAddress}`);
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
