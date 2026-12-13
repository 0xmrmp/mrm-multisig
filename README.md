# M.R.M Multisig

A small Solidity multisignature wallet with immutable owners, on-chain approvals, adversarial tests and a documented internal security review. The contract exposes the exact credit **`deployed by M.R.M`** through `DEPLOYMENT_CREDIT()` and includes it in source comments.

**Status: deployed on Sepolia; creation and runtime source verified with Sourcify `exact_match`, and Routescan reports Verified.**

Contract: [`0xc53fb5CBECb5c45b87f7a7FbcF5fb1AfBbF3f74B`](https://routescan.io/address/0xc53fb5CBECb5c45b87f7a7FbcF5fb1AfBbF3f74B?chainid=11155111). [Deployment receipt](https://sepolia.etherscan.io/tx/0xd3574c9c24cbd3b22330e01b6b1990a781305c0c5678f513783affea43177259). This project is independent of the arbitrage repository. It is an educational custom implementation, not the official Safe smart account, not externally audited and not intended for real funds.

## Design

The demo configuration requires two of three owners. An owner submits an immutable target/value/calldata tuple. Submission is not an approval. Owners confirm or revoke on-chain. Anyone can execute after the threshold is reached. Execution sets state before making a CALL and blocks nested execution, including a different transaction. Reverts roll back the executed flag and preserve the ability to retry.

There is no delegatecall, proxy, upgrade authority, off-chain signature scheme, owner rotation, transaction expiry or global cancellation. Owners and threshold are immutable; losing enough keys permanently locks funds. ERC20 calls use generic EVM CALL semantics: an ERC20 returning `false` does not revert automatically. Inspect return values, events and token balances. NFT safe-receiver hooks are not provided.

```mermaid
stateDiagram-v2
    [*] --> Pending: owner submits
    Pending --> Pending: confirm / revoke
    Pending --> Executed: threshold met + successful CALL
    Pending --> Pending: failed CALL rolls back
    Executed --> [*]
```

## Reproduce

Foundry v1.5.1 and Solidity 0.8.19, Paris EVM, optimizer 200 runs. No external Solidity libraries. The compiler version was selected because it is available locally for offline validation, not because it is the latest release.

```bash
forge fmt --check
forge test -vv
forge coverage
forge build --sizes
python3 -m unittest discover -s test -p 'test_*.py' -v
python3 scripts/update_docs.py
```

For an offline compiler, append `--use /path/to/solc-0.8.19` to Forge commands. The four fuzz tests each run 512 cases. Six additional Python checks cover deployment-wrapper controls. [Raw test evidence](docs/test-results.txt), [test review](docs/TEST-REVIEW.md), [security report](docs/SECURITY-REVIEW.md), [architecture](docs/ARCHITECTURE.md).

The local demo requires the generated `.secrets/` accounts supplied on this machine:

```bash
# Optional when solc is not in Foundry's compiler cache:
export SOLC_PATH=/path/to/solc-0.8.19
python3 scripts/local_demo.py
```

It starts a temporary Anvil on loopback, uses signed transactions and stops it afterward. The resulting [local receipt summary](docs/local-demo.json) is explicitly chain 31337 and **does not demonstrate a public deployment**.

## Public deployment

See [deployment guide](docs/DEPLOYMENT.md). Public receipts and verification responses are retained in `docs/deployment.json`, `deployment-receipt.json`, `source-verification.json` and `explorer-verification.json`. `deployment-config.json` contains public addresses only. The deploying account is owner 1. Generated encrypted keystores and a local password file live in `.secrets/`, with restrictive permissions and Git exclusion. All three are on this one machine: this is a demonstration of threshold logic, not independent human custody.

## Portfolio statement

> Built a Solidity 2-of-3 multisig wallet with immutable transaction payloads, revocable on-chain approvals, replay prevention and reentrancy protection. Validated with 23 Solidity tests (four fuzz properties) and six Python checks, documented an internal security and test review, and deployed/source-verified on Sepolia. Demonstrated signed two-owner execution on both a local EVM and Sepolia.

Deployed and source-verified on Sepolia. See the security report for accepted risks and the public receipt files for evidence.

## Public execution evidence

The Sepolia demo passed: a single approval was rejected with the expected error; two different owners confirmed, a relayer executed, and the recipient received exactly 0.00001 Sepolia ETH. [Execution transaction](https://sepolia.etherscan.io/tx/0x5ec4d1e485aacd6ae57ed5c3be0a2399b3c5246f7a83ea6831b2af0e1c7cebe9). Full hashes and checks: [public-demo.json](docs/public-demo.json). `scripts/public_demo.py` records the one-shot signed procedure and refuses wallets with prior submissions.

## Viewing the verified source

Use [Sourcify source viewer](https://repo.sourcify.dev/11155111/0xc53fb5CBECb5c45b87f7a7FbcF5fb1AfBbF3f74B) or [Blockscout](https://eth-sepolia.blockscout.com/address/0xc53fb5CBECb5c45b87f7a7FbcF5fb1AfBbF3f74B). Blockscout API source was compared with the local source and matched exactly. Routescan API verification did not guarantee its browser view was usable; Etherscan verification has not been confirmed. See [Etherscan follow-up and upload-ready compiler input](docs/ETHERSCAN-VERIFICATION.md).
