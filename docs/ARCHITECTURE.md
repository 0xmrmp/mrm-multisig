# Architecture

`PortfolioMultisig.sol` is the custody boundary. Owners can submit, confirm and revoke; executors have no power to alter calldata or approval counts. Confirmations are stored by wallet storage / transaction ID / owner. IDs are append-only and never reused. There is no off-chain signing domain to replay.

The owner set has 1–32 unique, nonzero members. Threshold is in 1..owner count. Wallet self ownership and self-call destinations are rejected. The deployed sample is 2 of 3; other valid configurations are supported by the constructor.

For every pending transaction, `confirmations` equals the count of true owner approval flags. Confirm increments only after rejecting duplicates; revoke decrements only after verifying an existing approval. Solidity checked arithmetic remains enabled. Threshold authorization precedes the external call. The executed flag and global execution lock are written first. A target revert reverts the entire execution, including both writes. A successful call cannot execute again. No unbounded owner loop occurs in the execution path.

A malicious approved target may revert, consume gas, return large data or call back. Nested executions are blocked. Its failure does not globally poison the wallet. A contract owner can change approvals for other pending transactions during callbacks; it only has the authority it already possessed. There is no expiration: an approved payload may be relayed later if approvals are still present at execution time.

`script/Deploy.s.sol` fixes the sample threshold to two and enforces Sepolia chain ID 11155111. `scripts/deploy.py` defaults to simulation, loads encrypted local signing material, and only broadcasts with `--broadcast`. It checks the RPC chain first and validates mined receipt, owners, threshold and attribution afterward. Explorer verification requires an API key and is separate from transaction success.
