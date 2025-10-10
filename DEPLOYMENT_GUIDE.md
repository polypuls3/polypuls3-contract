# Platform Fee & Treasury Deployment Guide

This guide covers deploying the platform fee system including the Treasury contract and upgrading existing contracts.

## Overview

The platform fee system includes:
- **Treasury Contract**: Collects and manages platform administration fees (default 10%)
- **Updated PolyPuls3Poll**: Splits poll funding into reward pool (90%) and platform fee (10%)
- **Updated PolyPuls3Dapp**: Wrapper functions for fee management

## Prerequisites

1. Contracts already deployed:
   - PolyPuls3Poll proxy: `0x23044915b2922847950737c8dF5fCCaebCFe6ECe`
   - PolyPuls3Survey proxy: `0x30924935b734EEE64B8f6CA4644d77e2E40DC4A9`
   - PolyPuls3Project proxy: `0xe9ef5cAA2DC556a62d82A79A9f27d2E4f6CCc0f9`
   - PolyPuls3Dapp proxy: `0xBBF4c391478f4aDfC550C19a7121a5B055048FAd`

2. Environment setup:
   ```bash
   # Ensure your .env file has:
   PRIVATE_KEY=your_private_key
   POLYGONSCAN_API_KEY=your_api_key
   ```

## Deployment Steps

### Step 1: Upgrade Existing Contracts

Upgrade Poll, Survey, Project, and Dapp contracts with new functionality:

```bash
npx hardhat run scripts/upgrade_modular.js --network polygon-amoy
```

This will:
- Upgrade PolyPuls3Poll with platform fee logic
- Upgrade PolyPuls3Dapp with treasury management functions
- Keep all proxy addresses unchanged
- Preserve all existing data

**Expected Output:**
```
Upgrading PolyPuls3Poll at 0x23044915b2922847950737c8dF5fCCaebCFe6ECe...
✓ PolyPuls3Poll upgraded
  Proxy: 0x23044915b2922847950737c8dF5fCCaebCFe6ECe
  New Implementation: 0x...

[... similar for other contracts ...]
```

### Step 2: Deploy Treasury Contract

Deploy the new Treasury contract to collect platform fees:

```bash
npx hardhat run scripts/deploy_treasury.js --network polygon-amoy
```

**Save the Treasury address** from the output:
```
Treasury Proxy: 0x...
```

### Step 3: Configure Platform Fee Settings

Link the Treasury to the Poll contract and set the platform fee percentage:

```bash
TREASURY_ADDRESS=0x... npx hardhat run scripts/configure_platform_fee.js --network polygon-amoy
```

Optional: Set custom fee percentage (default is 1000 = 10%):
```bash
TREASURY_ADDRESS=0x... PLATFORM_FEE=1500 npx hardhat run scripts/configure_platform_fee.js --network polygon-amoy
```

This will:
- Set the Treasury address in PolyPuls3Poll
- Configure platform fee percentage (default 10%)
- Verify the configuration

**Expected Output:**
```
Configuration:
  PolyPuls3Dapp: 0xBBF4c391478f4aDfC550C19a7121a5B055048FAd
  Treasury: 0x...
  Platform Fee: 1000 basis points (10%)

✓ Treasury address updated
✓ Platform fee updated

Platform fee system is now active:
  • 10% of poll creation funds will be held as platform fee
  • 90% will go to the reward pool
  • Fees will be transferred to treasury when polls are closed
```

### Step 4: Update Subgraph

The subgraph needs to be updated to track the new fields:

1. Navigate to the subgraph directory:
   ```bash
   cd ../polypuls3-subgraph
   ```

2. Generate code and build:
   ```bash
   graph codegen
   graph build
   ```

3. Deploy to The Graph:
   ```bash
   graph deploy --studio polypuls3-subgraph
   ```

### Step 5: Update Frontend

Update environment variables in the frontend:

```bash
cd ../polypuls3-app
```

Add to `.env.local` (if Treasury address is needed for direct calls):
```env
NEXT_PUBLIC_TREASURY_ADDRESS=0x...
```

The frontend has already been updated with:
- ✅ GraphQL queries for `platformFeeAmount` and `claimedRewards`
- ✅ Admin page showing claim statistics
- ✅ "Close Poll" button to transfer fees to treasury
- ✅ Poll status enum including `CLOSED`

## How It Works

### Poll Creation (with 10 POL example)

**Before Platform Fee:**
```
User sends: 10 POL
Reward Pool: 10 POL (100%)
Platform Fee: 0 POL
```

**After Platform Fee:**
```
User sends: 10 POL
├─ Reward Pool: 9 POL (90%)
└─ Platform Fee: 1 POL (10%) - held in contract
```

### Claiming Rewards

