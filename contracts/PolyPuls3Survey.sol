// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";

contract PolyPuls3Survey is Initializable, UUPSUpgradeable, OwnableUpgradeable {
    // Structs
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
    uint256 public surveyCount;

    mapping(uint256 => Survey) public surveys;
    mapping(uint256 => mapping(address => SurveyResponse)) public surveyResponses; // surveyId => respondent => response
    mapping(uint256 => address[]) public surveyRespondents; // surveyId => array of respondents

    // Events
    event SurveyCreated(uint256 indexed surveyId, address indexed creator, uint256 indexed projectId, string title);
    event SurveyResponseSubmitted(uint256 indexed surveyId, address indexed respondent);
    event SurveyRewardClaimed(uint256 indexed surveyId, address indexed respondent, uint256 amount);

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
    modifier surveyExists(uint256 _surveyId) {
        require(_surveyId < surveyCount, "Survey does not exist");
        _;
    }

    modifier surveyActive(uint256 _surveyId) {
        require(surveys[_surveyId].isActive, "Survey is not active");
        require(block.timestamp < surveys[_surveyId].expiresAt, "Survey has expired");
        _;
    }

    /**
     * @dev Create a new survey
     */
    function createSurvey(
        address _creator,
        uint256 _projectId,
        string calldata _title,
        string calldata _description,
        string[] calldata _questions,
        uint256 _durationInDays
    ) external payable returns (uint256) {
        require(_questions.length > 0, "Survey must have at least 1 question");
        require(_questions.length <= 50, "Survey cannot have more than 50 questions");
        require(_durationInDays > 0, "Duration must be greater than 0");

        uint256 surveyId = surveyCount++;

        surveys[surveyId] = Survey({
            id: surveyId,
            creator: _creator,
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

        emit SurveyCreated(surveyId, _creator, _projectId, _title);
        return surveyId;
    }

    /**
     * @dev Submit a response to a survey
     */
    function respondToSurvey(address _respondent, uint256 _surveyId, string[] calldata _answers)
        external
        surveyExists(_surveyId)
        surveyActive(_surveyId)
    {
        require(_answers.length == surveys[_surveyId].questions.length, "Answer count must match question count");
        require(surveyResponses[_surveyId][_respondent].timestamp == 0, "Already responded to this survey");

        surveyResponses[_surveyId][_respondent] = SurveyResponse({
            surveyId: _surveyId,
            respondent: _respondent,
            answers: _answers,
            timestamp: block.timestamp,
            rewardClaimed: false
        });

        surveyRespondents[_surveyId].push(_respondent);
        surveys[_surveyId].totalResponses++;

        emit SurveyResponseSubmitted(_surveyId, _respondent);
    }

    /**
     * @dev Claim reward for completing a survey
     */
    function claimSurveyReward(address _claimer, uint256 _surveyId) external surveyExists(_surveyId) {
        SurveyResponse storage response = surveyResponses[_surveyId][_claimer];
        require(response.timestamp > 0, "No response found");
        require(!response.rewardClaimed, "Reward already claimed");
        require(block.timestamp >= surveys[_surveyId].expiresAt, "Survey has not ended yet");

        Survey storage survey = surveys[_surveyId];
        require(survey.rewardPool > 0, "No rewards available");

        uint256 rewardAmount = survey.rewardPool / survey.totalResponses;
        response.rewardClaimed = true;

        (bool success, ) = _claimer.call{value: rewardAmount}("");
        require(success, "Reward transfer failed");

        emit SurveyRewardClaimed(_surveyId, _claimer, rewardAmount);
    }

    /**
     * @dev Get survey details
     */
    function getSurvey(uint256 _surveyId) external view surveyExists(_surveyId) returns (Survey memory) {
        return surveys[_surveyId];
    }

    /**
     * @dev Get survey response from a user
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
     */
    function getSurveyRespondents(uint256 _surveyId) external view surveyExists(_surveyId) returns (address[] memory) {
        return surveyRespondents[_surveyId];
    }

    /**
     * @dev Deactivate a survey (only creator)
     */
    function deactivateSurvey(address _caller, uint256 _surveyId) external surveyExists(_surveyId) {
        require(surveys[_surveyId].creator == _caller, "Only creator can deactivate");
        surveys[_surveyId].isActive = false;
    }
}
