const { ethers } = require("hardhat");

async function main() {
  const TREASURY = "0xe6e08972043B31597c27feD13c5B3093ff019a7A";
  const PULSE_TOKEN = "0x25718cf963455f09081EA27C5DfAd6CE4CF4292C";

  console.log("Debugging Treasury contract...\n");

  // Read storage slots directly
  console.log("Storage slots:");
  for (let i = 0; i < 10; i++) {
    const slot = await ethers.provider.getStorage(TREASURY, i);
    console.log(`  Slot ${i}: ${slot}`);
  }

  // Try calling with raw transaction data
  console.log("\nTrying raw call to setPulseToken...");
  const iface = new ethers.Interface([
    "function setPulseToken(address _pulseToken)"
  ]);
  const data = iface.encodeFunctionData("setPulseToken", [PULSE_TOKEN]);
  console.log(`  Encoded data: ${data}`);

  // Try eth_call to see what happens
  try {
    const [signer] = await ethers.getSigners();
    const result = await ethers.provider.call({
      to: TREASURY,
      from: signer.address,
      data: data
    });
    console.log(`  eth_call result: ${result}`);
  } catch (error) {
    console.log(`  eth_call error: ${error.message}`);
    if (error.data) {
      console.log(`  Error data: ${error.data}`);
    }
  }

  // Verify PULSE token is set
  console.log("\nVerifying PULSE token on Treasury...");
  try {
    const treasury = await ethers.getContractAt("Treasury", TREASURY);
    const pulseToken = await treasury.pulseToken();
    console.log(`  Treasury PULSE token: ${pulseToken}`);
    if (pulseToken.toLowerCase() === PULSE_TOKEN.toLowerCase()) {
      console.log("  ✓ PULSE token configured correctly!");
    }
  } catch (error) {
    console.log(`  Error reading pulseToken: ${error.message}`);
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
