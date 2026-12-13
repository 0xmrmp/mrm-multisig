#!/usr/bin/env python3
"""Simulate by default; --broadcast publishes to Sepolia. Never prints secrets."""
import argparse
import json
import os
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[1]
p = argparse.ArgumentParser(description=__doc__)
p.add_argument('--broadcast', action='store_true')
p.add_argument('--verify', action='store_true', help='Verify using ETHERSCAN_API_KEY')
p.add_argument('--gas-estimate-multiplier', type=int, default=130, help='Forge local estimate percentage; compare with node eth_estimateGas before broadcasting')
a = p.parse_args()
if a.gas_estimate_multiplier < 100:
    p.error('Gas estimate multiplier must be at least 100 percent')
config = json.loads((root / 'deployment-config.json').read_text())
env = os.environ.copy()
env.setdefault('SEPOLIA_RPC_URL', 'https://ethereum-sepolia-rpc.publicnode.com')
chain = subprocess.check_output(['cast', 'chain-id', '--rpc-url', env['SEPOLIA_RPC_URL']], text=True).strip()
if chain != '11155111':
    p.error('RPC is not Sepolia; refusing deployment')
for i, owner in enumerate(config['owners'], 1):
    env[f'OWNER_{i}'] = owner
cmd = ['forge', 'script', 'script/Deploy.s.sol:Deploy', '--rpc-url', env['SEPOLIA_RPC_URL'],
       '--keystore', str(root / '.secrets/owner-1'), '--password-file', str(root / '.secrets/password'),
       '--gas-estimate-multiplier', str(a.gas_estimate_multiplier)]
if env.get('SOLC_PATH'):
    cmd += ['--use', env['SOLC_PATH']]
if a.broadcast:
    cmd.append('--broadcast')
if a.verify:
    if not env.get('ETHERSCAN_API_KEY'):
        p.error('Set ETHERSCAN_API_KEY for verification')
    cmd.append('--verify')
subprocess.run(cmd, cwd=root, env=env, check=True)
# Keep raw receipts separate from assertions. Publication alone is not verification.
if a.broadcast:
    receipts = root / 'broadcast/Deploy.s.sol/11155111/run-latest.json'
    data = json.loads(receipts.read_text())
    txs = [x for x in data.get('transactions', []) if x.get('contractName') == 'PortfolioMultisig']
    if len(txs) != 1 or not txs[0].get('contractAddress'):
        raise SystemExit('Missing unique deployment receipt; inspect broadcast artifacts')
    tx = txs[0]
    receipts_by_hash = {r['transactionHash'].lower(): r for r in data.get('receipts', [])}
    receipt = receipts_by_hash.get(tx['hash'].lower())
    if not receipt or int(str(receipt['status']), 0) != 1:
        raise SystemExit('No successful mined deployment receipt; inspect broadcast artifacts')
    address = tx['contractAddress']
    def call(signature, *args):
        return subprocess.check_output(['cast', 'call', '--rpc-url', env['SEPOLIA_RPC_URL'], address, signature, *args], text=True).strip()
    if call('threshold()(uint256)') != '2' or call('ownerCount()(uint256)') != '3':
        raise SystemExit('Deployed configuration mismatch')
    for i, owner in enumerate(config['owners']):
        if call('owners(uint256)(address)', str(i)).lower() != owner.lower():
            raise SystemExit('Deployed owner mismatch')
    if 'deployed by M.R.M' not in call('DEPLOYMENT_CREDIT()(string)'):
        raise SystemExit('Deployed credit mismatch')
    result = {'chainId': 11155111, 'contract': tx['contractAddress'], 'transactionHash': tx['hash'],
              'owners': config['owners'], 'threshold': 2, 'verification': 'check explorer', 'postDeploymentChecks': 'threshold, owner count, all owners, credit passed',
              'explorer': 'https://sepolia.etherscan.io/address/' + tx['contractAddress']}
    (root / 'docs/deployment.json').write_text(json.dumps(result, indent=2) + '\n')
