#!/usr/bin/env python3
# One-shot public demo: refuses a wallet with any prior submitted transactions.
import json,subprocess,urllib.request,pathlib
root=pathlib.Path(__file__).resolve().parents[1];url='https://ethereum-sepolia-rpc.publicnode.com';config=json.loads((root/'deployment-config.json').read_text());deployment=json.loads((root/'docs/deployment.json').read_text());wallet=deployment['contract'];steps=[]
def rpc(m,p):
 r=urllib.request.Request(url,json.dumps({'jsonrpc':'2.0','id':1,'method':m,'params':p}).encode(),{'Content-Type':'application/json'})
 d=json.load(urllib.request.urlopen(r,timeout=30))
 if 'error'in d:raise RuntimeError(d['error'])
 return d['result']
def run(cmd):
 p=subprocess.run(cmd,capture_output=True,text=True,cwd=root)
 if p.returncode:raise RuntimeError(p.stderr)
 return p.stdout.strip()
def call(sig,*args):return run(['cast','call','--rpc-url',url,wallet,sig,*args])
def save():
 (root/'docs/public-demo.json').write_text(json.dumps({'chainId':11155111,'contract':wallet,'steps':steps,'status':'in-progress'},indent=2)+'\n')
def send(i,target,value=0,signature=None,args=()):
 data=run(['cast','calldata',signature,*args]) if signature else '0x'
 transaction={'from':config['owners'][i-1],'to':target,'value':hex(value),'data':data,'gas':hex(15000000)}
 estimate=int(rpc('eth_estimateGas',[transaction]),16)
 limit=(estimate*125+99)//100
 assert limit<16000000
 cmd=['cast','send','--rpc-url',url,'--json','--keystore',str(root/f'.secrets/owner-{i}'),'--password-file',str(root/'.secrets/password'),'--gas-limit',str(limit),'--gas-price','1gwei','--priority-gas-price','0.1gwei','--value',str(value),target]
 if signature:cmd += [signature,*args]
 receipt=json.loads(run(cmd));assert int(str(receipt['status']),0)==1
 steps.append({'action':signature or 'ETH transfer','sender':config['owners'][i-1],'target':target,'valueWei':str(value),'transactionHash':receipt['transactionHash'],'blockNumber':receipt['blockNumber'],'gasUsed':receipt['gasUsed']})
 save(); print(steps[-1]['action'],receipt['transactionHash'],flush=True)
assert int(rpc('eth_chainId',[]),16)==11155111
assert call('threshold()(uint256)')=='2'
assert call('ownerCount()(uint256)')=='3'
for i,owner in enumerate(config['owners']):assert call('owners(uint256)(address)',str(i)).lower()==owner.lower()
assert 'deployed by M.R.M'in call('DEPLOYMENT_CREDIT()(string)')
assert call('transactionCount()(uint256)')=='0'
send(1,config['owners'][1],10**15)
send(1,wallet,10**14)
recipient=config['owners'][2]; before=int(rpc('eth_getBalance',[recipient,'latest']),16)
send(1,wallet,signature='submit(address,uint256,bytes)',args=[recipient,str(10**13),'0x'])
send(1,wallet,signature='confirm(uint256)',args=['0'])
data=run(['cast','calldata','execute(uint256)','0']);rejected=False
try:rpc('eth_call',[{'from':config['owners'][0],'to':wallet,'data':data},'latest'])
except RuntimeError as err:
 selector=run(['cast','sig','InsufficientConfirmations()'])
 assert selector in str(err); rejected=True
assert rejected
send(2,wallet,signature='confirm(uint256)',args=['0'])
send(1,wallet,signature='execute(uint256)',args=['0'])
after=int(rpc('eth_getBalance',[recipient,'latest']),16);assert after-before==10**13
assert int(rpc('eth_getBalance',[wallet,'latest']),16)==9*10**13
result={'chainId':11155111,'contract':wallet,'steps':steps,'status':'passed','oneApprovalRejectedWithExactError':True,'recipientBalanceDeltaWei':str(after-before),'walletBalanceWei':str(9*10**13),'postDeploymentChecks':'all owners, threshold, owner count, attribution and signed two-owner execution passed'}
(root/'docs/public-demo.json').write_text(json.dumps(result,indent=2)+'\n')
deployment['postDeploymentChecks']=result['postDeploymentChecks'];(root/'docs/deployment.json').write_text(json.dumps(deployment,indent=2)+'\n')
print('PUBLIC DEMO PASSED',flush=True)
