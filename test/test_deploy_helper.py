"""Offline review checks for the deployment wrapper's side-effect boundary."""
import contextlib
import io
import os
from pathlib import Path
import runpy
import sys
import unittest
from unittest.mock import patch

SCRIPT = Path(__file__).resolve().parents[1] / 'scripts/deploy.py'

class DeployHelperTests(unittest.TestCase):
    def execute(self, args, chain='11155111'):
        with patch.dict(os.environ, {'SEPOLIA_RPC_URL': 'http://example.invalid'}, clear=True), \
             patch.object(sys, 'argv', [str(SCRIPT)] + args), \
             patch('subprocess.check_output', return_value=chain), \
             patch('subprocess.run') as run, contextlib.redirect_stderr(io.StringIO()):
            try:
                runpy.run_path(str(SCRIPT), run_name='__main__')
            except SystemExit as error:
                return error.code, run
            return 0, run

    def test_default_only_simulates(self):
        status, run = self.execute([])
        self.assertEqual(status, 0)
        run.assert_called_once()
        self.assertNotIn('--broadcast', run.call_args.args[0])
        self.assertIn('--keystore', run.call_args.args[0])
        self.assertIn('--password-file', run.call_args.args[0])

    def test_explicit_gas_multiplier(self):
        status, run = self.execute(['--gas-estimate-multiplier', '800'])
        self.assertEqual(status, 0)
        cmd = run.call_args.args[0]
        self.assertEqual(cmd[cmd.index('--gas-estimate-multiplier') + 1], '800')
        self.assertNotIn('--broadcast', cmd)

    def test_reject_unsafe_gas_multiplier(self):
        status, run = self.execute(['--gas-estimate-multiplier', '10'])
        self.assertEqual(status, 2)
        run.assert_not_called()

    def test_wrong_chain_never_runs_forge(self):
        status, run = self.execute(['--broadcast'], chain='1')
        self.assertEqual(status, 2)
        run.assert_not_called()

    def test_verification_requires_key(self):
        status, run = self.execute(['--verify'])
        self.assertEqual(status, 2)
        run.assert_not_called()

    def test_unknown_option_never_runs_forge(self):
        status, run = self.execute(['--mainnet'])
        self.assertEqual(status, 2)
        run.assert_not_called()

if __name__ == '__main__':
    unittest.main()
