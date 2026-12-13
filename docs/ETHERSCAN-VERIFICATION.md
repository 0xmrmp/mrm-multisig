# Etherscan visibility follow-up

The deployment and exact-match source verification are confirmed by Sourcify. Blockscout API also returns the exact local source. Neither result proves Etherscan verification. Etherscan page access returns HTTP 403 in this environment, and no Etherscan API key is configured. The original automated forwarding to Etherscan failed with "Unable to locate ContractCode". Resubmitting to Sourcify returned "already fully verified" and did not retry Etherscan forwarding.

Working source viewer: https://repo.sourcify.dev/11155111/0xc53fb5CBECb5c45b87f7a7FbcF5fb1AfBbF3f74B

Alternative explorer: https://eth-sepolia.blockscout.com/address/0xc53fb5CBECb5c45b87f7a7FbcF5fb1AfBbF3f74B

For Etherscan's manual Verify and Publish flow, use Solidity (Standard-Json-Input), compiler v0.8.19+commit.7dd6d404, MIT license, and upload `etherscan-standard-input.json`. This file contains the exact verified compiler input with optimizer 200 runs and Paris EVM settings. It contains no keys. The contract is src/PortfolioMultisig.sol:PortfolioMultisig. Alternatively configure a personal Etherscan API key locally and run forge verify-contract with --chain sepolia and ABI-encoded constructor arguments; do not redeploy the wallet.
