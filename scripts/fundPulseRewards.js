const hre = require("hardhat");

async function main() {
  const [deployer] = await hre.ethers.getSigners();
  console.log("Funding PulseRewards with account:", deployer.address);

  // Contract addresses (Polygon Amoy)
  const PULSE_REWARDS_ADDRESS = "0x4313f201aF2aAE4f6F1f5678362B41573aC4978F";
  const PULSE_TOKEN_ADDRESS = "0x25718cf963455f09081EA27C5DfAd6CE4CF4292C";

  console.log("\nContract Addresses:");
  console.log("PulseRewards:", PULSE_REWARDS_ADDRESS);
  console.log("PulseToken:", PULSE_TOKEN_ADDRESS);

  // Get contract instances
  const pulseToken = await hre.ethers.getContractAt("IERC20", PULSE_TOKEN_ADDRESS);

  // Check current balances
  const deployerPulseBalance = await pulseToken.balanceOf(deployer.address);
  const rewardsContractBalance = await pulseToken.balanceOf(PULSE_REWARDS_ADDRESS);

  console.log("\n--- Current Balances ---");
  console.log("Your PULSE balance:", hre.ethers.formatUnits(deployerPulseBalance, 18));
  console.log("PulseRewards contract PULSE:", hre.ethers.formatUnits(rewardsContractBalance, 18));

  // ============ CONFIGURE AMOUNT HERE ============
  // 10,000 PULSE for testing
  // At 100 points per PULSE, this allows 1,000,000 points worth of claims
  const pulseAmountToDeposit = hre.ethers.parseUnits("10000", 18);
  // ================================================

  console.log("\n--- Amount to Deposit ---");
  console.log("PULSE to deposit:", hre.ethers.formatUnits(pulseAmountToDeposit, 18));

  // Check if deployer has enough balance
  if (deployerPulseBalance < pulseAmountToDeposit) {
    console.log("\n⚠️  Insufficient PULSE balance!");
    console.log("Required:", hre.ethers.formatUnits(pulseAmountToDeposit, 18));
    console.log("Available:", hre.ethers.formatUnits(deployerPulseBalance, 18));
    process.exit(1);
  }

  // Transfer PULSE to the rewards contract
  console.log("\n1. Transferring PULSE to PulseRewards contract...");
  const transferTx = await pulseToken.transfer(PULSE_REWARDS_ADDRESS, pulseAmountToDeposit);
  await transferTx.wait();
  console.log("   Transfer complete! Tx:", transferTx.hash);

  // Check final balances
  const finalDeployerBalance = await pulseToken.balanceOf(deployer.address);
  const finalContractBalance = await pulseToken.balanceOf(PULSE_REWARDS_ADDRESS);

  console.log("\n--- Final Balances ---");
  console.log("Your PULSE balance:", hre.ethers.formatUnits(finalDeployerBalance, 18));
  console.log("PulseRewards contract PULSE:", hre.ethers.formatUnits(finalContractBalance, 18));

  console.log("\n✅ PulseRewards contract funded successfully!");
  console.log("\n--- Reward Capacity ---");
  console.log("At 100 points per PULSE:");
  console.log("- Total points redeemable:", Number(hre.ethers.formatUnits(finalContractBalance, 18)) * 100);
  console.log("- Max single claim: 1000 PULSE (100,000 points)");
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
