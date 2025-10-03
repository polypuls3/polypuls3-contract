# Contract Upgrade Instructions

## Logging Upgrades

**IMPORTANT:** Whenever running contract upgrades, ALWAYS generate timestamped logs in the `upgrade_logs/` directory.

### Upgrade Command Template

When upgrading contracts, use this command format:

```bash
npx hardhat run scripts/upgrade_modular.js --network polygon-amoy | tee "upgrade_logs/upgrade_$(date +%Y%m%d_%H%M%S).log"
```

### Directory Structure

- All upgrade logs MUST be stored in `/upgrade_logs/`
- Log file naming convention: `upgrade_YYYYMMDD_HHMMSS.log`
- Example: `upgrade_20251003_143025.log`

### Before Running Upgrades

1. Ensure `upgrade_logs/` directory exists
2. Compile contracts first: `npx hardhat compile`
3. Run upgrade with logging (see template above)
4. Verify upgrade was successful by checking the log file

### After Upgrades

1. Commit the upgrade log to version control
2. Update frontend ABI if needed
3. Note any new implementation addresses
4. Test the upgraded contracts

## Other Important Notes

- The source codes for the frontend is at ../polypuls3-app
- The source codes for the subgraph is at ../polypuls3-subgraph
- When upgrading contracts, proxy addresses remain the same
- Only implementation addresses change
