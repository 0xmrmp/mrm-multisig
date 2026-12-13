#!/usr/bin/env python3
"""Run signed end-to-end transactions on a disposable LOCAL chain, never a public testnet."""
import json
import os
from pathlib import Path
import socket
import subprocess
import time
import urllib.request

root = Path(__file__).resolve().parents[1]
config = json.loads((root / 'deployment-config.json').read_text())
with socket.socket() as sock:
    sock.bind(('127.0.0.1', 0))
    port = sock.getsockname()[1]
url = f'http://127.0.0.1:{port}'

def rpc(method, params):
    payload = json.dumps({'jsonrpc': '2.0', 'id': 1, 'method': method, 'params': params}).encode()
    with urllib.request.urlopen(urllib.request.Request(url, payload, {'Content-Type': 'application/json'}), timeout=5) as r:
        data = json.load(r)
    if 'error' in data:
        raise RuntimeError(data['error'])
    return data['result']

def run(args):
    p = subprocess.run(args, cwd=root, capture_output=True, text=True)
    if p.returncode:
        raise RuntimeError(p.stderr + p.stdout)
    return p.stdout.strip()

def signer(i):
    return ['--keystore', str(root / f'.secrets/owner-{i}'), '--password-file', str(root / '.secrets/password')]

proc = subprocess.Popen(['anvil', '--host', '127.0.0.1', '--port', str(port), '--chain-id', '31337', '--silent'],
                        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
try:
    for _ in range(50):
        try:
            rpc('eth_chainId', [])
            break
        except (OSError, ValueError):
            time.sleep(0.1)
    assert rpc('eth_chainId', []) == hex(31337)
    for owner in config['owners']:
        rpc('anvil_setBalance', [owner, hex(10**19)])
    cmd = ['forge', 'create', 'src/PortfolioMultisig.sol:PortfolioMultisig', '--rpc-url', url,
           '--broadcast', '--json'] + signer(1)
    if os.environ.get('SOLC_PATH'):
        cmd += ['--use', os.environ['SOLC_PATH']]
    cmd += ['--constructor-args', '[' + ','.join(config['owners']) + ']', '2']
    deployment = json.loads(run(cmd))
    wallet = deployment['deployedTo']
    steps = []
    def send(i, target, signature=None, values=(), extra=()):
        cmd = ['cast', 'send', '--rpc-url', url, '--json'] + signer(i) + [target]
        if signature:
            cmd += [signature] + list(values)
        cmd += list(extra)
        receipt = json.loads(run(cmd))
        assert int(receipt['status'], 16) == 1
        steps.append({'action': signature or 'deposit', 'transactionHash': receipt['transactionHash']})
    send(1, wallet, extra=['--value', '0.01ether'])
    recipient = '0x000000000000000000000000000000000000BEEF'
    send(1, wallet, 'submit(address,uint256,bytes)', [recipient, '1000000000000000', '0x'])
    send(1, wallet, 'confirm(uint256)', ['0'])
    # One approval is insufficient: use an actual eth_call against deployed bytecode.
    data = run(['cast', 'calldata', 'execute(uint256)', '0'])
    rejected = False
    try:
        rpc('eth_call', [{'to': wallet, 'data': data}, 'latest'])
    except RuntimeError:
        rejected = True
    assert rejected
    send(2, wallet, 'confirm(uint256)', ['0'])
    send(2, wallet, 'revoke(uint256)', ['0'])
    send(3, wallet, 'confirm(uint256)', ['0'])
    send(3, wallet, 'execute(uint256)', ['0'])
    assert int(rpc('eth_getBalance', [recipient, 'latest']), 16) == 10**15
    credit = run(['cast', 'call', '--rpc-url', url, wallet, 'DEPLOYMENT_CREDIT()(string)'])
    assert 'deployed by M.R.M' in credit
    result = {'environment': 'LOCAL disposable Anvil; NOT Sepolia', 'chainId': 31337,
              'contract': wallet, 'deploymentTransaction': deployment['transactionHash'],
              'credit': 'deployed by M.R.M', 'steps': steps,
              'oneApprovalRejected': True, 'recipientBalanceWei': str(10**15), 'passed': True}
    (root / 'docs/local-demo.json').write_text(json.dumps(result, indent=2) + '\n')
    print('Local signed end-to-end demo passed: deployment, deposit, threshold rejection, confirmations, revocation, execution, balance and credit.')
finally:
    proc.terminate()
    proc.wait(timeout=10)
