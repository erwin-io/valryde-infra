"""Security/contract regression tests. No live HTTP, DB, service or secret access."""
import copy
import importlib.util
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'scripts/validate'))
import configuration
import traccar_e2e


class ConfigurationTests(unittest.TestCase):
    def setUp(self):
        self.config=json.loads((ROOT/'config/linux/development.example.json').read_text())

    def load_modified(self, config, provisioning=False):
        with tempfile.TemporaryDirectory() as directory:
            path=Path(directory)/'deployment.json'
            path.write_text(json.dumps(config))
            return configuration.load(path,provisioning)

    def test_examples_and_disabled_production(self):
        for path in (ROOT/'config').rglob('*.example.json'):
            configuration.load(path)
        with self.assertRaises(ValueError):
            configuration.load(ROOT/'config/linux/vultr.example.json',True)

    def test_version_manifest_and_examples_agree(self):
        manifest=json.loads((ROOT/'config/shared/versions.json').read_text())
        self.assertEqual(manifest['traccar'],self.config['traccar']['version'])
        self.assertEqual(manifest['postgresqlMajor'],self.config['postgresql']['major'])
        self.assertEqual(len(manifest['assets']['linux']['sha256']),64)

    def test_production_cannot_be_enabled_by_one_flag(self):
        bad=json.loads((ROOT/'config/linux/vultr.example.json').read_text())
        bad['deploymentEnabled']=True
        with self.assertRaises(ValueError):
            self.load_modified(bad,True)

    def test_secrets_and_unknown_fields_rejected(self):
        for key in ['password','token','cookie','unexpected']:
            bad=copy.deepcopy(self.config)
            bad['postgresql'][key]='DUMMY_NOT_A_SECRET'
            with self.assertRaises(ValueError):
                self.load_modified(bad)

    def test_security_limits(self):
        mutations=[('postgresql','host','0.0.0.0'),('postgresql','role','x; DROP DATABASE live;'),
                   ('postgresql','poolSize',100),('linux','dataDirectory','/'),
                   ('backup','automaticDeletion',True),('traccar','webPort',5434),
                   ('traccar','webPort',443),
                   ('traccar','heapInitialMiB',1024)]
        for section,key,value in mutations:
            with self.subTest(section=section,key=key):
                bad=copy.deepcopy(self.config);bad[section][key]=value
                with self.assertRaises(ValueError):
                    self.load_modified(bad)

    def test_windows_unconsumed_changes_fail(self):
        bad=json.loads((ROOT/'config/windows/development.example.json').read_text())
        bad['postgresql']['port']=6000
        with self.assertRaises(ValueError):
            self.load_modified(bad,True)

    def test_bool_cannot_be_a_port(self):
        self.config['postgresql']['port']=True
        with self.assertRaises(ValueError):
            self.load_modified(self.config)

    def test_linux_rendering_escapes_password(self):
        spec=importlib.util.spec_from_file_location('linux_runtime',ROOT/'platforms/linux/maintenance/runtime.py')
        module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
        xml=module.render_xml(self.config,'DUMMY<&VALUE')
        self.assertIn('DUMMY&lt;&amp;VALUE',xml)
        self.assertIn('127.0.0.1:5434/traccar_db',xml)
        self.assertNotIn('0.0.0.0',xml)

    def test_linux_restore_rejects_live_target_before_database_access(self):
        from unittest.mock import patch
        spec=importlib.util.spec_from_file_location('linux_runtime_guard',ROOT/'platforms/linux/maintenance/runtime.py')
        module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
        with patch.object(module,'identity'),patch.object(module,'sql') as database:
            with self.assertRaisesRegex(RuntimeError,'live restore forbidden'):
                module.restore_check(self.config,'DOES_NOT_EXIST.dump','traccar_db')
            database.assert_not_called()

    def test_shared_cli_requires_write_opt_in(self):
        result=subprocess.run([sys.executable,str(ROOT/'scripts/validate/traccar_e2e.py')],capture_output=True,text=True)
        self.assertEqual(result.returncode,2)
        self.assertIn('--allow-synthetic-writes',result.stderr)

    def test_install_plan_has_no_runtime_effect(self):
        result=subprocess.run([sys.executable,str(ROOT/'scripts/install/install.py'),'--config',str(ROOT/'config/linux/development.example.json'),'--action','traccar'],capture_output=True,text=True)
        self.assertEqual(result.returncode,0,result.stderr)
        self.assertEqual(json.loads(result.stdout)['mode'],'PLAN_ONLY')


