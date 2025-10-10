// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";

/**
 * @title Treasury
 * @dev Contract to manage platform administration fees collected from polls
 */
contract Treasury is Initializable, UUPSUpgradeable, OwnableUpgradeable {
    // State Variables
    uint256 public totalFeesCollected;

    // Mapping to track fees collected from each poll
    mapping(uint256 => uint256) public pollFees;

    // Events
    event FeeReceived(uint256 indexed pollId, uint256 amount);
    event FeeWithdrawn(address indexed recipient, uint256 amount);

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
     * @dev Withdraw all fees to owner
     */
    function withdrawAll() external onlyOwner {
        uint256 balance = address(this).balance;
        require(balance > 0, "No funds to withdraw");

        (bool success, ) = owner().call{value: balance}("");
        require(success, "Withdrawal failed");

        emit FeeWithdrawn(owner(), balance);
    }

    /**
     * @dev Get contract balance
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
