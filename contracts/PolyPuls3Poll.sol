// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

contract PolyPuls3Poll is Initializable, UUPSUpgradeable, OwnableUpgradeable {
    using SafeERC20 for IERC20;

    // Enums
    enum PollStatus {
        ACTIVE,              // Voting is active
        ENDED,               // Voting ended, claiming not yet enabled
        CLAIMING_ENABLED,    // Voting ended, claiming is enabled
        CLAIMING_DISABLED,   // Voting ended, claiming is disabled
        CLOSED               // Poll closed, all rewards claimed, fees transferred
    }

    enum FundingToken {
        POL,    // Native token (default for backward compatibility)
        PULSE   // ERC20 PULSE token
    }

    // Structs
    struct Poll {
        uint256 id;
        address creator;
        string question;
        string[] options;
        uint256 createdAt;
        uint256 expiresAt;
        uint256 rewardPool;
        bool isActive;       // Kept for backwards compatibility
        uint256 totalResponses;
        string category;
        uint256 projectId;
        string votingType;
        string visibility;
        PollStatus status;   // New dedicated status field
        uint256 platformFeeAmount;  // Platform administration fee amount
        uint256 claimedRewards;     // Number of rewards claimed
        FundingToken fundingToken;  // POL or PULSE
        address rewardTokenAddress; // address(0) for POL, PULSE address for PULSE
    }

    struct PollResponse {
        uint256 pollId;
        address respondent;
        uint256 optionIndex;
        uint256 timestamp;
        bool rewardClaimed;
    }

    // State Variables
    uint256 public pollCount;
    mapping(uint256 => Poll) public polls;
    mapping(uint256 => mapping(uint256 => uint256)) public pollOptionVotes; // pollId => optionIndex => voteCount
    mapping(uint256 => mapping(address => PollResponse)) public pollResponses; // pollId => respondent => response
    mapping(uint256 => address[]) public pollRespondents; // pollId => array of respondents

    // New state variables added for platform fee system (must be at the end for upgrade compatibility)
    uint256 public platformFeePercentage; // Platform fee in basis points (e.g., 1000 = 10%)
    address public treasuryAddress;       // Address of the Treasury contract

    // PULSE token support (added for ERC20 funding)
    IERC20 public pulseToken;             // PULSE token contract

    // Events
    event PollCreated(uint256 indexed pollId, address indexed creator, string question, uint256 rewardPool);
    event PollResponseSubmitted(uint256 indexed pollId, address indexed respondent, uint256 optionIndex);
    event RewardClaimed(uint256 indexed pollId, address indexed respondent, uint256 amount);
    event PollStatusChanged(uint256 indexed pollId, PollStatus newStatus);
    event PollClosed(uint256 indexed pollId, uint256 platformFeeTransferred);
    event PlatformFeeUpdated(uint256 newFeePercentage);
    event TreasuryAddressUpdated(address newTreasuryAddress);
    event PulseTokenUpdated(address newPulseToken);
    event PollFundedWithToken(uint256 indexed pollId, address indexed tokenAddress, uint256 totalAmount, uint256 rewardPool, uint256 platformFee);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @dev Initialize the contract
     */
    function initialize() public initializer {
        __Ownable_init(msg.sender);
        __UUPSUpgradeable_init();
        platformFeePercentage = 1000; // Default 10% (1000 basis points)
    }

    /**
     * @dev Required by the UUPS proxy pattern
     */
    function _authorizeUpgrade(address newImplementation) internal override onlyOwner {}

    // Modifiers
    modifier pollExists(uint256 _pollId) {
        require(_pollId < pollCount, "Poll does not exist");
        _;
    }

    modifier pollActive(uint256 _pollId) {
        require(polls[_pollId].status == PollStatus.ACTIVE, "Poll is not active for voting");
        _;
    }

    /**
     * @dev Creates a new poll with reward pool
     * Platform fee is deducted from the msg.value (default 10%)
     */
    function createPoll(
        address _creator,
        string calldata _question,
        string[] calldata _options,
        uint256 _durationInDays,
        string calldata _category,
        uint256 _projectId,
        string calldata _votingType,
        string calldata _visibility
    ) external payable returns (uint256) {
        require(_options.length >= 2, "Poll must have at least 2 options");
        require(_options.length <= 10, "Poll cannot have more than 10 options");
        require(_durationInDays > 0, "Duration must be greater than 0");
        require(msg.value > 0, "Must send funds for reward pool");

        uint256 pollId = pollCount++;

        // Calculate platform fee and reward pool
        // platformFeePercentage is in basis points (10000 = 100%)
        uint256 platformFee = (msg.value * platformFeePercentage) / 10000;
        uint256 rewardPoolAmount = msg.value - platformFee;

        polls[pollId] = Poll({
            id: pollId,
            creator: _creator,
            question: _question,
            options: _options,
            createdAt: block.timestamp,
            expiresAt: block.timestamp + (_durationInDays * 1 days),
            rewardPool: rewardPoolAmount,
            isActive: true,
            totalResponses: 0,
            category: _category,
            projectId: _projectId,
            votingType: _votingType,
            visibility: _visibility,
            status: PollStatus.ACTIVE,
            platformFeeAmount: platformFee,
            claimedRewards: 0,
            fundingToken: FundingToken.POL,
            rewardTokenAddress: address(0)
        });

        emit PollCreated(pollId, _creator, _question, rewardPoolAmount);
        return pollId;
    }

    /**
     * @dev Creates a new poll funded with PULSE tokens
     * @notice Caller must have approved PULSE spending before calling
     */
    function createPollWithPulse(
        address _creator,
        string calldata _question,
        string[] calldata _options,
        uint256 _durationInDays,
        string calldata _category,
        uint256 _projectId,
        string calldata _votingType,
        string calldata _visibility,
        uint256 _pulseAmount
    ) external returns (uint256) {
        require(_options.length >= 2, "Poll must have at least 2 options");
        require(_options.length <= 10, "Poll cannot have more than 10 options");
        require(_durationInDays > 0, "Duration must be greater than 0");
        require(_pulseAmount > 0, "Must provide PULSE for reward pool");
        require(address(pulseToken) != address(0), "PULSE token not configured");

        // Transfer PULSE from creator to contract
        pulseToken.safeTransferFrom(_creator, address(this), _pulseAmount);

        uint256 pollId = pollCount++;

        // Calculate platform fee and reward pool
        uint256 platformFee = (_pulseAmount * platformFeePercentage) / 10000;
        uint256 rewardPoolAmount = _pulseAmount - platformFee;

        polls[pollId] = Poll({
            id: pollId,
            creator: _creator,
            question: _question,
            options: _options,
            createdAt: block.timestamp,
            expiresAt: block.timestamp + (_durationInDays * 1 days),
            rewardPool: rewardPoolAmount,
            isActive: true,
            totalResponses: 0,
            category: _category,
            projectId: _projectId,
            votingType: _votingType,
            visibility: _visibility,
            status: PollStatus.ACTIVE,
            platformFeeAmount: platformFee,
            claimedRewards: 0,
            fundingToken: FundingToken.PULSE,
            rewardTokenAddress: address(pulseToken)
        });

        emit PollCreated(pollId, _creator, _question, rewardPoolAmount);
        emit PollFundedWithToken(pollId, address(pulseToken), _pulseAmount, rewardPoolAmount, platformFee);
        return pollId;
    }

    /**
     * @dev Submit a response to a poll
     */
    function respondToPoll(address _respondent, uint256 _pollId, uint256 _optionIndex)
        external
        pollExists(_pollId)
        pollActive(_pollId)
    {
        require(_optionIndex < polls[_pollId].options.length, "Invalid option index");
        require(pollResponses[_pollId][_respondent].timestamp == 0, "Already responded to this poll");

        pollResponses[_pollId][_respondent] = PollResponse({
            pollId: _pollId,
            respondent: _respondent,
            optionIndex: _optionIndex,
            timestamp: block.timestamp,
            rewardClaimed: false
        });

        pollRespondents[_pollId].push(_respondent);
        pollOptionVotes[_pollId][_optionIndex]++;
        polls[_pollId].totalResponses++;

        emit PollResponseSubmitted(_pollId, _respondent, _optionIndex);
    }

    /**
     * @dev Claim reward for participating in a poll
     * @notice Claiming is controlled by the poll's status (must be CLAIMING_ENABLED)
     * @notice Rewards are paid in the same token used to fund the poll (POL or PULSE)
     */
    function claimPollReward(address _claimer, uint256 _pollId) external pollExists(_pollId) {
        Poll storage poll = polls[_pollId];
        require(poll.status == PollStatus.CLAIMING_ENABLED, "Claiming is not enabled for this poll");

        PollResponse storage response = pollResponses[_pollId][_claimer];
        require(response.timestamp > 0, "No response found");
        require(!response.rewardClaimed, "Reward already claimed");
        require(poll.rewardPool > 0, "No rewards available");

        uint256 rewardAmount = poll.rewardPool / poll.totalResponses;
        response.rewardClaimed = true;
        poll.claimedRewards++;

        // Transfer reward based on funding token type
        if (poll.fundingToken == FundingToken.PULSE) {
            pulseToken.safeTransfer(_claimer, rewardAmount);
        } else {
            (bool success, ) = _claimer.call{value: rewardAmount}("");
            require(success, "Reward transfer failed");
        }

        emit RewardClaimed(_pollId, _claimer, rewardAmount);
    }

    /**
     * @dev Get poll details
     */
    function getPoll(uint256 _pollId) external view pollExists(_pollId) returns (Poll memory) {
        return polls[_pollId];
    }

    /**
     * @dev Get poll option vote counts
     */
    function getPollResults(uint256 _pollId) external view pollExists(_pollId) returns (uint256[] memory) {
        uint256 optionCount = polls[_pollId].options.length;
        uint256[] memory results = new uint256[](optionCount);

        for (uint256 i = 0; i < optionCount; i++) {
            results[i] = pollOptionVotes[_pollId][i];
        }

        return results;
    }

    /**
     * @dev Get all respondents for a poll
     */
    function getPollRespondents(uint256 _pollId) external view pollExists(_pollId) returns (address[] memory) {
        return pollRespondents[_pollId];
    }

    /**
     * @dev End voting for a poll (only creator)
     * @notice Transitions poll from ACTIVE to ENDED
     */
    function endVoting(address _caller, uint256 _pollId) external pollExists(_pollId) {
        require(polls[_pollId].creator == _caller, "Only creator can end voting");
        require(polls[_pollId].status == PollStatus.ACTIVE, "Poll must be active");

        polls[_pollId].status = PollStatus.ENDED;
        polls[_pollId].isActive = false; // For backwards compatibility

        emit PollStatusChanged(_pollId, PollStatus.ENDED);
    }

    /**
     * @dev Enable claiming for a poll (only creator)
     * @notice Can be called from ENDED or CLAIMING_DISABLED status
     */
    function enableClaiming(address _caller, uint256 _pollId) external pollExists(_pollId) {
        require(polls[_pollId].creator == _caller, "Only creator can enable claiming");
        PollStatus currentStatus = polls[_pollId].status;
        require(
            currentStatus == PollStatus.ENDED || currentStatus == PollStatus.CLAIMING_DISABLED,
            "Can only enable claiming from ENDED or CLAIMING_DISABLED status"
        );

        polls[_pollId].status = PollStatus.CLAIMING_ENABLED;

        emit PollStatusChanged(_pollId, PollStatus.CLAIMING_ENABLED);
    }

    /**
     * @dev Disable claiming for a poll (only creator)
     * @notice Can be called from ENDED or CLAIMING_ENABLED status
     */
    function disableClaiming(address _caller, uint256 _pollId) external pollExists(_pollId) {
        require(polls[_pollId].creator == _caller, "Only creator can disable claiming");
        PollStatus currentStatus = polls[_pollId].status;
        require(
            currentStatus == PollStatus.ENDED || currentStatus == PollStatus.CLAIMING_ENABLED,
            "Can only disable claiming from ENDED or CLAIMING_ENABLED status"
        );

        polls[_pollId].status = PollStatus.CLAIMING_DISABLED;

        emit PollStatusChanged(_pollId, PollStatus.CLAIMING_DISABLED);
    }

    /**
     * @dev Get poll status
     */
    function getPollStatus(uint256 _pollId) external view pollExists(_pollId) returns (PollStatus) {
        return polls[_pollId].status;
    }

    /**
     * @dev Internal function to close a poll and transfer platform fee to treasury
     * @notice Fees are transferred in the same token used to fund the poll (POL or PULSE)
     */
    function _closePoll(uint256 _pollId) internal {
        Poll storage poll = polls[_pollId];
        require(poll.status != PollStatus.CLOSED, "Poll already closed");

        poll.status = PollStatus.CLOSED;
        poll.isActive = false;

        // Transfer platform fee to treasury if treasury address is set
        if (treasuryAddress != address(0) && poll.platformFeeAmount > 0) {
            if (poll.fundingToken == FundingToken.PULSE) {
                // Transfer PULSE fee to treasury
                pulseToken.safeTransfer(treasuryAddress, poll.platformFeeAmount);
            } else {
                // Transfer POL fee to treasury
                (bool success, ) = treasuryAddress.call{value: poll.platformFeeAmount}(
                    abi.encodeWithSignature("receiveFee(uint256)", _pollId)
                );
                require(success, "Platform fee transfer failed");
            }

            emit PollClosed(_pollId, poll.platformFeeAmount);
        } else {
            emit PollClosed(_pollId, 0);
        }

        emit PollStatusChanged(_pollId, PollStatus.CLOSED);
    }

    /**
     * @dev Manually close a poll and transfer platform fee (only owner or creator)
     * @notice Can be called at any time to close the poll and transfer fees to treasury
     */
    function closePoll(uint256 _pollId) external pollExists(_pollId) {
        Poll storage poll = polls[_pollId];
        require(
            msg.sender == owner() || msg.sender == poll.creator,
            "Only owner or creator can close poll"
        );
        require(poll.status != PollStatus.CLOSED, "Poll already closed");

        _closePoll(_pollId);
    }

    /**
     * @dev Update platform fee percentage (only owner)
     * @param _newFeePercentage New fee percentage in basis points (e.g., 1000 = 10%)
     */
    function updatePlatformFee(uint256 _newFeePercentage) external onlyOwner {
        require(_newFeePercentage <= 5000, "Fee cannot exceed 50%");
        platformFeePercentage = _newFeePercentage;
        emit PlatformFeeUpdated(_newFeePercentage);
    }

    /**
     * @dev Update treasury address (only owner)
     * @param _newTreasuryAddress New treasury contract address
     */
    function updateTreasuryAddress(address _newTreasuryAddress) external onlyOwner {
        require(_newTreasuryAddress != address(0), "Invalid treasury address");
        treasuryAddress = _newTreasuryAddress;
        emit TreasuryAddressUpdated(_newTreasuryAddress);
    }

    /**
     * @dev Set PULSE token address (only owner)
     * @param _pulseToken Address of the PULSE ERC20 token contract
     */
    function setPulseToken(address _pulseToken) external onlyOwner {
        require(_pulseToken != address(0), "Invalid PULSE token address");
        pulseToken = IERC20(_pulseToken);
        emit PulseTokenUpdated(_pulseToken);
    }

    // Legacy functions for backwards compatibility
    /**
     * @dev Activate a poll (only creator)
     * @notice Legacy function - prefer using enableClaiming instead
     */
    function activatePoll(address _caller, uint256 _pollId) external pollExists(_pollId) {
        require(polls[_pollId].creator == _caller, "Only creator can activate");
        PollStatus currentStatus = polls[_pollId].status;
        if (currentStatus == PollStatus.ENDED || currentStatus == PollStatus.CLAIMING_DISABLED) {
            polls[_pollId].status = PollStatus.CLAIMING_ENABLED;
            emit PollStatusChanged(_pollId, PollStatus.CLAIMING_ENABLED);
        }
        polls[_pollId].isActive = true;
    }

    /**
     * @dev Deactivate a poll (only creator)
     * @notice Legacy function - prefer using disableClaiming or endVoting instead
     */
    function deactivatePoll(address _caller, uint256 _pollId) external pollExists(_pollId) {
        require(polls[_pollId].creator == _caller, "Only creator can deactivate");
        PollStatus currentStatus = polls[_pollId].status;
        if (currentStatus == PollStatus.ACTIVE) {
            polls[_pollId].status = PollStatus.ENDED;
        } else if (currentStatus == PollStatus.CLAIMING_ENABLED) {
            polls[_pollId].status = PollStatus.CLAIMING_DISABLED;
        }
        polls[_pollId].isActive = false;
        emit PollStatusChanged(_pollId, polls[_pollId].status);
    }
}
