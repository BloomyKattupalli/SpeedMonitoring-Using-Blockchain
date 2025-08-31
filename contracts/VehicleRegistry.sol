// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/access/Ownable.sol";

contract VehicleRegistry {
    struct Vehicle {
        string licenseNumber;
        address owner;
        uint256 depositAmount;
        uint256 entryTime;
        bool isActive;
        uint256 totalPenalties;
    }

    mapping(string => Vehicle) private vehicles;
    uint256 public constant MIN_DEPOSIT = 1 ether;

    event VehicleRegistered(string license, address owner, uint256 deposit);
    event VehicleExited(string license, address owner, uint256 refund);
    event PenaltyAdded(string license, uint256 amount, uint256 totalPenalties);

    function registerVehicle(string memory _license) external payable {
        require(msg.value >= MIN_DEPOSIT, "Insufficient deposit");
        require(vehicles[_license].owner == address(0), "Vehicle already registered");
        vehicles[_license] = Vehicle({
            licenseNumber: _license,
            owner: msg.sender,
            depositAmount: msg.value,
            entryTime: block.timestamp,
            isActive: true,
            totalPenalties: 0
        });
        emit VehicleRegistered(_license, msg.sender, msg.value);
    }
    function isRegistered(string memory _license) public view returns (bool) {
        return vehicles[_license].owner != address(0);
    }

    

    function getVehicleInfo(string memory _license) external view returns (Vehicle memory) {
        require(vehicles[_license].owner != address(0), "Vehicle not found");
        return vehicles[_license];
    }

    function processExit(string memory _license) external returns (uint256 refund) {
        Vehicle storage v = vehicles[_license];
        require(v.owner == msg.sender, "Not vehicle owner");
        require(v.isActive, "Vehicle already exited");
        v.isActive = false;
        uint256 penalty = v.totalPenalties;
        uint256 deposit = v.depositAmount;
        refund = deposit > penalty ? deposit - penalty : 0;
        if (refund > 0) {
            payable(msg.sender).transfer(refund);
        }
        emit VehicleExited(_license, msg.sender, refund);
        return refund;
    }

    event PenaltyAdded(string license, uint256 newTotal);

function addPenalty(string memory _license, uint256 _amount) external {
    require(vehicles[_license].owner != address(0), "Vehicle not found");
    vehicles[_license].totalPenalties += _amount;

    emit PenaltyAdded(_license, vehicles[_license].totalPenalties);
}

}