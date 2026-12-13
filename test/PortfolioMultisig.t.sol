// SPDX-License-Identifier: MIT
pragma solidity 0.8.19;
import {PortfolioMultisig} from "../src/PortfolioMultisig.sol";

interface Vm {
    function prank(address) external;
    function deal(address, uint256) external;
    function expectRevert(bytes4) external;
}

contract Receiver {
    uint256 public number;

    function set(uint256 n) external payable {
        number = n;
    }

    function fail() external pure {
        revert("recipient failure");
    }
}

contract FalseReturningToken {
    function transfer(address, uint256) external pure returns (bool) {
        return false;
    }
}

contract ReentrantReceiver {
    PortfolioMultisig wallet;
    uint256 next;
    bool public blocked;
    bytes4 public failure;

    constructor(PortfolioMultisig w, uint256 n) {
        wallet = w;
        next = n;
    }

    receive() external payable {
        (bool success, bytes memory reason) = address(wallet).call(abi.encodeCall(wallet.execute, (next)));
        if (reason.length >= 4) failure = bytes4(reason);
        blocked = !success;
    }
}

contract PortfolioMultisigTest {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    PortfolioMultisig w;
    Receiver receiver;
    address constant A = address(0xA1);
    address constant B = address(0xB2);
    address constant C = address(0xC3);
    address constant STRANGER = address(0xD4);

    function setUp() public {
        address[] memory list = new address[](3);
        list[0] = A;
        list[1] = B;
        list[2] = C;
        w = new PortfolioMultisig(list, 2);
        receiver = new Receiver();
        vm.deal(address(w), 10 ether);
    }

    function submit(address target, uint256 value, bytes memory data) internal returns (uint256) {
        vm.prank(A);
        return w.submit(target, value, data);
    }

    function approve(uint256 id) internal {
        vm.prank(A);
        w.confirm(id);
        vm.prank(B);
        w.confirm(id);
    }

    function testConfiguration() public view {
        require(w.threshold() == 2 && w.ownerCount() == 3 && w.isOwner(C));
        require(w.transactionCount() == 0 && w.owners(0) == A);
        require(keccak256(bytes(w.DEPLOYMENT_CREDIT())) == keccak256("deployed by M.R.M"));
    }

    function testInvalidConstructors() public {
        address[] memory list = new address[](2);
        list[0] = A;
        list[1] = A;
        vm.expectRevert(PortfolioMultisig.InvalidConfiguration.selector);
        new PortfolioMultisig(list, 2);
        list[1] = address(0);
        vm.expectRevert(PortfolioMultisig.InvalidConfiguration.selector);
        new PortfolioMultisig(list, 1);
        list[1] = B;
        vm.expectRevert(PortfolioMultisig.InvalidConfiguration.selector);
        new PortfolioMultisig(list, 0);
        vm.expectRevert(PortfolioMultisig.InvalidConfiguration.selector);
        new PortfolioMultisig(list, 3);
    }

    function testUnauthorized() public {
        vm.prank(STRANGER);
        vm.expectRevert(PortfolioMultisig.Unauthorized.selector);
        w.submit(address(receiver), 0, "");
        uint256 id = submit(address(receiver), 0, "");
        vm.prank(STRANGER);
        vm.expectRevert(PortfolioMultisig.Unauthorized.selector);
        w.confirm(id);
        vm.prank(STRANGER);
        vm.expectRevert(PortfolioMultisig.Unauthorized.selector);
        w.revoke(id);
    }

    function testThresholdAndDuplicate() public {
        uint256 id = submit(address(receiver), 0, abi.encodeCall(receiver.set, (7)));
        vm.expectRevert(PortfolioMultisig.InsufficientConfirmations.selector);
        w.execute(id);
        vm.prank(A);
        w.confirm(id);
        vm.prank(A);
        vm.expectRevert(PortfolioMultisig.AlreadyConfirmed.selector);
        w.confirm(id);
        vm.expectRevert(PortfolioMultisig.InsufficientConfirmations.selector);
        w.execute(id);
    }

    function testRevoke() public {
        uint256 id = submit(address(receiver), 0, "");
        approve(id);
        vm.prank(A);
        w.revoke(id);
        require(w.getTransaction(id).confirmations == 1 && !w.approved(id, A));
        vm.expectRevert(PortfolioMultisig.InsufficientConfirmations.selector);
        w.execute(id);
        vm.prank(A);
        vm.expectRevert(PortfolioMultisig.NotConfirmed.selector);
        w.revoke(id);
    }

    function testExecuteValueAndCalldataByRelayer() public {
        uint256 id = submit(address(receiver), 1 ether, abi.encodeCall(receiver.set, (42)));
        approve(id);
        vm.prank(STRANGER);
        w.execute(id);
        require(receiver.number() == 42 && address(receiver).balance == 1 ether);
        require(w.getTransaction(id).executed && address(w).balance == 9 ether);
    }

    function testNoReplayOrPostExecutionMutation() public {
        uint256 id = submit(address(receiver), 0, abi.encodeCall(receiver.set, (1)));
        approve(id);
        w.execute(id);
        vm.expectRevert(PortfolioMultisig.InvalidTransaction.selector);
        w.execute(id);
        vm.prank(A);
        vm.expectRevert(PortfolioMultisig.InvalidTransaction.selector);
        w.revoke(id);
        vm.prank(C);
        vm.expectRevert(PortfolioMultisig.InvalidTransaction.selector);
        w.confirm(id);
    }

    function testTargetFailureRollsBackAndOtherTransactionStillWorks() public {
        uint256 id = submit(address(receiver), 0, abi.encodeCall(receiver.fail, ()));
        approve(id);
        vm.expectRevert(PortfolioMultisig.ExecutionFailed.selector);
        w.execute(id);
        require(!w.getTransaction(id).executed && w.getTransaction(id).confirmations == 2);
        uint256 next = submit(address(receiver), 0, abi.encodeCall(receiver.set, (8)));
        approve(next);
        w.execute(next);
        require(receiver.number() == 8);
    }

    function testInsufficientBalanceRetry() public {
        uint256 id = submit(B, 11 ether, "");
        approve(id);
        vm.expectRevert(PortfolioMultisig.ExecutionFailed.selector);
        w.execute(id);
        vm.deal(address(w), 11 ether);
        w.execute(id);
        require(B.balance == 11 ether);
    }

    function testReentrancySameTransaction() public {
        ReentrantReceiver attacker = new ReentrantReceiver(w, 0);
        uint256 id = submit(address(attacker), 1, "");
        approve(id);
        w.execute(id);
        require(attacker.blocked() && address(attacker).balance == 1);
        require(attacker.failure() == PortfolioMultisig.InvalidTransaction.selector);
    }

    function testReentrancyOtherTransaction() public {
        ReentrantReceiver attacker = new ReentrantReceiver(w, 1);
        uint256 id = submit(address(attacker), 1, "");
        approve(id);
        uint256 second = submit(B, 1, "");
        approve(second);
        w.execute(id);
        require(attacker.blocked() && !w.getTransaction(second).executed);
        require(attacker.failure() == PortfolioMultisig.ReentrantExecution.selector);
        w.execute(second);
        require(w.getTransaction(second).executed);
    }

    function testApprovalIsolation() public {
        uint256 id = submit(B, 1, "");
        approve(id);
        uint256 second = submit(B, 1, "");
        vm.expectRevert(PortfolioMultisig.InsufficientConfirmations.selector);
        w.execute(second);
    }

    function testInvalidTargetsAndIds() public {
        vm.prank(A);
        vm.expectRevert(PortfolioMultisig.InvalidTransaction.selector);
        w.submit(address(0), 0, "");
        vm.prank(A);
        vm.expectRevert(PortfolioMultisig.InvalidTransaction.selector);
        w.submit(address(w), 0, "");
        vm.expectRevert(PortfolioMultisig.InvalidTransaction.selector);
        w.execute(99);
        vm.expectRevert(PortfolioMultisig.InvalidTransaction.selector);
        w.getTransaction(99);
    }

    function testDeposit() public {
        vm.deal(address(this), 1 ether);
        (bool ok,) = address(w).call{value: 1 ether}("");
        require(ok && address(w).balance == 11 ether);
    }

    function testFuzzTransfer(uint96 amount, uint256 payload) public {
        vm.deal(address(w), amount);
        uint256 id = submit(address(receiver), amount, abi.encodeCall(receiver.set, (payload)));
        approve(id);
        w.execute(id);
        require(address(receiver).balance == amount && address(w).balance == 0 && receiver.number() == payload);
    }

    function testFuzzRevocation(uint8 cycles) public {
        uint256 id = submit(B, 0, "");
        for (uint256 i; i < uint256(cycles) % 32; ++i) {
            vm.prank(A);
            w.confirm(id);
            require(w.getTransaction(id).confirmations == 1);
            vm.prank(A);
            w.revoke(id);
            require(w.getTransaction(id).confirmations == 0);
        }
    }

    function testWalletApprovalIsolation() public {
        address[] memory list = new address[](2);
        list[0] = A;
        list[1] = B;
        PortfolioMultisig other = new PortfolioMultisig(list, 2);
        uint256 id = submit(B, 0, "");
        approve(id);
        vm.prank(A);
        uint256 otherId = other.submit(B, 0, "");
        vm.expectRevert(PortfolioMultisig.InsufficientConfirmations.selector);
        other.execute(otherId);
    }

    function testOwnerLimits() public {
        address[] memory empty = new address[](0);
        vm.expectRevert(PortfolioMultisig.InvalidConfiguration.selector);
        new PortfolioMultisig(empty, 1);
        address[] memory many = new address[](33);
        for (uint256 i; i < many.length; ++i) {
            many[i] = address(uint160(i + 1));
        }
        vm.expectRevert(PortfolioMultisig.InvalidConfiguration.selector);
        new PortfolioMultisig(many, 1);
        address[] memory max = new address[](32);
        for (uint256 i; i < max.length; ++i) {
            max[i] = many[i];
        }
        PortfolioMultisig full = new PortfolioMultisig(max, 32);
        require(full.ownerCount() == 32 && full.threshold() == 32);
    }

    function testFuzzApprovalModel(uint256 seed) public {
        uint256 id = submit(B, 0, "");
        address[3] memory list = [A, B, C];
        bool[3] memory model;
        for (uint256 i; i < 64; ++i) {
            seed = uint256(keccak256(abi.encode(seed, i)));
            uint256 who = seed % 3;
            vm.prank(list[who]);
            if (model[who]) w.revoke(id);
            else w.confirm(id);
            model[who] = !model[who];
            uint256 count;
            for (uint256 j; j < 3; ++j) {
                require(w.approved(id, list[j]) == model[j]);
                if (model[j]) ++count;
            }
            require(w.getTransaction(id).confirmations == count && count <= 3);
        }
    }

    // Generic CALL success is EVM success, not token-level business success.
    function testFalseReturningTokenIsNotInterpreted() public {
        FalseReturningToken token = new FalseReturningToken();
        uint256 id = submit(address(token), 0, abi.encodeCall(token.transfer, (B, 100)));
        approve(id);
        bytes memory result = w.execute(id);
        require(!abi.decode(result, (bool)) && w.getTransaction(id).executed);
    }

    function testFuzzNonOwnerCannotConfirm(address outsider) public {
        if (w.isOwner(outsider)) return;
        uint256 id = submit(B, 0, "");
        vm.prank(outsider);
        vm.expectRevert(PortfolioMultisig.Unauthorized.selector);
        w.confirm(id);
        require(w.getTransaction(id).confirmations == 0);
    }
}
