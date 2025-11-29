const { ethers } = require("hardhat");

async function main() {
  console.log("Configuring PULSE token address...\n");

  // Contract addresses
  const DAPP_PROXY = process.env.DAPP_PROXY || "0xBBF4c391478f4aDfC550C19a7121a5B055048FAd";
  const POLL_PROXY = process.env.POLL_PROXY || "0x23044915b2922847950737c8dF5fCCaebCFe6ECe";
  const TREASURY_PROXY = process.env.TREASURY_PROXY || process.env.TREASURY_ADDRESS;
  const PULSE_TOKEN = process.env.PULSE_TOKEN || "0x25718cf963455f09081EA27C5DfAd6CE4CF4292C";

  const [signer] = await ethers.getSigners();
  console.log(`Signer address: ${signer.address}\n`);

  console.log("Configuration:");
  console.log(`  DAPP_PROXY: ${DAPP_PROXY}`);
  console.log(`  POLL_PROXY: ${POLL_PROXY}`);
  console.log(`  TREASURY_PROXY: ${TREASURY_PROXY || "Not set"}`);
  console.log(`  PULSE_TOKEN: ${PULSE_TOKEN}`);
  console.log("");

  // Check ownership first
  const poll = await ethers.getContractAt("PolyPuls3Poll", POLL_PROXY);
  const dapp = await ethers.getContractAt("PolyPuls3Dapp", DAPP_PROXY);

  try {
    const pollOwner = await poll.owner();
    const dappOwner = await dapp.owner();
    console.log(`Poll contract owner: ${pollOwner}`);
    console.log(`Dapp contract owner: ${dappOwner}`);
    console.log("");

    if (pollOwner.toLowerCase() !== signer.address.toLowerCase()) {
      console.log(`WARNING: You (${signer.address}) are not the owner of Poll contract!`);
    }
    if (dappOwner.toLowerCase() !== signer.address.toLowerCase()) {
      console.log(`WARNING: You (${signer.address}) are not the owner of Dapp contract!`);
    }
  } catch (error) {
    console.log(`Could not check ownership: ${error.message}`);
  }

  // Set PULSE token directly on Poll contract
  console.log("\nSetting PULSE token on PolyPuls3Poll...");
  try {
    const tx1 = await poll.setPulseToken(PULSE_TOKEN);
    await tx1.wait();
    console.log(`✓ PULSE token set on Poll. TX: ${tx1.hash}`);

    // Verify
    const pulseTokenAddress = await poll.pulseToken();
    console.log(`  Verified PULSE token address: ${pulseTokenAddress}`);
  } catch (error) {
    console.error(`✗ Failed to set PULSE token on Poll: ${error.message}`);
  }

  // Set PULSE token on Treasury if address is provided
  if (TREASURY_PROXY) {
    console.log("\nSetting PULSE token on Treasury...");
    const treasury = await ethers.getContractAt("Treasury", TREASURY_PROXY);

    try {
      const treasuryOwner = await treasury.owner();
      console.log(`Treasury contract owner: ${treasuryOwner}`);
    } catch (e) {
      console.log(`Could not get Treasury owner: ${e.message}`);
    }

    // Check if setPulseToken function exists by checking if we can encode the call
    try {
      const iface = treasury.interface;
      const hasFunction = iface.getFunction("setPulseToken") !== null;
      console.log(`Treasury has setPulseToken function: ${hasFunction}`);
    } catch (e) {
      console.log(`Could not check for setPulseToken: ${e.message}`);
    }

    // Check if PULSE token is a valid contract
    try {
      const pulseCode = await ethers.provider.getCode(PULSE_TOKEN);
      console.log(`PULSE token has code: ${pulseCode.length > 2}`);
      if (pulseCode.length <= 2) {
        console.log("WARNING: PULSE token address has no contract code!");
      }
    } catch (e) {
      console.log(`Could not check PULSE token: ${e.message}`);
    }

    // Check current pulseToken value in Treasury
    try {
      const currentPulse = await treasury.pulseToken();
      console.log(`Current Treasury pulseToken: ${currentPulse}`);
    } catch (e) {
      console.log(`Could not read pulseToken (might not exist in old impl): ${e.message}`);
    }

    // Try static call first
    try {
      await treasury.setPulseToken.staticCall(PULSE_TOKEN);
      console.log("Static call succeeded, executing transaction...");

      const tx2 = await treasury.setPulseToken(PULSE_TOKEN);
      await tx2.wait();
      console.log(`✓ PULSE token set on Treasury. TX: ${tx2.hash}`);

      // Verify
      const treasuryPulseToken = await treasury.pulseToken();
      console.log(`  Verified PULSE token address: ${treasuryPulseToken}`);
    } catch (error) {
      console.error(`✗ Failed to set PULSE token on Treasury: ${error.message}`);
      if (error.data) {
        console.error(`  Error data: ${error.data}`);
      }
      if (error.reason) {
        console.error(`  Reason: ${error.reason}`);
      }

      // Check if maybe the implementation doesn't have the function
      console.log("\nChecking Treasury implementation...");
      try {
        const implSlot = "0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc";
        const implAddress = await ethers.provider.getStorage(TREASURY_PROXY, implSlot);
        console.log(`  Implementation address: 0x${implAddress.slice(-40)}`);
      } catch (e) {
        console.log(`  Could not get implementation: ${e.message}`);
      }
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
