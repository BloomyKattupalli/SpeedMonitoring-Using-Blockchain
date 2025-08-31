// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title ViolationAnalytics
 * @dev Tracks and analyzes violation patterns and system statistics
 */
contract ViolationAnalytics is AccessControl {

    bytes32 public constant RECORDER_ROLE = keccak256("RECORDER_ROLE");
    
    struct TimeSlot {
        uint256 violations;
        uint256 totalSpeed;
        uint256 uniqueVehicles;
        mapping(string => bool) vehiclesInSlot;
    }

    struct LocationStats {
        uint256 totalViolations;
        uint256 averageSpeed;
        uint256 peakHourViolations;
        uint256 lastViolationTime;
    }

    struct VehicleReputation {
        uint256 violationCount;
        uint256 lastViolationTime;
        uint256 totalPenalties;
        uint256 compliancePeriods;
        uint256 reputationScore; // 0-100
    }

    // Hourly statistics for the last 24 hours
    mapping(uint256 => TimeSlot) private hourlyStats;
    // Daily statistics for the last 30 days
    mapping(uint256 => TimeSlot) private dailyStats;
    // Statistics by location
    mapping(string => LocationStats) private locationStats;
    // Vehicle reputation tracking
    mapping(string => VehicleReputation) private vehicleReputation;

    // System-wide statistics
    uint256 private totalViolations;
    uint256 public totalPenaltiesCollected;
    uint256 public totalUniqueViolators;
    
    // Time-based constants
    uint256 private constant HOUR = 3600;
    uint256 private constant DAY = 24 * HOUR;
    uint256 private constant REPUTATION_DECAY_PERIOD = 30 days;
    uint256 private constant COMPLIANCE_REWARD = 5;
    uint256 private constant VIOLATION_PENALTY = 10;

    event ViolationRecorded(
        string indexed vehicleId,
        string location,
        uint256 speed,
        uint256 timestamp
    );
    event ReputationUpdated(
        string indexed vehicleId,
        uint256 oldScore,
        uint256 newScore
    );

    constructor() {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
    }

    /**
     * @dev Records a new violation for analytics
     */
    function recordViolation(
        string memory _vehicleId,
        string memory _location,
        uint256 _speed,
        uint256 _penalty
    ) external onlyRole(RECORDER_ROLE) {
        // Update time-based statistics
        uint256 currentHour = block.timestamp / HOUR;
        uint256 currentDay = block.timestamp / DAY;
        
        updateTimeSlot(hourlyStats[currentHour], _vehicleId, _speed);
        updateTimeSlot(dailyStats[currentDay], _vehicleId, _speed);
        
        // Update location statistics
        LocationStats storage location = locationStats[_location];
        location.totalViolations++;
        location.averageSpeed = ((location.averageSpeed * (location.totalViolations - 1)) + _speed) 
            / location.totalViolations;
        location.lastViolationTime = block.timestamp;
        
        // Update peak hour if current hour has more violations
        uint256 hourlyViolations = hourlyStats[currentHour].violations;
        if (hourlyViolations > location.peakHourViolations) {
            location.peakHourViolations = hourlyViolations;
        }

        // Update vehicle reputation
        updateVehicleReputation(_vehicleId, _penalty);

        totalViolations++;
        totalPenaltiesCollected += _penalty;
        
        emit ViolationRecorded(_vehicleId, _location, _speed, block.timestamp);
    }

    /**
     * @dev Updates statistics for a time slot
     */
    function updateTimeSlot(
        TimeSlot storage _slot,
        string memory _vehicleId,
        uint256 _speed
    ) private {
        _slot.violations++;
        _slot.totalSpeed += _speed;
        
        if (!_slot.vehiclesInSlot[_vehicleId]) {
            _slot.vehiclesInSlot[_vehicleId] = true;
            _slot.uniqueVehicles++;
        }
    }

    /**
     * @dev Updates vehicle reputation based on violations and compliance
     */
    function updateVehicleReputation(
        string memory _vehicleId,
        uint256 _penalty
    ) private {
        VehicleReputation storage rep = vehicleReputation[_vehicleId];
        
        // If this is a new violator
        if (rep.violationCount == 0) {
            totalUniqueViolators++;
        }

        // Calculate time since last violation
        if (rep.lastViolationTime > 0) {
            uint256 timeSinceLastViolation = block.timestamp - rep.lastViolationTime;
            uint256 compliancePeriods = timeSinceLastViolation / REPUTATION_DECAY_PERIOD;
            rep.compliancePeriods += compliancePeriods;
        }

        // Update violation metrics
        rep.violationCount++;
        rep.lastViolationTime = block.timestamp;
        rep.totalPenalties += _penalty;

        // Update reputation score
        uint256 oldScore = rep.reputationScore;
        uint256 newScore = calculateNewReputationScore(rep);
        rep.reputationScore = newScore;

        emit ReputationUpdated(_vehicleId, oldScore, newScore);
    }

    /**
     * @dev Calculates new reputation score based on violation history and compliance
     */
    function calculateNewReputationScore(VehicleReputation storage _rep) private view returns (uint256) {
        uint256 baseScore = 100;
        
        // Deduct points for violations
        uint256 violationPenalty = _rep.violationCount * VIOLATION_PENALTY;
        
        // Add points for compliance periods
        uint256 complianceBonus = _rep.compliancePeriods * COMPLIANCE_REWARD;
        
        // Calculate final score
        if (violationPenalty > baseScore) {
            return 0;
        }
        
        uint256 score = baseScore - violationPenalty + complianceBonus;
        return score > 100 ? 100 : score;
    }

    /**
     * @dev Gets hourly statistics for a specific hour
     */
    function getHourlyStats(uint256 _hour) external view returns (
        uint256 violations,
        uint256 averageSpeed,
        uint256 uniqueVehicles
    ) {
        TimeSlot storage slot = hourlyStats[_hour];
        return (
            slot.violations,
            slot.violations > 0 ? slot.totalSpeed / slot.violations : 0,
            slot.uniqueVehicles
        );
    }

    /**
     * @dev Gets location statistics
     */
    function getLocationStats(string memory _location) external view returns (
        uint256 totalViolations,
        uint256 averageSpeed,
        uint256 peakHourViolations,
        uint256 lastViolationTime
    ) {
        LocationStats storage stats = locationStats[_location];
        return (
            stats.totalViolations,
            stats.averageSpeed,
            stats.peakHourViolations,
            stats.lastViolationTime
        );
    }

    /**
     * @dev Gets vehicle reputation details
     */
    function getVehicleReputation(string memory _vehicleId) external view returns (
        uint256 violationCount,
        uint256 lastViolationTime,
        uint256 totalPenalties,
        uint256 compliancePeriods,
        uint256 reputationScore
    ) {
        VehicleReputation storage rep = vehicleReputation[_vehicleId];
        return (
            rep.violationCount,
            rep.lastViolationTime,
            rep.totalPenalties,
            rep.compliancePeriods,
            rep.reputationScore
        );
    }

    /**
     * @dev Gets system-wide statistics
     */
    function getSystemStats() external view returns (
        uint256 _totalViolations,
        uint256 _totalPenalties,
        uint256 _uniqueViolators
    ) {
        return (
            totalViolations,
            totalPenaltiesCollected,
            totalUniqueViolators
        );
    }
} 