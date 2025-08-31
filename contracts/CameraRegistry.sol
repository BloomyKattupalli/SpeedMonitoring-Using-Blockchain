// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/**
 * @title CameraRegistry
 * @dev Manages the registration and validation of trusted cameras in the system
 */
contract CameraRegistry is AccessControl, Pausable, ReentrancyGuard {
    bytes32 public constant CAMERA_ADMIN_ROLE = keccak256("CAMERA_ADMIN_ROLE");
    bytes32 public constant VALIDATOR_ROLE = keccak256("VALIDATOR_ROLE");

    struct Camera {
        string cameraId;
        string location;
        uint256 installationDate;
        bool isActive;
        uint256 lastMaintenanceDate;
        uint256 totalViolationsRecorded;
        address[] authorizedMaintainers;
        mapping(uint256 => MaintenanceRecord) maintenanceHistory;
    }

    struct MaintenanceRecord {
        uint256 date;
        string description;
        address maintainer;
        bool success;
    }

    struct CameraMetrics {
        uint256 totalViolations;
        uint256 lastViolationTimestamp;
        uint256 uptime;
        uint256 accuracyScore;
    }

    mapping(string => Camera) private cameras;
    mapping(string => CameraMetrics) private cameraMetrics;
    string[] private activeCameraIds;

    uint256 public minRequiredCameras = 3;
    uint256 public maintenanceInterval = 30 days;

    event CameraRegistered(string cameraId, string location, uint256 timestamp);
    event CameraDeactivated(string cameraId, uint256 timestamp);
    event MaintenancePerformed(string cameraId, uint256 date, address maintainer);
    event ViolationRecorded(string cameraId, uint256 timestamp);
    event AccuracyScoreUpdated(string cameraId, uint256 newScore);

    constructor() {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(CAMERA_ADMIN_ROLE, msg.sender);
    }

    /**
     * @dev Registers a new camera in the system
     * @param _cameraId Unique identifier for the camera
     * @param _location Physical location description
     * @param _maintainers Array of addresses authorized to maintain the camera
     */
    function registerCamera(
        string memory _cameraId,
        string memory _location,
        address[] memory _maintainers
    ) external onlyRole(CAMERA_ADMIN_ROLE) {
        require(cameras[_cameraId].installationDate == 0, "Camera already registered");
        
        Camera storage newCamera = cameras[_cameraId];
        newCamera.cameraId = _cameraId;
        newCamera.location = _location;
        newCamera.installationDate = block.timestamp;
        newCamera.isActive = true;
        newCamera.lastMaintenanceDate = block.timestamp;
        newCamera.authorizedMaintainers = _maintainers;

        activeCameraIds.push(_cameraId);
        
        emit CameraRegistered(_cameraId, _location, block.timestamp);
    }

    /**
     * @dev Records a maintenance activity for a camera
     * @param _cameraId Camera identifier
     * @param _description Maintenance activity description
     * @param _success Whether maintenance was successful
     */
    function recordMaintenance(
        string memory _cameraId,
        string memory _description,
        bool _success
    ) external nonReentrant {
        Camera storage camera = cameras[_cameraId];
        require(camera.installationDate != 0, "Camera not registered");
        require(isAuthorizedMaintainer(msg.sender, _cameraId), "Unauthorized maintainer");

        uint256 maintenanceCount = camera.totalViolationsRecorded;
        camera.maintenanceHistory[maintenanceCount] = MaintenanceRecord({
            date: block.timestamp,
            description: _description,
            maintainer: msg.sender,
            success: _success
        });

        camera.lastMaintenanceDate = block.timestamp;
        
        emit MaintenancePerformed(_cameraId, block.timestamp, msg.sender);
    }

    /**
     * @dev Updates the accuracy score of a camera
     * @param _cameraId Camera identifier
     * @param _newScore New accuracy score (0-100)
     */
    function updateAccuracyScore(
        string memory _cameraId,
        uint256 _newScore
    ) external onlyRole(VALIDATOR_ROLE) {
        require(_newScore <= 100, "Invalid score range");
        require(cameras[_cameraId].isActive, "Camera not active");

        cameraMetrics[_cameraId].accuracyScore = _newScore;
        emit AccuracyScoreUpdated(_cameraId, _newScore);
    }

    /**
     * @dev Records a violation detected by a camera
     * @param _cameraId Camera identifier
     */
    function recordViolation(string memory _cameraId) external onlyRole(VALIDATOR_ROLE) {
        require(cameras[_cameraId].isActive, "Camera not active");
        
        cameras[_cameraId].totalViolationsRecorded++;
        cameraMetrics[_cameraId].totalViolations++;
        cameraMetrics[_cameraId].lastViolationTimestamp = block.timestamp;
        
        emit ViolationRecorded(_cameraId, block.timestamp);
    }

    /**
     * @dev Checks if a set of cameras is valid for violation consensus
     * @param _cameraIds Array of camera identifiers
     * @return bool Whether the camera set is valid
     */
    function validateCameraSet(string[] memory _cameraIds) external view returns (bool) {
        if (_cameraIds.length < minRequiredCameras) return false;

        uint256 activeCount = 0;
        uint256 totalAccuracy = 0;

        for (uint256 i = 0; i < _cameraIds.length; i++) {
            if (cameras[_cameraIds[i]].isActive) {
                activeCount++;
                totalAccuracy += cameraMetrics[_cameraIds[i]].accuracyScore;
            }
        }

        return activeCount >= minRequiredCameras && (totalAccuracy / activeCount) >= 70;
    }

    /**
     * @dev Gets camera details
     * @param _cameraId Camera identifier
     * @return location Camera location
     * @return installationDate Camera installation date
     * @return isActive Camera active status
     * @return lastMaintenance Last maintenance date
     * @return totalViolations Total violations recorded
     * @return accuracyScore Camera accuracy score
     */
    function getCameraDetails(string memory _cameraId) 
        external 
        view 
        returns (
            string memory location,
            uint256 installationDate,
            bool isActive,
            uint256 lastMaintenance,
            uint256 totalViolations,
            uint256 accuracyScore
        ) 
    {
        Camera storage camera = cameras[_cameraId];
        CameraMetrics storage metrics = cameraMetrics[_cameraId];
        
        return (
            camera.location,
            camera.installationDate,
            camera.isActive,
            camera.lastMaintenanceDate,
            metrics.totalViolations,
            metrics.accuracyScore
        );
    }
    function getValidatorRole() external pure returns (bytes32) {
        return VALIDATOR_ROLE;
    }


    /**
     * @dev Checks if an address is authorized to maintain a camera
     * @param _maintainer Maintainer address
     * @param _cameraId Camera identifier
     */
    function isAuthorizedMaintainer(address _maintainer, string memory _cameraId) 
        public 
        view 
        returns (bool) 
    {
        address[] storage maintainers = cameras[_cameraId].authorizedMaintainers;
        for (uint256 i = 0; i < maintainers.length; i++) {
            if (maintainers[i] == _maintainer) return true;
        }
        return false;
    }

    /**
     * @dev Pauses the contract
     */
    function pause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        _pause();
    }

    /**
     * @dev Unpauses the contract
     */
    function unpause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        _unpause();
    }
} 