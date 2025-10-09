// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";

contract PolyPuls3Poll is Initializable, UUPSUpgradeable, OwnableUpgradeable {
    // Structs
    struct Poll {
        uint256 id;
        address creator;
        string question;
        string[] options;
        uint256 createdAt;
        uint256 expiresAt;
        uint256 rewardPool;
        bool isActive;
        uint256 totalResponses;
        string category;
        uint256 projectId;
        string votingType;
        string visibility;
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
        require(polls[_pollId].isActive, "Poll is not active");
        require(block.timestamp < polls[_pollId].expiresAt, "Poll has expired");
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
            visibility: _visibility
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
     * @notice Claiming is controlled by the poll's isActive flag (set by admin/creator)
     */
    function claimPollReward(address _claimer, uint256 _pollId) external pollExists(_pollId) {
        Poll storage poll = polls[_pollId];
        require(poll.isActive, "Claiming is not enabled for this poll");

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
     * @dev Activate a poll (only creator) - enables claiming
     */
    function activatePoll(address _caller, uint256 _pollId) external pollExists(_pollId) {
        require(polls[_pollId].creator == _caller, "Only creator can activate");
        polls[_pollId].isActive = true;
    }

    /**
     * @dev Deactivate a poll (only creator) - disables claiming
     */
    function deactivatePoll(address _caller, uint256 _pollId) external pollExists(_pollId) {
        require(polls[_pollId].creator == _caller, "Only creator can deactivate");
        polls[_pollId].isActive = false;
    }
}
