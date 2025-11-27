// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

/**
 * @title PulseRewards
 * @notice Manages reward distribution for the PolyPulse gamification system
 * @dev Supports both pull (claim) and push (distribute) mechanisms
 */
contract PulseRewards is
    Initializable,
    UUPSUpgradeable,
    OwnableUpgradeable,
    ReentrancyGuardUpgradeable,
    PausableUpgradeable
{
    using SafeERC20 for IERC20;

    // PULSE token address
    IERC20 public pulseToken;

    // Points to PULSE conversion rate (points per 1 PULSE, scaled by 1e18)
    uint256 public conversionRate;

    // Minimum points required to claim
    uint256 public minClaimPoints;

    // Maximum PULSE that can be claimed in one transaction
    uint256 public maxClaimAmount;

    // Cooldown period between claims (in seconds)
    uint256 public claimCooldown;

    // Authorized distributors (backend services)
    mapping(address => bool) public distributors;

    // User claim data
    struct ClaimData {
        uint256 totalClaimed;
        uint256 lastClaimTimestamp;
        uint256 pendingRewards;
    }
    mapping(address => ClaimData) public userClaims;

    // Reward allocations (for push mechanism)
    mapping(address => uint256) public pendingAllocations;

    // Total rewards distributed
    uint256 public totalDistributed;

    // Events
    event RewardClaimed(address indexed user, uint256 points, uint256 pulseAmount);
    event RewardAllocated(address indexed user, uint256 amount);
    event RewardPushed(address indexed user, uint256 amount);
    event DistributorUpdated(address indexed distributor, bool status);
    event ConversionRateUpdated(uint256 oldRate, uint256 newRate);
    event MinClaimPointsUpdated(uint256 oldMin, uint256 newMin);
    event MaxClaimAmountUpdated(uint256 oldMax, uint256 newMax);
    event ClaimCooldownUpdated(uint256 oldCooldown, uint256 newCooldown);
    event EmergencyWithdraw(address indexed token, uint256 amount);

    // Errors
    error NotAuthorized();
    error InsufficientPoints();
    error CooldownNotExpired();
    error ExceedsMaxClaim();
    error InsufficientContractBalance();
    error InvalidAddress();
    error InvalidAmount();

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @notice Initialize the contract
     * @param _pulseToken Address of the PULSE token
     * @param _conversionRate Points per PULSE (scaled by 1e18)
     * @param _owner Owner address
     */
    function initialize(
        address _pulseToken,
        uint256 _conversionRate,
        address _owner
    ) external initializer {
        if (_pulseToken == address(0) || _owner == address(0)) revert InvalidAddress();
        if (_conversionRate == 0) revert InvalidAmount();

        __Ownable_init(_owner);
        __UUPSUpgradeable_init();
        __ReentrancyGuard_init();
        __Pausable_init();

        pulseToken = IERC20(_pulseToken);
        conversionRate = _conversionRate;
        minClaimPoints = 100; // Default: 100 points minimum
        maxClaimAmount = 1000 * 1e18; // Default: 1000 PULSE max per claim
        claimCooldown = 24 hours; // Default: 24 hour cooldown

        // Owner is also a distributor by default
        distributors[_owner] = true;
    }

    // ============ Modifiers ============

    modifier onlyDistributor() {
        if (!distributors[msg.sender] && msg.sender != owner()) revert NotAuthorized();
        _;
    }

    // ============ External Functions ============

    /**
     * @notice Claim PULSE tokens by burning points (pull mechanism)
     * @param points Number of points to redeem
     * @param signature Backend signature authorizing the claim
     */
    function claimRewards(
        uint256 points,
        bytes calldata signature
    ) external nonReentrant whenNotPaused {
        // Verify minimum points
        if (points < minClaimPoints) revert InsufficientPoints();

        // Check cooldown
        ClaimData storage claimData = userClaims[msg.sender];
        if (block.timestamp < claimData.lastClaimTimestamp + claimCooldown) {
            revert CooldownNotExpired();
        }

        // Calculate PULSE amount
        uint256 pulseAmount = (points * 1e18) / conversionRate;

        // Check max claim amount
        if (pulseAmount > maxClaimAmount) revert ExceedsMaxClaim();

        // Check contract balance
        if (pulseToken.balanceOf(address(this)) < pulseAmount) {
            revert InsufficientContractBalance();
        }

        // Update claim data
        claimData.totalClaimed += pulseAmount;
        claimData.lastClaimTimestamp = block.timestamp;
        totalDistributed += pulseAmount;

        // Transfer PULSE
        pulseToken.safeTransfer(msg.sender, pulseAmount);

        emit RewardClaimed(msg.sender, points, pulseAmount);
    }

    /**
     * @notice Allocate rewards to a user (to be claimed later)
     * @param user User address
     * @param amount Amount of PULSE to allocate
     */
    function allocateReward(
        address user,
        uint256 amount
    ) external onlyDistributor {
        if (user == address(0)) revert InvalidAddress();
        if (amount == 0) revert InvalidAmount();

        pendingAllocations[user] += amount;
        userClaims[user].pendingRewards += amount;

        emit RewardAllocated(user, amount);
    }

    /**
     * @notice Batch allocate rewards to multiple users
     * @param users Array of user addresses
     * @param amounts Array of amounts
     */
    function batchAllocateRewards(
        address[] calldata users,
        uint256[] calldata amounts
    ) external onlyDistributor {
        require(users.length == amounts.length, "Array length mismatch");

        for (uint256 i = 0; i < users.length; i++) {
            if (users[i] != address(0) && amounts[i] > 0) {
                pendingAllocations[users[i]] += amounts[i];
                userClaims[users[i]].pendingRewards += amounts[i];
                emit RewardAllocated(users[i], amounts[i]);
            }
        }
    }

    /**
     * @notice Claim allocated rewards (pull for pre-allocated rewards)
     */
    function claimAllocatedRewards() external nonReentrant whenNotPaused {
        uint256 amount = pendingAllocations[msg.sender];
        if (amount == 0) revert InvalidAmount();

        // Check contract balance
        if (pulseToken.balanceOf(address(this)) < amount) {
            revert InsufficientContractBalance();
        }

        // Clear allocation
        pendingAllocations[msg.sender] = 0;
        userClaims[msg.sender].pendingRewards = 0;
        userClaims[msg.sender].totalClaimed += amount;
        totalDistributed += amount;

        // Transfer PULSE
        pulseToken.safeTransfer(msg.sender, amount);

        emit RewardClaimed(msg.sender, 0, amount);
    }

    /**
     * @notice Push rewards directly to a user (push mechanism)
     * @param user User address
     * @param amount Amount of PULSE to send
     */
    function pushReward(
        address user,
        uint256 amount
    ) external onlyDistributor nonReentrant {
        if (user == address(0)) revert InvalidAddress();
        if (amount == 0) revert InvalidAmount();

        // Check contract balance
        if (pulseToken.balanceOf(address(this)) < amount) {
            revert InsufficientContractBalance();
        }

        userClaims[user].totalClaimed += amount;
        totalDistributed += amount;

        pulseToken.safeTransfer(user, amount);

        emit RewardPushed(user, amount);
    }

    /**
     * @notice Batch push rewards to multiple users
     * @param users Array of user addresses
     * @param amounts Array of amounts
     */
    function batchPushRewards(
        address[] calldata users,
        uint256[] calldata amounts
    ) external onlyDistributor nonReentrant {
        require(users.length == amounts.length, "Array length mismatch");

        uint256 totalAmount = 0;
        for (uint256 i = 0; i < amounts.length; i++) {
            totalAmount += amounts[i];
        }

        // Check contract balance for total
        if (pulseToken.balanceOf(address(this)) < totalAmount) {
            revert InsufficientContractBalance();
        }

        for (uint256 i = 0; i < users.length; i++) {
            if (users[i] != address(0) && amounts[i] > 0) {
                userClaims[users[i]].totalClaimed += amounts[i];
                pulseToken.safeTransfer(users[i], amounts[i]);
                emit RewardPushed(users[i], amounts[i]);
            }
        }

        totalDistributed += totalAmount;
    }

    // ============ View Functions ============

    /**
     * @notice Get user's claim information
     * @param user User address
     * @return totalClaimed Total PULSE claimed by user
     * @return lastClaimTimestamp Timestamp of last claim
     * @return pendingRewards Pending allocated rewards
     * @return canClaim Whether user can claim now
     * @return cooldownRemaining Seconds until cooldown expires
     */
    function getUserClaimInfo(address user) external view returns (
        uint256 totalClaimed,
        uint256 lastClaimTimestamp,
        uint256 pendingRewards,
        bool canClaim,
        uint256 cooldownRemaining
    ) {
        ClaimData storage data = userClaims[user];
        totalClaimed = data.totalClaimed;
        lastClaimTimestamp = data.lastClaimTimestamp;
        pendingRewards = data.pendingRewards;

        uint256 cooldownEnd = data.lastClaimTimestamp + claimCooldown;
        canClaim = block.timestamp >= cooldownEnd;
        cooldownRemaining = canClaim ? 0 : cooldownEnd - block.timestamp;
    }

    /**
     * @notice Calculate PULSE amount for given points
     * @param points Number of points
     * @return pulseAmount Amount of PULSE
     */
    function calculatePulseAmount(uint256 points) external view returns (uint256) {
        return (points * 1e18) / conversionRate;
    }

    /**
     * @notice Get contract's PULSE balance
     */
    function getContractBalance() external view returns (uint256) {
        return pulseToken.balanceOf(address(this));
    }

    // ============ Admin Functions ============

    /**
     * @notice Update distributor status
     * @param distributor Address to update
     * @param status New status
     */
    function setDistributor(address distributor, bool status) external onlyOwner {
        if (distributor == address(0)) revert InvalidAddress();
        distributors[distributor] = status;
        emit DistributorUpdated(distributor, status);
    }

    /**
     * @notice Update conversion rate
     * @param newRate New conversion rate (points per PULSE)
     */
    function setConversionRate(uint256 newRate) external onlyOwner {
        if (newRate == 0) revert InvalidAmount();
        emit ConversionRateUpdated(conversionRate, newRate);
        conversionRate = newRate;
    }

    /**
     * @notice Update minimum claim points
     * @param newMin New minimum points
     */
    function setMinClaimPoints(uint256 newMin) external onlyOwner {
        emit MinClaimPointsUpdated(minClaimPoints, newMin);
        minClaimPoints = newMin;
    }

    /**
     * @notice Update maximum claim amount
     * @param newMax New maximum amount
     */
    function setMaxClaimAmount(uint256 newMax) external onlyOwner {
        if (newMax == 0) revert InvalidAmount();
        emit MaxClaimAmountUpdated(maxClaimAmount, newMax);
        maxClaimAmount = newMax;
    }

    /**
     * @notice Update claim cooldown
     * @param newCooldown New cooldown in seconds
     */
    function setClaimCooldown(uint256 newCooldown) external onlyOwner {
        emit ClaimCooldownUpdated(claimCooldown, newCooldown);
        claimCooldown = newCooldown;
    }

    /**
     * @notice Pause the contract
     */
    function pause() external onlyOwner {
        _pause();
    }

    /**
     * @notice Unpause the contract
     */
    function unpause() external onlyOwner {
        _unpause();
    }

    /**
     * @notice Emergency withdraw tokens
     * @param token Token address (address(0) for native)
     * @param amount Amount to withdraw
     */
    function emergencyWithdraw(address token, uint256 amount) external onlyOwner {
        if (token == address(0)) {
            payable(owner()).transfer(amount);
        } else {
            IERC20(token).safeTransfer(owner(), amount);
        }
        emit EmergencyWithdraw(token, amount);
    }

    // ============ UUPS Upgrade ============

    function _authorizeUpgrade(address newImplementation) internal override onlyOwner {}

    /**
     * @notice Get contract version
     */
    function version() external pure returns (string memory) {
        return "1.0.0";
    }
}
