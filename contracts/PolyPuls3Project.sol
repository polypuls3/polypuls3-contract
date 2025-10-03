// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";

contract PolyPuls3Project is Initializable, UUPSUpgradeable, OwnableUpgradeable {
    // Structs
    struct Project {
        uint256 id;
        address creator;
        string name;
        string description;
        uint256 createdAt;
        bool isActive;
        string tags;
    }

    // State Variables
    uint256 public projectCount;

    mapping(uint256 => Project) public projects;

    // Events
    event ProjectCreated(uint256 indexed projectId, address indexed creator, string name, string description, string tags);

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
     * @dev Create a new project
     */
    function createProject(address _creator, string calldata _name, string calldata _description, string calldata _tags) external returns (uint256) {
        require(bytes(_name).length > 0, "Project name cannot be empty");

        uint256 projectId = projectCount++;

        projects[projectId] = Project({
            id: projectId,
            creator: _creator,
            name: _name,
            description: _description,
            tags: _tags,
            createdAt: block.timestamp,
            isActive: true
        });

        emit ProjectCreated(projectId, _creator, _name, _description, _tags);
        return projectId;
    }

    /**
     * @dev Get project details
     */
    function getProject(uint256 _projectId) external view returns (Project memory) {
        require(_projectId < projectCount, "Project does not exist");
        return projects[_projectId];
    }

    /**
     * @dev Check if project exists
     */
    function projectExists(uint256 _projectId) external view returns (bool) {
        return _projectId < projectCount;
    }

    /**
     * @dev Deactivate a project (only creator)
     */
    function deactivateProject(address _caller, uint256 _projectId) external {
        require(_projectId < projectCount, "Project does not exist");
        require(projects[_projectId].creator == _caller, "Only creator can deactivate");
        projects[_projectId].isActive = false;
    }
}
