const { ethers, upgrades } = require("hardhat");

async function main() {
  const [deployer] = await ethers.getSigners();
  console.log("Deploying PulseRewards with account:", deployer.address);

  const balance = await ethers.provider.getBalance(deployer.address);
  console.log("Account balance:", ethers.formatEther(balance), "ETH");

  // Configuration
  // PULSE token address on Polygon Amoy testnet
  const PULSE_TOKEN_ADDRESS = process.env.PULSE_TOKEN_ADDRESS || "0x25718cf963455f09081EA27C5DfAd6CE4CF4292C";

  // Conversion rate: 100 points = 1 PULSE
  // So 1 PULSE = 100 points, rate = 100 * 1e18
  const CONVERSION_RATE = ethers.parseEther("100");

  console.log("\nDeployment Configuration:");
  console.log("- PULSE Token Address:", PULSE_TOKEN_ADDRESS);
  console.log("- Conversion Rate:", ethers.formatEther(CONVERSION_RATE), "points per PULSE");

  // Deploy PulseRewards as upgradeable proxy
  const PulseRewards = await ethers.getContractFactory("PulseRewards");

  console.log("\nDeploying PulseRewards proxy...");

  const pulseRewards = await upgrades.deployProxy(
    PulseRewards,
    [PULSE_TOKEN_ADDRESS, CONVERSION_RATE, deployer.address],
    {
      initializer: "initialize",
      kind: "uups"
    }
  );

  await pulseRewards.waitForDeployment();

  const proxyAddress = await pulseRewards.getAddress();
  const implementationAddress = await upgrades.erc1967.getImplementationAddress(proxyAddress);

  console.log("\n=== Deployment Complete ===");
  console.log("Proxy Address:", proxyAddress);
  console.log("Implementation Address:", implementationAddress);
  console.log("Owner:", deployer.address);

  // Verify initial settings
  console.log("\n=== Initial Settings ===");
  console.log("Conversion Rate:", ethers.formatEther(await pulseRewards.conversionRate()), "points per PULSE");
  console.log("Min Claim Points:", (await pulseRewards.minClaimPoints()).toString());
  console.log("Max Claim Amount:", ethers.formatEther(await pulseRewards.maxClaimAmount()), "PULSE");
  console.log("Claim Cooldown:", (await pulseRewards.claimCooldown()).toString(), "seconds");
  console.log("Version:", await pulseRewards.version());

  // Save deployment info
  const deploymentInfo = {
    network: process.env.HARDHAT_NETWORK || "unknown",
    proxyAddress,
    implementationAddress,
    owner: deployer.address,
    pulseToken: PULSE_TOKEN_ADDRESS,
    conversionRate: CONVERSION_RATE.toString(),
    deployedAt: new Date().toISOString()
  };

  console.log("\n=== Deployment Info (for .env) ===");
  console.log(`PULSE_REWARDS_ADDRESS="${proxyAddress}"`);

  return deploymentInfo;
}

main()
  .then((info) => {
    console.log("\nDeployment successful!");
    process.exit(0);
  })
  .catch((error) => {
    console.error("Deployment failed:", error);
    process.exit(1);
  });
