# Internal security review — 2026-12-12

## Scope and assurance

Manual review of `src/PortfolioMultisig.sol`, deployment helpers and the tests, followed by adversarial unit/fuzz testing and a signed local-chain exercise. The authoring agent also performed this review. **This is not an independent audit, certification, formal proof or guarantee of safety.** No Slither or SMT analysis was run; those tools are unavailable locally. Scope hashes are in `source-hashes.json`.

Assets: wallet ETH and authority to issue CALLs as the wallet. Trust assumptions: fewer than threshold owners are malicious; owners independently verify target, value and calldata; the chain executes EVM rules; owner keys and signing interfaces are not compromised. A threshold of malicious owners is expressly able to spend assets.

## Findings and decisions

| ID | Severity | Observation | Resolution / residual risk | Evidence |
|---|---|---|---|---|
| R-01 | High operational | Losing enough immutable owner keys permanently locks custody. | Accepted for this small testnet design; no recovery, migration requires threshold access. | Constructor and lack of owner mutation; owner-limit tests. |
| R-02 | Medium integration | Generic CALL can succeed while an ERC20 returns `false`; an EOA with nonempty calldata can also succeed without executing code. | CALL success is documented as EVM success only. Token-specific wrappers and integrations are outside scope. Do not equate Executed with business outcome. | `testFalseReturningTokenIsNotInterpreted`. |
| R-03 | Medium operational | Pending approvals have no expiry; an arbitrary relayer chooses execution timing. | Accepted; revoke an approval to move below threshold. Revocation races with execution ordering. | Relayer, revoke and replay tests. |
| R-04 | High deployment practice | All three demo keys and their password file reside on one machine. | Testnet demonstration only. Keystores use permissions 0600, directory 0700, Git exclusion. Independent custody is not demonstrated. | Local configuration review. |
| R-05 | Low availability | Approved target can revert, consume gas or return excessive bytes. | Reversion rolls back execution; payload can be retried with more gas/funding, other transactions remain usable. Return-data DoS is not eliminated. | Failure recovery and insufficient-balance retry tests. |
| R-06 | Informational | Approval events expose intentions before execution; no privacy or MEV protection. | Accepted; do not use for timing-sensitive swaps without transaction-level protections. | On-chain approval design. |

## Attack review

- Unauthorized submit/confirm/revoke: owner modifier checks before mutation. Random non-owner addresses cannot increase confirmation count.
- Duplicate votes and underflow: per-owner approval bit gates both transitions. A reference-model fuzz test compares all flags and counts after 64 randomly selected owner transitions per case.
- Replay and payload substitution: no payload setters; IDs are never reused; completed transactions reject confirm/revoke/execute. Separate IDs and separate wallets cannot inherit approval state.
- Reentrancy: state-before-call plus a wallet-wide lock. Same-ID callbacks fail as already executed; other-ID callbacks fail with `ReentrantExecution`. Tests assert the exact errors.
- Failed target: entire outer call reverts, restoring the execution flag and lock. Another approved transaction remains executable.
- Deployment: both Python and Solidity check Sepolia chain ID; unit tests exercise mainnet rejection and sample configuration. Post-broadcast helper checks receipt and stored configuration before writing public deployment evidence.
- No delegatecall, modules, upgrades or off-chain signature validation exist, reducing these attack surfaces.

No threshold bypass was demonstrated by the checks run. That observation does not rule out undiscovered defects. Coverage is reachability evidence only; compiler coverage-anchor warnings prevent interpreting it as proof of all paths.

## Release gate

Local validation passed. Public deployment succeeded on Sepolia; the deployed runtime matches the reviewed compilation including metadata, and Sourcify reports exact creation and runtime matches. Routescan confirms source verification. Public transaction evidence is retained alongside this report. Use only test assets. The source credit `deployed by M.R.M` is attribution, not proof that deployment occurred.

## Deployment finding R-07 — Medium operational

Local Foundry v1.5.1 under-estimated creation gas for the current Sepolia network: the first creation exhausted 1,370,548 gas and reverted. The node estimated 7,001,494 gas for the identical bytecode. The successful creation used the node estimate with 25% margin and explicit nonce reconciliation. A subsequent Forge fork block lookup failure occurred before sending a transaction. The wrapper now supports a tested explicit gas multiplier, but callers must compare local estimates with node-side estimates and must not rerun an already successful deployment. This tooling mismatch is not presented as a contract security defect or hidden from the deployment evidence.
