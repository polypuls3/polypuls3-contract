// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import "./PolyPuls3Poll.sol";
import "./PolyPuls3Survey.sol";
import "./PolyPuls3Project.sol";

/**
 * @title PolyPuls3Dapp
 * @dev Main contract that orchestrates Poll, Survey, and Project contracts
 */
contract PolyPuls3Dapp is Initializable, UUPSUpgradeable, OwnableUpgradeable {
    // Child contract addresses
    PolyPuls3Poll public pollContract;
    PolyPuls3Survey public surveyContract;
    PolyPuls3Project public projectContract;

    // Events
    event ContractsUpdated(address pollContract, address surveyContract, address projectContract);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @dev Initialize the contract
     */
    function initialize(
        address _pollContract,
        address _surveyContract,
        address _projectContract
    ) public initializer {
        __Ownable_init(msg.sender);
        __UUPSUpgradeable_init();

        pollContract = PolyPuls3Poll(_pollContract);
        surveyContract = PolyPuls3Survey(_surveyContract);
        projectContract = PolyPuls3Project(_projectContract);
    }

    /**
     * @dev Required by the UUPS proxy pattern
     */
    function _authorizeUpgrade(address newImplementation) internal override onlyOwner {}

    /**
     * @dev Update child contract addresses (owner only)
     */
    function updateContracts(
        address _pollContract,
        address _surveyContract,
        address _projectContract
    ) external onlyOwner {
        pollContract = PolyPuls3Poll(_pollContract);
        surveyContract = PolyPuls3Survey(_surveyContract);
        projectContract = PolyPuls3Project(_projectContract);

        emit ContractsUpdated(_pollContract, _surveyContract, _projectContract);
    }

    // ==================== Poll Functions ====================

    /**
     * @dev Creates a new poll funded with POL (native token)
     */
    function createPoll(
        string calldata _question,
        string[] calldata _options,
        uint256 _durationInDays,
        string calldata _category,
        uint256 _projectId,
        string calldata _votingType,
        string calldata _visibility
    ) external payable returns (uint256) {
        // Validate project exists if projectId is provided
        if (_projectId > 0) {
            require(projectContract.projectExists(_projectId), "Project does not exist");
        }

        return pollContract.createPoll{value: msg.value}(
            msg.sender,
            _question,
            _options,
            _durationInDays,
            _category,
            _projectId,
            _votingType,
            _visibility
        );
    }

    /**
     * @dev Creates a new poll funded with PULSE tokens
     * @notice Caller must have approved PULSE spending to this contract before calling
     */
    function createPollWithPulse(
        string calldata _question,
        string[] calldata _options,
        uint256 _durationInDays,
        string calldata _category,
        uint256 _projectId,
        string calldata _votingType,
        string calldata _visibility,
        uint256 _pulseAmount
    ) external returns (uint256) {
        // Validate project exists if projectId is provided
        if (_projectId > 0) {
            require(projectContract.projectExists(_projectId), "Project does not exist");
        }

        return pollContract.createPollWithPulse(
            msg.sender,
            _question,
            _options,
            _durationInDays,
            _category,
            _projectId,
            _votingType,
            _visibility,
            _pulseAmount
        );
    }

    /**
     * @dev Submit a response to a poll
     */
    function respondToPoll(uint256 _pollId, uint256 _optionIndex) external {
        pollContract.respondToPoll(msg.sender, _pollId, _optionIndex);
    }

    /**
     * @dev Claim poll reward
     */
    function claimPollReward(uint256 _pollId) external {
        pollContract.claimPollReward(msg.sender, _pollId);
    }

    /**
     * @dev Get poll details
     */
    function getPoll(uint256 _pollId) external view returns (PolyPuls3Poll.Poll memory) {
        return pollContract.getPoll(_pollId);
    }

    /**
     * @dev Get poll results
     */
    function getPollResults(uint256 _pollId) external view returns (uint256[] memory) {
        return pollContract.getPollResults(_pollId);
    }

    /**
     * @dev Get poll respondents
     */
    function getPollRespondents(uint256 _pollId) external view returns (address[] memory) {
        return pollContract.getPollRespondents(_pollId);
    }

    /**
     * @dev End voting for a poll
     */
    function endVoting(uint256 _pollId) external {
        pollContract.endVoting(msg.sender, _pollId);
    }

    /**
     * @dev Enable claiming for a poll
     */
    function enableClaiming(uint256 _pollId) external {
        pollContract.enableClaiming(msg.sender, _pollId);
    }

    /**
     * @dev Disable claiming for a poll
     */
    function disableClaiming(uint256 _pollId) external {
        pollContract.disableClaiming(msg.sender, _pollId);
    }

    /**
     * @dev Get poll status
     */
    function getPollStatus(uint256 _pollId) external view returns (PolyPuls3Poll.PollStatus) {
        return pollContract.getPollStatus(_pollId);
    }

    /**
     * @dev Close a poll and transfer platform fee to treasury
     */
    function closePoll(uint256 _pollId) external {
        pollContract.closePoll(_pollId);
    }

    /**
     * @dev Update platform fee percentage (owner only)
     */
    function updatePlatformFee(uint256 _newFeePercentage) external onlyOwner {
        pollContract.updatePlatformFee(_newFeePercentage);
    }

    /**
     * @dev Update treasury address (owner only)
     */
    function updateTreasuryAddress(address _newTreasuryAddress) external onlyOwner {
        pollContract.updateTreasuryAddress(_newTreasuryAddress);
    }

    /**
     * @dev Set PULSE token address (owner only)
     */
    function setPulseToken(address _pulseToken) external onlyOwner {
        pollContract.setPulseToken(_pulseToken);
    }

    /**
     * @dev Get PULSE token address
     */
    function getPulseToken() external view returns (address) {
        return address(pollContract.pulseToken());
    }

    /**
     * @dev Get platform fee percentage
     */
    function getPlatformFeePercentage() external view returns (uint256) {
        return pollContract.platformFeePercentage();
    }

    /**
     * @dev Get treasury address
     */
    function getTreasuryAddress() external view returns (address) {
        return pollContract.treasuryAddress();
    }

    /**
     * @dev Activate a poll (enables claiming)
     * @notice Legacy function - prefer using enableClaiming instead
     */
    function activatePoll(uint256 _pollId) external {
        pollContract.activatePoll(msg.sender, _pollId);
    }

    /**
     * @dev Deactivate a poll (disables claiming)
     * @notice Legacy function - prefer using disableClaiming or endVoting instead
     */
    function deactivatePoll(uint256 _pollId) external {
        pollContract.deactivatePoll(msg.sender, _pollId);
    }

    /**
     * @dev Get total poll count
     */
    function pollCount() external view returns (uint256) {
        return pollContract.pollCount();
    }

    // ==================== Survey Functions ====================

    /**
     * @dev Create a new survey
     */
    function createSurvey(
        uint256 _projectId,
        string calldata _title,
        string calldata _description,
        string[] calldata _questions,
        uint256 _durationInDays
    ) external payable returns (uint256) {
        // Validate project exists
        require(projectContract.projectExists(_projectId), "Project does not exist");

        return surveyContract.createSurvey{value: msg.value}(
            msg.sender,
            _projectId,
            _title,
            _description,
            _questions,
            _durationInDays
        );
    }

    /**
     * @dev Submit a response to a survey
     */
    function respondToSurvey(uint256 _surveyId, string[] calldata _answers) external {
        surveyContract.respondToSurvey(msg.sender, _surveyId, _answers);
    }

    /**
     * @dev Claim survey reward
     */
    function claimSurveyReward(uint256 _surveyId) external {
        surveyContract.claimSurveyReward(msg.sender, _surveyId);
    }

    /**
     * @dev Get survey details
     */
    function getSurvey(uint256 _surveyId) external view returns (PolyPuls3Survey.Survey memory) {
        return surveyContract.getSurvey(_surveyId);
    }

    /**
     * @dev Get survey response
     */
    function getSurveyResponse(uint256 _surveyId, address _respondent)
        external
        view
        returns (PolyPuls3Survey.SurveyResponse memory)
    {
        return surveyContract.getSurveyResponse(_surveyId, _respondent);
    }

    /**
     * @dev Get survey respondents
     */
    function getSurveyRespondents(uint256 _surveyId) external view returns (address[] memory) {
        return surveyContract.getSurveyRespondents(_surveyId);
    }

    /**
     * @dev Deactivate a survey
     */
    function deactivateSurvey(uint256 _surveyId) external {
        surveyContract.deactivateSurvey(msg.sender, _surveyId);
    }

    /**
     * @dev Get total survey count
     */
    function surveyCount() external view returns (uint256) {
        return surveyContract.surveyCount();
    }

    // ==================== Project Functions ====================

    /**
     * @dev Create a new project
     */
    function createProject(
        string calldata _name,
        string calldata _description,
        string calldata _tags
    ) external returns (uint256) {
        return projectContract.createProject(msg.sender, _name, _description, _tags);
    }

    /**
     * @dev Get project details
     */
    function getProject(uint256 _projectId) external view returns (PolyPuls3Project.Project memory) {
        return projectContract.getProject(_projectId);
    }

    /**
     * @dev Deactivate a project
     */
    function deactivateProject(uint256 _projectId) external {
        projectContract.deactivateProject(msg.sender, _projectId);
    }

    /**
     * @dev Get total project count
     */
    function projectCount() external view returns (uint256) {
        return projectContract.projectCount();
    }
}
