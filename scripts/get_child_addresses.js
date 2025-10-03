const { ethers } = require("hardhat");

async function main() {
  const dappAddress = "0xBBF4c391478f4aDfC550C19a7121a5B055048FAd";
  
  const dapp = await ethers.getContractAt("PolyPuls3Dapp", dappAddress);
  
  const pollAddress = await dapp.pollContract();
  const surveyAddress = await dapp.surveyContract();
  const projectAddress = await dapp.projectContract();
  
  console.log("\n=== Child Contract Addresses ===");
  console.log(`Poll Contract: ${pollAddress}`);
  console.log(`Survey Contract: ${surveyAddress}`);
  console.log(`Project Contract: ${projectAddress}`);
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
