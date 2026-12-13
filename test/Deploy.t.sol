// SPDX-License-Identifier: MIT
pragma solidity 0.8.19;
import {Deploy} from "../script/Deploy.s.sol";
import {PortfolioMultisig} from "../src/PortfolioMultisig.sol";

interface DeployTestVm {
    function chainId(uint256) external;
    function setEnv(string calldata, string calldata) external;
    function expectRevert(bytes calldata) external;
}

contract DeployTest {
    DeployTestVm constant vm = DeployTestVm(address(uint160(uint256(keccak256("hevm cheat code")))));

    function testRejectMainnet() public {
        vm.chainId(1);
        Deploy d = new Deploy();
        vm.expectRevert(abi.encodeWithSignature("Error(string)", "Sepolia only"));
        d.run();
    }

    function testSepoliaConfiguration() public {
        vm.chainId(11155111);
        vm.setEnv("OWNER_1", "0x0000000000000000000000000000000000000011");
        vm.setEnv("OWNER_2", "0x0000000000000000000000000000000000000022");
        vm.setEnv("OWNER_3", "0x0000000000000000000000000000000000000033");
        PortfolioMultisig w = new Deploy().run();
        require(w.threshold() == 2 && w.ownerCount() == 3 && w.isOwner(address(0x22)));
    }
}
