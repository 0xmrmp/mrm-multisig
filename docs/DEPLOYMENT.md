# Sepolia deployment

Status: DEPLOYED and source-verified on Sepolia, 2026-12-12.

- Contract: `0xc53fb5CBECb5c45b87f7a7FbcF5fb1AfBbF3f74B`
- Successful creation: `0xd3574c9c24cbd3b22330e01b6b1990a781305c0c5678f513783affea43177259`
- Verified explorer: https://routescan.io/address/0xc53fb5CBECb5c45b87f7a7FbcF5fb1AfBbF3f74B?chainid=11155111
- Sourcify: exact creation and runtime matches, recorded in `source-verification.json`.
- Public transfer: `0x5ec4d1e485aacd6ae57ed5c3be0a2399b3c5246f7a83ea6831b2af0e1c7cebe9`.

Owners, 2-of-3 threshold and exact attribution were read back from the deployed contract. Runtime bytecode was independently compared byte-for-byte against the local compiled artifact, including metadata and immutable threshold. The public signed demo verified one-approval rejection, two separate owner confirmations and a recipient balance increase of 0.00001 Sepolia ETH. Receipts/checks: `deployment-receipt.json`, `deployment.json`, `public-demo.json`.

The first creation reverted out of gas; its hash and outcome are retained in `first-deployment-attempt.json`. A subsequent Forge fork block lookup failure sent no transaction. The successful attempt reconciled nonce 1, used direct signed creation, node-side gas estimation of 7,001,494 and a 25% margin (8,751,868 gas limit). Do not rely solely on Foundry v1.5.1 local gas estimates for this network. The wrapper's explicit `--gas-estimate-multiplier` control is tested, but node-side estimates must be checked before a new publication. Etherscan verification was not confirmed; Sourcify and Routescan verification were confirmed.

## Historical funding setup

Public owner addresses and the deployer are in `../deployment-config.json`. The deployer is `0xe0852aA643eD422E8dE4333947C109c3895e01Dd`. The user obtained 0.05 free Sepolia ETH for this project. For a future independent deployment, obtain free Sepolia ETH at https://sepolia-faucet.pk910.de/ (browser proof of work) or https://cloud.google.com/application/web3/faucet/ethereum/sepolia (Google sign-in). Enter the public deployer address. No private key is needed to receive faucet ETH. About 0.02 test ETH is a planning allowance for deployment plus sample transactions; actual costs depend on gas prices.

Checked official faucet pages: Google requires sign-in; pk910 requires JavaScript/browser mining; QuickNode requires verification and a mainnet balance. This execution environment has no interactive browser tool, so a faucet claim has not been completed. Do not use any third party's exposed test keys or funds.

The three randomly generated encrypted keystores are `.secrets/owner-1`, `owner-2`, `owner-3`. The locally generated password is `.secrets/password`. This directory is private and ignored by Git; do not publish it. Since the password is stored alongside the keys for unattended test deployment, filesystem access exposes custody. These accounts must remain test-only.

```bash
# Use a custom RPC if desired; otherwise the helper uses publicnode.
export SEPOLIA_RPC_URL=https://ethereum-sepolia-rpc.publicnode.com
# Optional local compiler:
export SOLC_PATH=/path/to/solc-0.8.19
python3 scripts/deploy.py                     # simulation only
python3 scripts/deploy.py --broadcast --gas-estimate-multiplier 800  # new deployment; compare node estimate first
# Optional source verification:
export ETHERSCAN_API_KEY=YOUR_LOCAL_API_KEY
python3 scripts/deploy.py --broadcast --verify
```

The above commands are for a NEW deployment. This wallet is already deployed: do not run broadcast again for the existing wallet. Do not rerun it merely to verify an already deployed wallet: use `forge verify-contract --chain sepolia` with the deployed address, correct constructor arguments and compiler settings instead. Never commit API keys.

For a future deployment, after a successful receipt and owner/threshold/credit checks, the helper writes `docs/deployment.json` with the public transaction hash and explorer URL. Open the explorer and ensure code is verified. Public demo: fund the wallet with a small amount, submit a transfer, confirm via two different owner accounts and execute; retain public receipt hashes. Owner confirmations cost gas, so fund the owners used for confirmation too. Do not copy the disposable local demo addresses/receipt hashes as public evidence.