class SocketParsingTests(unittest.TestCase):
    class ClosedSocket:
        def sendall(self,data): pass
        def recv(self,count): return b''
        def close(self): pass

    def test_closed_handshake_fails_without_infinite_loop(self):
        from unittest.mock import patch
        client=type('Client',(),{'cookie_header':lambda self:'DUMMY=LOCAL_TEST'})()
        with patch.object(traccar_e2e.socket,'create_connection',return_value=self.ClosedSocket()):
            with self.assertRaisesRegex(RuntimeError,'CLOSED_DURING_HANDSHAKE'):
                traccar_e2e.PrivateSocket(client)


class ReadOnlyConnectivityTests(unittest.TestCase):
    def test_only_session_writes_and_no_admin_credentials(self):
        from unittest.mock import patch
        requests=[]
        class Client:
            def login(self,email,password):
                requests.append(('POST','/api/session'))
                return dict(administrator=False,readonly=True,deviceReadonly=True,limitCommands=True)
            def call(self,method,path):
                requests.append((method,path.split('?')[0]))
                if path=='/api/server': return {'version':'6.16.0'}
                if path=='/api/devices': return [{'id':n,'uniqueId':'VALRYDE-SIM-%04d'%n} for n in (1,2)]
                if path=='/api/positions': return [{'deviceId':n,'fixTime':'2026-10-20T00:00:00Z'} for n in (1,2)]
                return []
        with patch.object(traccar_e2e,'Client',Client),patch.object(traccar_e2e,'PrivateSocket') as ws:
            result=traccar_e2e.connectivity_only(dict(TraccarServiceEmail='dummy',TraccarServicePassword='dummy'))
        self.assertEqual(result['devices'],2)
        self.assertEqual(ws.call_count,2)
        self.assertEqual([(m,p) for m,p in requests if m!='GET'],[('POST','/api/session'),('DELETE','/api/session')])

    def test_connectivity_requires_new_evidence_path_before_secret_access(self):
        result=subprocess.run([sys.executable,'-B',str(ROOT/'scripts/validate/traccar_e2e.py'),'--connectivity-only'],capture_output=True,text=True)
        self.assertEqual(result.returncode,2)
        self.assertIn('--report is required',result.stderr)
        with tempfile.TemporaryDirectory() as directory:
            report=Path(directory)/'existing.json';report.write_text('sentinel')
            result=subprocess.run([sys.executable,'-B',str(ROOT/'scripts/validate/traccar_e2e.py'),'--connectivity-only','--report',str(report)],capture_output=True,text=True)
            self.assertEqual(result.returncode,2)
            self.assertEqual(report.read_text(),'sentinel')


@unittest.skipUnless(sys.platform=='win32','Windows DPAPI provisioning plan only')
class BridgeCredentialPlanTests(unittest.TestCase):
    def test_default_plan_does_not_create_private_material(self):
        import os
        target=Path(os.environ['LOCALAPPDATA'])/'VALRYDE/Bridge/.env.bridge.dpapi'
        parent=target.parent
        before=(parent.exists(),target.stat().st_mtime_ns if target.exists() else None)
        result=subprocess.run(['powershell.exe','-NoProfile','-File',str(ROOT/'platforms/windows/security/Prepare-BridgeServiceCredential.ps1')],capture_output=True,text=True)
        self.assertEqual(result.returncode,0,result.stderr)
        plan=json.loads(result.stdout)
        self.assertEqual(plan['Mode'],'PLAN_ONLY')
        self.assertEqual(set(plan['Keys']),{'TRACCAR_EMAIL','TRACCAR_PASSWORD'})
        self.assertTrue(plan['OwnerApprovalRequired'])
        self.assertFalse(plan['CredentialValuesDisplayed'])
        self.assertEqual(before,(parent.exists(),target.stat().st_mtime_ns if target.exists() else None))
        self.assertNotIn('TraccarAdmin',result.stdout)


if __name__=='__main__':
    unittest.main()
