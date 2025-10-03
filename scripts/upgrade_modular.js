const { ethers, upgrades } = require("hardhat");

async function main() {
  console.log("Starting modular contract upgrades...\n");

  // Get proxy addresses from .openzeppelin file or environment variables
  const POLL_PROXY = process.env.POLL_PROXY || "0x23044915b2922847950737c8dF5fCCaebCFe6ECe";
  const SURVEY_PROXY = process.env.SURVEY_PROXY || "0x30924935b734EEE64B8f6CA4644d77e2E40DC4A9";
  const PROJECT_PROXY = process.env.PROJECT_PROXY || "0xe9ef5cAA2DC556a62d82A79A9f27d2E4f6CCc0f9";
  const DAPP_PROXY = process.env.DAPP_PROXY || "0xBBF4c391478f4aDfC550C19a7121a5B055048FAd";

  // Upgrade PolyPuls3Poll
  console.log(`Upgrading PolyPuls3Poll at ${POLL_PROXY}...`);
  const PolyPuls3Poll = await ethers.getContractFactory("PolyPuls3Poll");
  const pollUpgraded = await upgrades.upgradeProxy(POLL_PROXY, PolyPuls3Poll);
  await pollUpgraded.waitForDeployment();
  const pollImpl = await upgrades.erc1967.getImplementationAddress(POLL_PROXY);
  console.log(`✓ PolyPuls3Poll upgraded`);
  console.log(`  Proxy: ${POLL_PROXY}`);
  console.log(`  New Implementation: ${pollImpl}\n`);

  // Upgrade PolyPuls3Survey
  console.log(`Upgrading PolyPuls3Survey at ${SURVEY_PROXY}...`);
  const PolyPuls3Survey = await ethers.getContractFactory("PolyPuls3Survey");
  const surveyUpgraded = await upgrades.upgradeProxy(SURVEY_PROXY, PolyPuls3Survey);
  await surveyUpgraded.waitForDeployment();
  const surveyImpl = await upgrades.erc1967.getImplementationAddress(SURVEY_PROXY);
  console.log(`✓ PolyPuls3Survey upgraded`);
  console.log(`  Proxy: ${SURVEY_PROXY}`);
  console.log(`  New Implementation: ${surveyImpl}\n`);

  // Upgrade PolyPuls3Project
  console.log(`Upgrading PolyPuls3Project at ${PROJECT_PROXY}...`);
  const PolyPuls3Project = await ethers.getContractFactory("PolyPuls3Project");
  const projectUpgraded = await upgrades.upgradeProxy(PROJECT_PROXY, PolyPuls3Project);
  await projectUpgraded.waitForDeployment();
  const projectImpl = await upgrades.erc1967.getImplementationAddress(PROJECT_PROXY);
  console.log(`✓ PolyPuls3Project upgraded`);
  console.log(`  Proxy: ${PROJECT_PROXY}`);
  console.log(`  New Implementation: ${projectImpl}\n`);

  // Upgrade PolyPuls3Dapp
  console.log(`Upgrading PolyPuls3Dapp at ${DAPP_PROXY}...`);
  const PolyPuls3Dapp = await ethers.getContractFactory("PolyPuls3Dapp");
  const dappUpgraded = await upgrades.upgradeProxy(DAPP_PROXY, PolyPuls3Dapp);
  await dappUpgraded.waitForDeployment();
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
