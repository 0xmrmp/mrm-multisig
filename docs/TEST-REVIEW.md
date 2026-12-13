# Test review

The first pass contained 16 tests. A second manual pass reviewed each assertion against the contract's authorization and failure boundaries, rather than treating a passing test count as sufficient evidence.

| Gap found during review | Improvement |
|---|---|
| Reentrancy receiver accepted any failure reason | Captures revert selector and asserts `InvalidTransaction` for replay and `ReentrantExecution` for cross-ID callback. |
| Revoke fuzz alternated only one owner | Added independent three-owner Boolean reference model, 64 randomized transitions per case, checks exact count and every approval flag. |
| Approval isolation only tested IDs | Added separate-wallet isolation. |
| Constructor tests lacked owner count bounds | Added empty set, 33-owner rejection and valid 32-owner configuration. |
| Unauthorized coverage used one hardcoded actor | Added fuzz property for arbitrary non-owner addresses. |
| ERC20 success assumptions were implicit | Added a false-returning token showing the exact EVM/business-success limitation. |
| Deployment chain guard was untested | Added mainnet rejection and successful Sepolia configuration unit tests. |
| Attribution could regress | Asserts the exact `DEPLOYMENT_CREDIT()` string in unit and local-chain checks. |

Final Solidity suite: 23 tests across two suites. Six additional offline Python tests check that simulation is the default, an incorrect chain never invokes Forge, verification requires a key, unsupported options never invoke Forge, a chosen gas multiplier is passed through, and a multiplier below 100% is rejected. These mock subprocesses and do not claim to validate all broadcast receipt paths. Four fuzz tests use 512 runs each (2,048 generated fuzz cases). The reference-model test therefore performs 32,768 randomized approval/revocation transitions. These are bounded fuzz properties, not unbounded formal invariants.

The local signed integration demo deploys bytecode, deposits ETH, submits an immutable transfer, verifies one approval is insufficient, confirms with owner two, revokes that confirmation, confirms with owner three, executes and verifies the recipient balance and credit. It uses encrypted owner keystores and exits its disposable Anvil process in a finally block.

Evidence: `test-results.txt`, `coverage-results.txt`, `build-results.txt`, `local-demo.json`. Limitations: no independent human reviewer, no mutation testing, no symbolic execution, no exhaustive constructor self-address test, no ERC721/ERC1155 receiver integration. Tests for events and every deploy-helper RPC/receipt error path are not exhaustive. Coverage output includes tool anchor warnings and does not establish semantic completeness.

Final reported coverage for the wallet and Solidity deployment script: 100% of instrumented lines, statements, branches and functions. This is the tool report, subject to the limitations above.

## Public deployment follow-up

The first public creation reverted after consuming all 1,370,548 supplied gas. The same bytecode required 7,001,494 gas according to node-side estimation; local Foundry simulation was not a sufficient gas oracle for the current network. The successful attempt used node estimation plus 25% margin (8,751,868 gas limit), nonce 1 after proving nonce 0 was mined and failed, and direct signed creation to avoid a separate fork-RPC block lookup failure. On-chain runtime bytecode was compared byte for byte with the compiler artifact, including metadata and patched immutable threshold. Sourcify independently reports exact creation and runtime matches. This exposed and documented a deployment-tool limitation; no contract-source change was needed.

Public execution result: passed. Six signed transactions funded the second owner, deposited to the wallet, submitted the transfer, recorded two distinct owner confirmations and executed. A separate eth_call after only the first confirmation returned the precise InsufficientConfirmations selector. Recipient balance increased by exactly 10^13 wei and the wallet retained 9×10^13 wei. See `public-demo.json`. The now-published one-shot procedure is `scripts/public_demo.py`; its nonempty-transaction guard blocks rerunning this demo on the already-used wallet.
