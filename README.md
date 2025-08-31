# Vehicle Speed Monitoring Blockchain Project

## Overview
This project is a blockchain-based vehicle speed monitoring and penalty system, designed for educational purposes as part of a blockchain course. It leverages Ethereum smart contracts (using Solidity) and the Hardhat development environment to simulate a decentralized, transparent, and tamper-proof system for monitoring vehicle speeds, recording violations, and managing penalties and rewards.

## Key Features
- **Camera Registry**: Registers and manages speed cameras in the system.
- **Vehicle Registry**: Registers vehicles and their owners.
- **Violation Recorder**: Records speed violations detected by cameras.
- **Penalty Calculator**: Calculates penalties for speed violations based on configurable rules.
- **SafeDriverToken**: ERC20 token that rewards safe drivers and can be used for incentives.
- **Violation Analytics**: Provides analytics and statistics on recorded violations.

## Smart Contracts
- `CameraRegistry.sol`: Manages camera registration and verification.
- `VehicleRegistry.sol`: Handles vehicle and owner registration.
- `ViolationRecorder.sol`: Records violations and interacts with other contracts.
- `PenaltyCalculator.sol`: Calculates penalties for violations.
- `SafeDriverToken.sol`: ERC20 token for rewarding safe drivers.
- `ViolationAnalytics.sol`: Offers analytics on violations.

## Project Structure
- `contracts/`: Solidity smart contracts.
- `scripts/`: Deployment scripts for Hardhat.
- `test/`: JavaScript test files for smart contracts.
- `artifacts/`: Compiled contract artifacts (auto-generated).
- `demo/`, `simulation/`: (Optional) Demo and simulation scripts.

## How It Works
1. **Cameras and vehicles are registered** on the blockchain.
2. **Speed violations are detected** by cameras and recorded via the `ViolationRecorder` contract.
3. **Penalties are calculated** and assigned to violators using the `PenaltyCalculator` contract.
4. **Safe drivers are rewarded** with `SafeDriverToken` tokens.
5. **Analytics** can be generated to study violation patterns and system effectiveness.

## Getting Started
1. Install dependencies:
   ```sh
   npm install
   ```
2. Compile contracts:
   ```sh
   npx hardhat compile
   ```
3. Run tests:
   ```sh
   npx hardhat test
   ```
4. Deploy contracts (example for localhost):
   ```sh
   npx hardhat run scripts/deploy.js --network localhost
   ```

## Requirements
- Node.js & npm
- Hardhat
- (Optional) Ganache for local blockchain simulation

