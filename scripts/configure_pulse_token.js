const { ethers } = require("hardhat");

async function main() {
  console.log("Configuring PULSE token address...\n");

  // Contract addresses
  const DAPP_PROXY = process.env.DAPP_PROXY || "0xBBF4c391478f4aDfC550C19a7121a5B055048FAd";
  const TREASURY_PROXY = process.env.TREASURY_PROXY;
  const PULSE_TOKEN = process.env.PULSE_TOKEN || "0x25718cf963455f09081EA27C5DfAd6CE4CF4292C";

  console.log("Configuration:");
  console.log(`  DAPP_PROXY: ${DAPP_PROXY}`);
  console.log(`  TREASURY_PROXY: ${TREASURY_PROXY || "Not set"}`);
  console.log(`  PULSE_TOKEN: ${PULSE_TOKEN}`);
  console.log("");

  // Get contract instances
  const dapp = await ethers.getContractAt("PolyPuls3Dapp", DAPP_PROXY);

  // Set PULSE token on Dapp (which forwards to Poll contract)
  console.log("Setting PULSE token on PolyPuls3Dapp...");
  try {
    const tx1 = await dapp.setPulseToken(PULSE_TOKEN);
    await tx1.wait();
    console.log(`✓ PULSE token set on Dapp. TX: ${tx1.hash}`);
  } catch (error) {
    console.error(`✗ Failed to set PULSE token on Dapp: ${error.message}`);
  }

  // Verify it was set correctly
  try {
    const pulseTokenAddress = await dapp.getPulseToken();
    console.log(`  Verified PULSE token address: ${pulseTokenAddress}`);
  } catch (error) {
    console.log(`  Could not verify: ${error.message}`);
  }

  // Set PULSE token on Treasury if address is provided
  if (TREASURY_PROXY) {
    console.log("\nSetting PULSE token on Treasury...");
    try {
      const treasury = await ethers.getContractAt("Treasury", TREASURY_PROXY);
      const tx2 = await treasury.setPulseToken(PULSE_TOKEN);
      await tx2.wait();
      console.log(`✓ PULSE token set on Treasury. TX: ${tx2.hash}`);

      // Verify
      const treasuryPulseToken = await treasury.pulseToken();
      console.log(`  Verified PULSE token address: ${treasuryPulseToken}`);
    } catch (error) {
      console.error(`✗ Failed to set PULSE token on Treasury: ${error.message}`);
    }
  } else {
    console.log("\nSkipping Treasury configuration (TREASURY_PROXY not set)");
  }

  console.log("\n" + "=".repeat(50));
  console.log("Configuration complete!");
  console.log("=".repeat(50));
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
