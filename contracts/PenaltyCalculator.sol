// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/access/Ownable.sol";

contract PenaltyCalculator {
    uint256 public constant CAMERA_THRESHOLD = 3;
    uint256 public constant FIXED_PENALTY = 500;

    /**
     * @notice Returns the flat penalty if violations exceed threshold
     * @param camerasOutOfRange Number of cameras detecting out-of-range speed
     */
    function getPenaltyBasedOnCameras(uint256 camerasOutOfRange) external pure returns (uint256) {
        if (camerasOutOfRange > CAMERA_THRESHOLD) {
            return FIXED_PENALTY;
        }
        return 0;
    }
}
