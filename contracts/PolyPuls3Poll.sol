// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";

contract PolyPuls3Poll is Initializable, UUPSUpgradeable, OwnableUpgradeable {
    // Enums
    enum PollStatus {
        ACTIVE,              // Voting is active
        ENDED,               // Voting ended, claiming not yet enabled
        CLAIMING_ENABLED,    // Voting ended, claiming is enabled
        CLAIMING_DISABLED    // Voting ended, claiming is disabled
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

    // Events
    event PollCreated(uint256 indexed pollId, address indexed creator, string question, uint256 rewardPool);
    event PollResponseSubmitted(uint256 indexed pollId, address indexed respondent, uint256 optionIndex);
    event RewardClaimed(uint256 indexed pollId, address indexed respondent, uint256 amount);
    event PollStatusChanged(uint256 indexed pollId, PollStatus newStatus);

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

        uint256 pollId = pollCount++;

        polls[pollId] = Poll({
            id: pollId,
            creator: _creator,
            question: _question,
            options: _options,
            createdAt: block.timestamp,
            expiresAt: block.timestamp + (_durationInDays * 1 days),
            rewardPool: msg.value,
            isActive: true,
            totalResponses: 0,
            category: _category,
            projectId: _projectId,
            votingType: _votingType,
            visibility: _visibility,
            status: PollStatus.ACTIVE
        });

        emit PollCreated(pollId, _creator, _question, msg.value);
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

        (bool success, ) = _claimer.call{value: rewardAmount}("");
        require(success, "Reward transfer failed");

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
