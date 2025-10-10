const { ethers } = require("hardhat");

async function main() {
  console.log("Configuring platform fee settings...\n");

  // Get addresses from environment variables
  const POLL_PROXY = process.env.POLL_PROXY || "0x23044915b2922847950737c8dF5fCCaebCFe6ECe";
  const TREASURY_ADDRESS = process.env.TREASURY_ADDRESS;
  const PLATFORM_FEE = process.env.PLATFORM_FEE || "1000"; // Default 10% (1000 basis points)

  if (!TREASURY_ADDRESS) {
    console.error("Error: TREASURY_ADDRESS environment variable is required!");
    console.error("Usage: TREASURY_ADDRESS=0x... npx hardhat run scripts/configure_platform_fee.js --network polygonAmoy");
    process.exit(1);
  }

  console.log("Configuration:");
  console.log(`  PolyPuls3Poll: ${POLL_PROXY}`);
  console.log(`  Treasury: ${TREASURY_ADDRESS}`);
  console.log(`  Platform Fee: ${PLATFORM_FEE} basis points (${parseInt(PLATFORM_FEE) / 100}%)\n`);

  // Get the Poll contract directly
  const pollContract = await ethers.getContractAt("PolyPuls3Poll", POLL_PROXY);

  // Check current settings
  console.log("Checking current settings...");
  try {
    const currentTreasury = await pollContract.treasuryAddress();
    const currentFee = await pollContract.platformFeePercentage();
    console.log(`  Current Treasury: ${currentTreasury}`);
    console.log(`  Current Fee: ${currentFee} basis points (${parseInt(currentFee) / 100}%)\n`);
  } catch (error) {
    console.log("  (Unable to read current settings - this is expected for first-time setup)\n");
  }

  // Update platform fee first (initialize to 10% if not set)
  console.log("Setting platform fee...");
  const setFeeTx = await pollContract.updatePlatformFee(PLATFORM_FEE);
  await setFeeTx.wait();
  console.log("✓ Platform fee updated");
  console.log(`  Transaction hash: ${setFeeTx.hash}\n`);

  // Update treasury address
  console.log("Setting treasury address...");
  const setTreasuryTx = await pollContract.updateTreasuryAddress(TREASURY_ADDRESS);
  await setTreasuryTx.wait();
  console.log("✓ Treasury address updated");
  console.log(`  Transaction hash: ${setTreasuryTx.hash}\n`);

  // Verify settings
  console.log("Verifying new settings...");
  const newTreasury = await pollContract.treasuryAddress();
  const newFee = await pollContract.platformFeePercentage();
  console.log(`  New Treasury: ${newTreasury}`);
  console.log(`  New Fee: ${newFee} basis points (${parseInt(newFee) / 100}%)\n`);

  console.log("=".repeat(50));
  console.log("Configuration complete!");
  console.log("=".repeat(50));
  console.log("\nPlatform fee system is now active:");
  console.log(`  • ${parseInt(newFee) / 100}% of poll creation funds will be held as platform fee`);
  console.log(`  • ${100 - parseInt(newFee) / 100}% will go to the reward pool`);
  console.log(`  • Fees will be transferred to treasury when polls are closed`);
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
