// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

interface IVehicleRegistry {
    struct Vehicle {
        string licenseNumber;
        address owner;
        uint256 depositAmount;
        uint256 entryTime;
        bool isActive;
        uint256 totalPenalties;
    }

    function addPenalty(string memory _license, uint256 _amount) external;
    function getVehicleInfo(string memory _license) external view returns (Vehicle memory);
}

interface ICameraRegistry {
    function validateCameraSet(string[] memory _cameraIds) external view returns (bool);
}

interface IViolationAnalytics {
    function recordViolation(
        string memory _vehicleId,
        string memory _location,
        uint256 _speed,
        uint256 _penalty
    ) external;
}


contract ViolationRecorder is Ownable, Pausable, ReentrancyGuard {
    struct Violation {
        string licenseNumber;
        uint256 timestamp;
        uint256 speed; // average speed or max speed observed
        string location;
        string[] cameraIds;
        bool isValidated;
        bytes32 evidenceHash;
    }

    Violation[] private violations;
    mapping(string => uint256[]) private vehicleToViolationIds;
    mapping(string => uint256) private vehicleReputationScores;

    IVehicleRegistry private vehicleRegistry;
    ICameraRegistry private cameraRegistry;
    IViolationAnalytics private violationAnalytics;

    uint256 public constant MIN_SPEED_THRESHOLD = 20;
    uint256 public constant MAX_SPEED_THRESHOLD = 25;
    uint256 public constant PENALTY_AMOUNT = 500;
    uint256 public constant VIOLATION_THRESHOLD = 3;
    uint256 public constant MAX_REPUTATION_SCORE = 100;

    event ViolationRecorded(uint256 violationId, string license, uint256 speed, string[] cameras, string location);
    event ViolationValidated(uint256 violationId, bool isValidated);
    event ReputationUpdated(string license, uint256 newScore);
    event EvidenceAdded(uint256 violationId, bytes32 evidenceHash);

    constructor(
        address initialOwner,
        address _vehicleRegistry,
        address _cameraRegistry,
        address _violationAnalytics,
        address _safeDriverToken
    ) Ownable(initialOwner) {
        vehicleRegistry = IVehicleRegistry(_vehicleRegistry);
        cameraRegistry = ICameraRegistry(_cameraRegistry);
        violationAnalytics = IViolationAnalytics(_violationAnalytics);
    }
    function getViolationCount() external view returns (uint256) {
        return violations.length;
    }


    function recordCameraSpeeds(
        string memory _license,
        string memory _location,
        string[] memory _cameraIds,
        uint256[] memory _speeds,
        bytes32 _evidenceHash
    ) external whenNotPaused nonReentrant {
        require(_cameraIds.length == _speeds.length, "Mismatch in cameras and speeds");
        require(cameraRegistry.validateCameraSet(_cameraIds), "Invalid camera set");

        uint256 violationCount = 0;
        uint256 maxSpeed = 0;

        for (uint256 i = 0; i < _speeds.length; i++) {
            uint256 spd = _speeds[i];
            if (spd < MIN_SPEED_THRESHOLD || spd > MAX_SPEED_THRESHOLD) {
                violationCount++;
            }
            if (spd > maxSpeed) {
                maxSpeed = spd;
            }
        }

        if (violationCount <= VIOLATION_THRESHOLD) {
            return; // No violation recorded
        }

        Violation memory v = Violation({
            licenseNumber: _license,
            timestamp: block.timestamp,
            speed: maxSpeed,
            location: _location,
            cameraIds: _cameraIds,
            isValidated: false,
            evidenceHash: _evidenceHash
        });

        violations.push(v);
        uint256 violationId = violations.length - 1;
        vehicleToViolationIds[_license].push(violationId);

        emit ViolationRecorded(violationId, _license, maxSpeed, _cameraIds, _location);
        emit EvidenceAdded(violationId, _evidenceHash);
    }

    function validateAndPenalize(uint256 _violationId) external onlyOwner {
        require(_violationId < violations.length, "Invalid violation ID");

        Violation storage v = violations[_violationId];
        require(!v.isValidated, "Already validated");

        IVehicleRegistry.Vehicle memory vehicle = vehicleRegistry.getVehicleInfo(v.licenseNumber);
        require(vehicle.isActive, "Vehicle not active");

        v.isValidated = true;
        emit ViolationValidated(_violationId, true);

        vehicleRegistry.addPenalty(v.licenseNumber, PENALTY_AMOUNT);

        violationAnalytics.recordViolation(
            v.licenseNumber,
            v.location,
            v.speed,
            PENALTY_AMOUNT
        );

        updateReputationScore(v.licenseNumber, vehicle.owner);
    }

    function updateReputationScore(string memory _license, address _owner) private {
        uint256 validatedCount = getValidatedViolationCount(_license);
        uint256 recentViolations = 0;

        uint256[] storage ids = vehicleToViolationIds[_license];
        for (uint256 i = 0; i < ids.length; i++) {
            Violation storage v = violations[ids[i]];
            if (v.isValidated && block.timestamp - v.timestamp <= 365 days) {
                recentViolations++;
            }
        }

        uint256 newScore = recentViolations == 0
            ? MAX_REPUTATION_SCORE
            : MAX_REPUTATION_SCORE - (recentViolations * 10);

        if (newScore > MAX_REPUTATION_SCORE) newScore = 0;

        vehicleReputationScores[_license] = newScore;
        emit ReputationUpdated(_license, newScore);
    }

    function getValidatedViolationCount(string memory _license) public view returns (uint256) {
        uint256[] storage ids = vehicleToViolationIds[_license];
        uint256 count = 0;
        for (uint256 i = 0; i < ids.length; i++) {
            if (violations[ids[i]].isValidated) {
                count++;
            }
        }
        return count;
    }

    function getViolationsByVehicle(string memory _license) external view returns (Violation[] memory) {
        uint256[] storage ids = vehicleToViolationIds[_license];
        Violation[] memory result = new Violation[](ids.length);
        for (uint256 i = 0; i < ids.length; i++) {
            result[i] = violations[ids[i]];
        }
        return result;
    }

    function getReputationScore(string memory _license) external view returns (uint256) {
        return vehicleReputationScores[_license];
    }

    function pause() external onlyOwner {
        _pause();
    }

    function unpause() external onlyOwner {
        _unpause();
    }
}
