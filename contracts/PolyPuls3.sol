// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";

contract PolyPuls3 is Initializable, UUPSUpgradeable, OwnableUpgradeable {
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

    struct Project {
        uint256 id;
        address creator;
        string name;
        string description;
        uint256 createdAt;
        bool isActive;
        string tags;
    }

    struct Survey {
        uint256 id;
        address creator;
        uint256 projectId;
        string title;
        string description;
        string[] questions;
        uint256 createdAt;
        uint256 expiresAt;
        uint256 rewardPool;
        bool isActive;
        uint256 totalResponses;
    }

    struct SurveyResponse {
        uint256 surveyId;
        address respondent;
        string[] answers;
        uint256 timestamp;
        bool rewardClaimed;
    }

    // State Variables
    uint256 public pollCount;
    uint256 public projectCount;
    uint256 public surveyCount;

    mapping(uint256 => Poll) public polls;
    mapping(uint256 => mapping(uint256 => uint256)) public pollOptionVotes; // pollId => optionIndex => voteCount
    mapping(uint256 => mapping(address => PollResponse)) public pollResponses; // pollId => respondent => response
    mapping(uint256 => address[]) public pollRespondents; // pollId => array of respondents

    mapping(uint256 => Project) public projects;

    mapping(uint256 => Survey) public surveys;
    mapping(uint256 => mapping(address => SurveyResponse)) public surveyResponses; // surveyId => respondent => response
    mapping(uint256 => address[]) public surveyRespondents; // surveyId => array of respondents

    // Events
    event PollCreated(uint256 indexed pollId, address indexed creator, string question, uint256 rewardPool);
    event PollResponseSubmitted(uint256 indexed pollId, address indexed respondent, uint256 optionIndex);
    event RewardClaimed(uint256 indexed pollId, address indexed respondent, uint256 amount);
    event ProjectCreated(uint256 indexed projectId, address indexed creator, string name, string description, string tags);
    event SurveyCreated(uint256 indexed surveyId, address indexed creator, uint256 indexed projectId, string title);
    event SurveyResponseSubmitted(uint256 indexed surveyId, address indexed respondent);
    event SurveyRewardClaimed(uint256 indexed surveyId, address indexed respondent, uint256 amount);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @dev Initialize the contract (replaces constructor for upgradeable contracts)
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

    modifier surveyExists(uint256 _surveyId) {
        require(_surveyId < surveyCount, "Survey does not exist");
        _;
    }

    modifier surveyActive(uint256 _surveyId) {
        require(surveys[_surveyId].isActive, "Survey is not active");
        require(block.timestamp < surveys[_surveyId].expiresAt, "Survey has expired");
        _;
    }

    // Poll Functions
    /**
     * @dev Creates a new poll with reward pool
     * @param _question The poll question
     * @param _options Array of option strings
     * @param _durationInDays Duration of poll in days
     * @param _category Poll category
     * @param _projectId Associated project ID (0 for none)
     * @param _votingType Voting type (single, multiple, ranked)
     * @param _visibility Visibility setting (public, private, token-gated)
     */
    function createPoll(
        string calldata _question,
        string[] calldata _options,
        uint256 _durationInDays,
        string calldata _category,
        uint256 _projectId,
        string calldata _votingType,
        string calldata _visibility
    ) external payable {
        require(_options.length >= 2, "Poll must have at least 2 options");
        require(_options.length <= 10, "Poll cannot have more than 10 options");
        require(_durationInDays > 0, "Duration must be greater than 0");
        if (_projectId > 0) {
            require(_projectId < projectCount, "Project does not exist");
        }

        uint256 pollId = pollCount++;

        polls[pollId] = Poll({
            id: pollId,
            creator: msg.sender,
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

        emit PollCreated(pollId, msg.sender, _question, msg.value);
    }

    /**
     * @dev Submit a response to a poll
     * @param _pollId The poll ID
     * @param _optionIndex The selected option index
     */
    function respondToPoll(uint256 _pollId, uint256 _optionIndex)
        external
        pollExists(_pollId)
        pollActive(_pollId)
    {
        require(_optionIndex < polls[_pollId].options.length, "Invalid option index");
        require(pollResponses[_pollId][msg.sender].timestamp == 0, "Already responded to this poll");

        pollResponses[_pollId][msg.sender] = PollResponse({
            pollId: _pollId,
            respondent: msg.sender,
            optionIndex: _optionIndex,
            timestamp: block.timestamp,
            rewardClaimed: false
        });

        pollRespondents[_pollId].push(msg.sender);
        pollOptionVotes[_pollId][_optionIndex]++;
        polls[_pollId].totalResponses++;

        emit PollResponseSubmitted(_pollId, msg.sender, _optionIndex);
    }

    /**
     * @dev Claim reward for participating in a poll
     * @param _pollId The poll ID
     */
    function claimPollReward(uint256 _pollId) external pollExists(_pollId) {
        PollResponse storage response = pollResponses[_pollId][msg.sender];
        require(response.timestamp > 0, "No response found");
        require(!response.rewardClaimed, "Reward already claimed");
        require(block.timestamp >= polls[_pollId].expiresAt, "Poll has not ended yet");

        Poll storage poll = polls[_pollId];
        require(poll.rewardPool > 0, "No rewards available");

        uint256 rewardAmount = poll.rewardPool / poll.totalResponses;
        response.rewardClaimed = true;

        (bool success, ) = msg.sender.call{value: rewardAmount}("");
        require(success, "Reward transfer failed");

        emit RewardClaimed(_pollId, msg.sender, rewardAmount);
    }

    /**
     * @dev Get poll details
     * @param _pollId The poll ID
     */
    function getPoll(uint256 _pollId) external view pollExists(_pollId) returns (Poll memory) {
        return polls[_pollId];
    }

    /**
     * @dev Get poll option vote counts
     * @param _pollId The poll ID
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
     * @param _pollId The poll ID
     */
    function getPollRespondents(uint256 _pollId) external view pollExists(_pollId) returns (address[] memory) {
        return pollRespondents[_pollId];
    }

    // Project Functions
    /**
     * @dev Create a new project
     * @param _name Project name
     * @param _description Project description
     * @param _tags Project tags (comma-separated)
     */
    function createProject(string calldata _name, string calldata _description, string calldata _tags) external {
        require(bytes(_name).length > 0, "Project name cannot be empty");

        uint256 projectId = projectCount++;

        projects[projectId] = Project({
            id: projectId,
            creator: msg.sender,
            name: _name,
            description: _description,
            tags: _tags,
            createdAt: block.timestamp,
            isActive: true
        });

        emit ProjectCreated(projectId, msg.sender, _name, _description, _tags);
    }

    /**
     * @dev Get project details
     * @param _projectId The project ID
     */
    function getProject(uint256 _projectId) external view returns (Project memory) {
        require(_projectId < projectCount, "Project does not exist");
        return projects[_projectId];
    }

    // Survey Functions
    /**
     * @dev Create a new survey
     * @param _projectId The project this survey belongs to
     * @param _title Survey title
     * @param _description Survey description
     * @param _questions Array of question strings
     * @param _durationInDays Duration of survey in days
     */
    function createSurvey(
        uint256 _projectId,
        string calldata _title,
        string calldata _description,
        string[] calldata _questions,
        uint256 _durationInDays
    ) external payable {
        require(_projectId < projectCount, "Project does not exist");
        require(_questions.length > 0, "Survey must have at least 1 question");
        require(_questions.length <= 50, "Survey cannot have more than 50 questions");
        require(_durationInDays > 0, "Duration must be greater than 0");

        uint256 surveyId = surveyCount++;

        surveys[surveyId] = Survey({
            id: surveyId,
            creator: msg.sender,
            projectId: _projectId,
            title: _title,
            description: _description,
            questions: _questions,
            createdAt: block.timestamp,
            expiresAt: block.timestamp + (_durationInDays * 1 days),
            rewardPool: msg.value,
            isActive: true,
            totalResponses: 0
        });

        emit SurveyCreated(surveyId, msg.sender, _projectId, _title);
    }

    /**
     * @dev Submit a response to a survey
     * @param _surveyId The survey ID
     * @param _answers Array of answer strings
     */
    function respondToSurvey(uint256 _surveyId, string[] calldata _answers)
        external
        surveyExists(_surveyId)
        surveyActive(_surveyId)
    {
        require(_answers.length == surveys[_surveyId].questions.length, "Answer count must match question count");
        require(surveyResponses[_surveyId][msg.sender].timestamp == 0, "Already responded to this survey");

        surveyResponses[_surveyId][msg.sender] = SurveyResponse({
            surveyId: _surveyId,
            respondent: msg.sender,
            answers: _answers,
            timestamp: block.timestamp,
            rewardClaimed: false
        });

        surveyRespondents[_surveyId].push(msg.sender);
        surveys[_surveyId].totalResponses++;

        emit SurveyResponseSubmitted(_surveyId, msg.sender);
    }

    /**
     * @dev Claim reward for completing a survey
     * @param _surveyId The survey ID
     */
    function claimSurveyReward(uint256 _surveyId) external surveyExists(_surveyId) {
        SurveyResponse storage response = surveyResponses[_surveyId][msg.sender];
        require(response.timestamp > 0, "No response found");
        require(!response.rewardClaimed, "Reward already claimed");
        require(block.timestamp >= surveys[_surveyId].expiresAt, "Survey has not ended yet");

        Survey storage survey = surveys[_surveyId];
        require(survey.rewardPool > 0, "No rewards available");

        uint256 rewardAmount = survey.rewardPool / survey.totalResponses;
        response.rewardClaimed = true;

        (bool success, ) = msg.sender.call{value: rewardAmount}("");
        require(success, "Reward transfer failed");

        emit SurveyRewardClaimed(_surveyId, msg.sender, rewardAmount);
    }

    /**
     * @dev Get survey details
     * @param _surveyId The survey ID
     */
    function getSurvey(uint256 _surveyId) external view surveyExists(_surveyId) returns (Survey memory) {
        return surveys[_surveyId];
    }

    /**
     * @dev Get survey response from a user
     * @param _surveyId The survey ID
     * @param _respondent The respondent address
     */
    function getSurveyResponse(uint256 _surveyId, address _respondent)
        external
        view
        surveyExists(_surveyId)
        returns (SurveyResponse memory)
    {
        return surveyResponses[_surveyId][_respondent];
    }

    /**
     * @dev Get all respondents for a survey
     * @param _surveyId The survey ID
     */
    function getSurveyRespondents(uint256 _surveyId) external view surveyExists(_surveyId) returns (address[] memory) {
        return surveyRespondents[_surveyId];
    }

    // Admin Functions
    /**
     * @dev Deactivate a poll (only creator)
     * @param _pollId The poll ID
     */
    function deactivatePoll(uint256 _pollId) external pollExists(_pollId) {
        require(polls[_pollId].creator == msg.sender, "Only creator can deactivate");
        polls[_pollId].isActive = false;
    }

    /**
     * @dev Deactivate a survey (only creator)
     * @param _surveyId The survey ID
     */
    function deactivateSurvey(uint256 _surveyId) external surveyExists(_surveyId) {
        require(surveys[_surveyId].creator == msg.sender, "Only creator can deactivate");
        surveys[_surveyId].isActive = false;
    }

    /**
     * @dev Deactivate a project (only creator)
     * @param _projectId The project ID
     */
    function deactivateProject(uint256 _projectId) external {
        require(_projectId < projectCount, "Project does not exist");
        require(projects[_projectId].creator == msg.sender, "Only creator can deactivate");
        projects[_projectId].isActive = false;
    }
}