When users claim rewards:
```
- User votes on poll with 10 total participants
- Reward per user: 9 POL / 10 = 0.9 POL
- Platform fee (1 POL) remains in contract
- Subgraph tracks: claimedRewards counter
```

### Closing Polls

When admin closes a poll (manual action):
```
- Poll status changes to CLOSED
- Platform fee (1 POL) transferred to Treasury
- Treasury emits FeeReceived event
- No more claims can be made
```

## Admin Functions

### View Platform Settings

```bash
# Check current fee percentage
npx hardhat console --network polygon-amoy

> const dapp = await ethers.getContractAt("PolyPuls3Dapp", "0xBBF4c391478f4aDfC550C19a7121a5B055048FAd")
> await dapp.getPlatformFeePercentage()
1000n  // 10%

> await dapp.getTreasuryAddress()
'0x...'
```

### Update Platform Fee

```bash
PLATFORM_FEE=1500 npx hardhat run scripts/configure_platform_fee.js --network polygon-amoy
```

### Withdraw Funds from Treasury

Only the Treasury owner can withdraw:

```bash
npx hardhat console --network polygon-amoy

> const treasury = await ethers.getContractAt("Treasury", "TREASURY_ADDRESS")
> await treasury.getBalance()  // Check balance
> await treasury.withdrawAll()  // Withdraw all to owner
```

## Verification

### 1. Verify Contracts on PolygonScan

```bash
# Verify Treasury
npx hardhat verify --network polygon-amoy TREASURY_PROXY_ADDRESS

# Verify upgraded contracts (if needed)
npx hardhat verify --network polygon-amoy POLL_PROXY_ADDRESS
```

### 2. Test Platform Fee Flow

1. **Create a test poll** with 1 POL:
   ```
   Expected: 0.9 POL in reward pool, 0.1 POL platform fee
   ```

2. **Check poll details** in admin dashboard:
   ```
   Rewards: 0.9000 POL
   Fee: 0.1000 POL
   ```

3. **Vote and claim** rewards:
   ```
   If 10 voters: Each gets 0.09 POL
   ```

4. **Close the poll** via admin dashboard:
   ```
   Status changes to CLOSED
   0.1 POL transferred to Treasury
   ```

5. **Check Treasury balance**:
   ```bash
   npx hardhat console --network polygon-amoy
   > const treasury = await ethers.getContractAt("Treasury", "TREASURY_ADDRESS")
   > ethers.formatEther(await treasury.getBalance())
   ```

## Troubleshooting

### Issue: "Only owner can update treasury"

**Solution**: Make sure you're using the wallet that deployed the contracts (contract owner).

### Issue: "Poll creation still uses 100% for rewards"

**Solution**:
1. Verify contracts were upgraded: Check implementation addresses
2. Verify treasury was configured: Run `configure_platform_fee.js` again
3. Clear any caching: Restart frontend

### Issue: "Close Poll button doesn't appear"

**Solution**:
1. Ensure subgraph is synced with new schema
2. Clear browser cache and reload
3. Check poll status is ENDED, CLAIMING_ENABLED, or CLAIMING_DISABLED

### Issue: "Fees not transferred to Treasury"

**Solution**:
1. Verify Treasury address is set: `dapp.getTreasuryAddress()`
2. Verify Treasury contract is deployed and accessible
3. Check Treasury has `receiveFee()` function

## Contract Addresses

After deployment, update this section with your addresses:

```
PolyPuls3Poll:    0x23044915b2922847950737c8dF5fCCaebCFe6ECe
PolyPuls3Survey:  0x30924935b734EEE64B8f6CA4644d77e2E40DC4A9
PolyPuls3Project: 0xe9ef5cAA2DC556a62d82A79A9f27d2E4f6CCc0f9
PolyPuls3Dapp:    0xBBF4c391478f4aDfC550C19a7121a5B055048FAd
Treasury:         0x... (update after deployment)
```

## Security Considerations

1. **Owner Controls**:
   - Only contract owner can update platform fee
   - Only contract owner can change treasury address
   - Only poll creator can close their polls
   - Only treasury owner can withdraw funds

2. **Fee Limits**:
   - Platform fee cannot exceed 50% (5000 basis points)
   - Set in contract as hard limit

3. **Upgradability**:
   - All contracts use UUPS proxy pattern
   - Only owner can upgrade
   - Implementation addresses change, proxy addresses remain constant

4. **Audit Recommendations**:
   - Review treasury withdrawal functions
   - Test upgrade process on testnet first
   - Verify platform fee calculations
   - Test poll closing and fee transfer logic

## Support

For issues or questions:
1. Check contract addresses are correct
2. Verify network (polygon-amoy testnet)
3. Review transaction logs on PolygonScan
4. Check console logs in frontend
