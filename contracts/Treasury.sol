// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

/**
 * @title Treasury
 * @dev Contract to manage platform administration fees collected from polls
 * @notice Supports both POL (native token) and PULSE (ERC20) fees
 */
contract Treasury is Initializable, UUPSUpgradeable, OwnableUpgradeable {
    using SafeERC20 for IERC20;

    // State Variables
    uint256 public totalFeesCollected;

    // Mapping to track fees collected from each poll (POL)
    mapping(uint256 => uint256) public pollFees;

    // PULSE token support
    IERC20 public pulseToken;
    uint256 public totalPulseFeesCollected;
    mapping(uint256 => uint256) public pollPulseFees;

    // Events
    event FeeReceived(uint256 indexed pollId, uint256 amount);
    event FeeWithdrawn(address indexed recipient, uint256 amount);
    event PulseFeeReceived(uint256 indexed pollId, uint256 amount);
    event PulseFeeWithdrawn(address indexed recipient, uint256 amount);
    event PulseTokenUpdated(address newPulseToken);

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

    /**
     * @dev Receive platform fees from a poll
     * @param _pollId The poll ID that generated this fee
     */
    function receiveFee(uint256 _pollId) external payable {
        require(msg.value > 0, "Fee amount must be greater than 0");

        pollFees[_pollId] += msg.value;
        totalFeesCollected += msg.value;

        emit FeeReceived(_pollId, msg.value);
    }

    /**
     * @dev Withdraw fees to a specified address (only owner)
     * @param _recipient Address to receive the fees
     * @param _amount Amount to withdraw
     */
    function withdrawFees(address payable _recipient, uint256 _amount) external onlyOwner {
        require(_recipient != address(0), "Invalid recipient address");
        require(_amount > 0, "Amount must be greater than 0");
        require(address(this).balance >= _amount, "Insufficient balance");

        (bool success, ) = _recipient.call{value: _amount}("");
        require(success, "Withdrawal failed");

        emit FeeWithdrawn(_recipient, _amount);
    }

    /**
     * @dev Withdraw all POL fees to owner
     */
    function withdrawAll() external onlyOwner {
        uint256 balance = address(this).balance;
        require(balance > 0, "No funds to withdraw");

        (bool success, ) = owner().call{value: balance}("");
        require(success, "Withdrawal failed");

        emit FeeWithdrawn(owner(), balance);
    }

    // ==================== PULSE Token Functions ====================

    /**
     * @dev Set PULSE token address (only owner)
     * @param _pulseToken Address of the PULSE ERC20 token contract
     */
    function setPulseToken(address _pulseToken) external onlyOwner {
        require(_pulseToken != address(0), "Invalid PULSE token address");
        pulseToken = IERC20(_pulseToken);
        emit PulseTokenUpdated(_pulseToken);
    }

    /**
     * @dev Record PULSE fees received from a poll
     * @param _pollId The poll ID that generated this fee
     * @param _amount Amount of PULSE tokens received
     * @notice PULSE tokens are transferred directly to Treasury via safeTransfer before this call
     */
    function recordPulseFee(uint256 _pollId, uint256 _amount) external {
        require(_amount > 0, "Amount must be greater than 0");

        pollPulseFees[_pollId] += _amount;
        totalPulseFeesCollected += _amount;

        emit PulseFeeReceived(_pollId, _amount);
    }

    /**
     * @dev Withdraw PULSE fees to a specified address (only owner)
     * @param _recipient Address to receive the PULSE fees
     * @param _amount Amount of PULSE to withdraw
     */
    function withdrawPulseFees(address _recipient, uint256 _amount) external onlyOwner {
        require(_recipient != address(0), "Invalid recipient address");
        require(_amount > 0, "Amount must be greater than 0");
        require(address(pulseToken) != address(0), "PULSE token not configured");
        require(pulseToken.balanceOf(address(this)) >= _amount, "Insufficient PULSE balance");

        pulseToken.safeTransfer(_recipient, _amount);

        emit PulseFeeWithdrawn(_recipient, _amount);
    }

    /**
     * @dev Withdraw all PULSE fees to owner
     */
    function withdrawAllPulse() external onlyOwner {
        require(address(pulseToken) != address(0), "PULSE token not configured");
        uint256 balance = pulseToken.balanceOf(address(this));
        require(balance > 0, "No PULSE to withdraw");

        pulseToken.safeTransfer(owner(), balance);

        emit PulseFeeWithdrawn(owner(), balance);
    }

    /**
     * @dev Get PULSE balance held by treasury
     */
    function getPulseBalance() external view returns (uint256) {
        if (address(pulseToken) == address(0)) {
            return 0;
        }
        return pulseToken.balanceOf(address(this));
    }

    /**
     * @dev Get PULSE fees collected from a specific poll
     */
    function getPollPulseFees(uint256 _pollId) external view returns (uint256) {
        return pollPulseFees[_pollId];
    }

    /**
     * @dev Get contract POL balance
     */
    function getBalance() external view returns (uint256) {
        return address(this).balance;
    }

    /**
     * @dev Get fees collected from a specific poll
     */
    function getPollFees(uint256 _pollId) external view returns (uint256) {
        return pollFees[_pollId];
    }

    /**
     * @dev Fallback function to receive ETH
     */
    receive() external payable {
        totalFeesCollected += msg.value;
    }
}
