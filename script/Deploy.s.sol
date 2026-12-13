// SPDX-License-Identifier: MIT
pragma solidity 0.8.19;
import {PortfolioMultisig} from "../src/PortfolioMultisig.sol";

interface DeployVm {
    function envAddress(string calldata) external returns (address);
    function startBroadcast() external;
    function stopBroadcast() external;
}

contract Deploy {
    DeployVm constant vm = DeployVm(address(uint160(uint256(keccak256("hevm cheat code")))));

    function run() external returns (PortfolioMultisig wallet) {
        require(block.chainid == 11155111, "Sepolia only");
        address[] memory list = new address[](3);
        list[0] = vm.envAddress("OWNER_1");
        list[1] = vm.envAddress("OWNER_2");
        list[2] = vm.envAddress("OWNER_3");
        vm.startBroadcast();
        wallet = new PortfolioMultisig(list, 2);
        vm.stopBroadcast();
    }
}
