# Changelog

## 0.1.0 — 2026-12-12

- Added immutable-owner multisig with explicit on-chain confirmations/revocations, CALL execution, replay protection and a global execution lock.
- Added exact on-chain credit `deployed by M.R.M`.
- Added 23 tests, four fuzz properties, documented test review and internal security review.
- Added signed local-chain demo and Sepolia-only deployment tooling; deployed and source-verified on Sepolia; first failed gas attempt retained as evidence.

- Added tested explicit gas multiplier (six Python checks total); documented local-vs-node estimate mismatch.

- Renamed project directory and cross-project references to mrm-multisig for GitHub publication.
