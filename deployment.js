// scripts/deployment.js
const hre = require("hardhat");
const fs = require("fs");

async function main() {
  const [deployer] = await hre.ethers.getSigners();
  console.log(" Deploying and setting up with account:", deployer.address);

  // Deploy contracts
  const VehicleRegistry = await hre.ethers.getContractFactory("VehicleRegistry");
  const vehicleRegistry = await VehicleRegistry.deploy();
  await vehicleRegistry.waitForDeployment();
  const vehicleRegistryAddr = await vehicleRegistry.getAddress();

  const PenaltyCalculator = await hre.ethers.getContractFactory("PenaltyCalculator");
  const penaltyCalculator = await PenaltyCalculator.deploy();
  await penaltyCalculator.waitForDeployment();

  const CameraRegistry = await hre.ethers.getContractFactory("CameraRegistry");
  const cameraRegistry = await CameraRegistry.deploy();
  await cameraRegistry.waitForDeployment();
  const cameraRegistryAddr = await cameraRegistry.getAddress();

  const ViolationAnalytics = await hre.ethers.getContractFactory("ViolationAnalytics");
  const violationAnalytics = await ViolationAnalytics.deploy();
  await violationAnalytics.waitForDeployment();
  const violationAnalyticsAddr = await violationAnalytics.getAddress();

  const ViolationRecorder = await hre.ethers.getContractFactory("ViolationRecorder");
  const violationRecorder = await ViolationRecorder.deploy(
    deployer.address,
    vehicleRegistryAddr,
    cameraRegistryAddr,
    violationAnalyticsAddr,
    hre.ethers.ZeroAddress
  );
  await violationRecorder.waitForDeployment();
  const violationRecorderAddr = await violationRecorder.getAddress();

  const recorderRole = await violationAnalytics.RECORDER_ROLE();
  await violationAnalytics.grantRole(recorderRole, violationRecorderAddr);

  // Setup scenario
  const scenario = JSON.parse(fs.readFileSync("./scenario1.json", "utf8"));
  const { cameras, vehicles } = scenario;
  const dummyHash = hre.ethers.keccak256(hre.ethers.toUtf8Bytes("evidence"));
  const deposit = hre.ethers.parseEther("1.5");

  const cameraReg = await hre.ethers.getContractAt("CameraRegistry", cameraRegistryAddr);
  const vehicleReg = await hre.ethers.getContractAt("VehicleRegistry", vehicleRegistryAddr);
  const recorder = await hre.ethers.getContractAt("ViolationRecorder", violationRecorderAddr);

  const VALIDATOR_ROLE = await cameraReg.getValidatorRole();
  await cameraReg.grantRole(VALIDATOR_ROLE, deployer.address);

  for (const cam of cameras) {
    try {
      await (await cameraReg.registerCamera(cam, "Campus", [deployer.address])).wait();
      await (await cameraReg.updateAccuracyScore(cam, 90)).wait();
    } catch (err) {
      console.error(`Failed to register camera ${cam}:`, err.message);
    }
  }

  let violationIndices = [];

  for (const { license, speeds } of vehicles) {
    try {
      await (await vehicleReg.registerVehicle(license, { value: deposit })).wait();
    } catch (err) {
      console.error(`Failed to register vehicle ${license}:`, err.message);
      continue;
    }

    const violatingCameras = [];
    const violatingSpeeds = [];

    for (let i = 0; i < cameras.length; i++) {
      if (speeds[i] < 20 || speeds[i] > 25) {
        violatingCameras.push(cameras[i]);
        violatingSpeeds.push(speeds[i]);
      }
    }

    if (violatingCameras.length > 3) {
      try {
        await (await recorder.recordCameraSpeeds(
          license,
          "MainGate",
          violatingCameras,
          violatingSpeeds,
          dummyHash
        )).wait();

        console.log(` ${license} had ${violatingCameras.length} violations. Violation recorded.`);
        violationIndices.push(violationIndices.length);
      } catch (err) {
        console.error(` Error for vehicle ${license}:`, err.message);
      }
    } else {
      console.log(`${license} had ${violatingCameras.length} violations (≤3). No penalty.`);
    }
  }

  // Validate violations
  for (const i of violationIndices) {
    try {
      await (await recorder.validateAndPenalize(i)).wait();
    } catch (err) {
      console.error(` Error validating violation #${i}:`, err.message);
    }
  }

  // Display ViolationRecorded Events
  const provider = new hre.ethers.JsonRpcProvider("http://127.0.0.1:8545");
  const contract = new hre.ethers.Contract(
    violationRecorderAddr,
    ViolationRecorder.interface.fragments,
    provider
  );

  try {
    const filter = contract.filters.ViolationRecorded();
    const events = await contract.queryFilter(filter, 0, "latest");

    if (events.length === 0) {
      console.log("ℹNo 'ViolationRecorded' events found.");
    } else {
      console.log(`\n Found ${events.length} 'ViolationRecorded' event(s):`);
      console.log("----------------------------------------------------");

      for (const event of events) {
        const block = await provider.getBlock(event.blockNumber);
        console.log(`\n Block #${event.blockNumber}`);
        console.log(`Tx Hash: ${event.transactionHash}`);
        console.log(`Time: ${new Date(block.timestamp * 1000).toLocaleString()}`);
        console.log(` License: ${event.args.license}`);
        console.log(` Speed: ${event.args.speed}`);
        console.log(` Location: ${event.args.location}`);
        console.log(` Cameras: ${event.args.cameras.join(", ")}`);
        console.log("----------------------------------------------------");
      }
    }
  } catch (err) {
    console.error(" Error querying events:", err.message);
  }
}

main().catch((err) => {
  console.error(" Script failed:", err);
  process.exit(1);
});
