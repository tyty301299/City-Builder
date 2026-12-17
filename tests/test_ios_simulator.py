import importlib.util
import json
import os
from pathlib import Path
import plistlib
import subprocess
import tempfile
import unittest
from unittest.mock import patch

SPEC = importlib.util.spec_from_file_location("ios_simulator", Path(__file__).resolve().parents[1] / "scripts/ios_simulator.py")
sim = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(sim)


class FakeClock:
    def __init__(self):
        self.now = 0.0

    def __call__(self):
        return self.now

    def sleep(self, value):
        self.now += value


class SimulatorChecks(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.source = self.app("source.app")
        self.clock = FakeClock()
        self.commands = []
        self.current = None
        self.install_timeout = False
        self.install_exit = 0
        self.appear_after = 1
        self.after_reads = 0
        self.install_started = False
        self.booted = True
        self.launch_env = None

    def app(self, name, version="0.4.10", build="14", payload=b"game-pack", platform="iPhoneSimulator"):
        app = self.root / name
        app.mkdir()
        (app / "Info.plist").write_bytes(plistlib.dumps({"CFBundleIdentifier": "com.example.citybuilder",
            "CFBundleShortVersionString": version, "CFBundleVersion": build,
            "CFBundleExecutable": "CityBuilder", "CFBundleSupportedPlatforms": [platform]}))
        (app / "CityBuilder").write_bytes(b"fake-executable")
        (app / "CityBuilder").chmod(0o755)
        (app / "CityBuilder.pck").write_bytes(payload)
        return app

    def runner(self, args, **kwargs):
        self.commands.append(args)
        self.assertLessEqual(kwargs['timeout'], 60)
        output, code = "", 0
        if args[1:3] == ["lipo", "-archs"]:
            output = "x86_64"
        elif args[2:4] == ["list", "devices"]:
            output = json.dumps({'devices': {'com.apple.CoreSimulator.SimRuntime.iOS-26-5': [
                {'udid': 'TEST-DEVICE', 'name': 'iPhone 17', 'isAvailable': True,
                 'state': 'Booted' if self.booted else 'Shutdown'}]}})
        elif args[2] == "get_app_container":
            if self.install_started:
                self.after_reads += 1
                if self.after_reads >= self.appear_after:
                    self.current = self.source
            if self.current:
                output = str(self.current)
            else:
                code = 2
        elif args[2] == "install":
            self.install_started = True
            if self.install_timeout:
                self.clock.now += kwargs['timeout']
                raise subprocess.TimeoutExpired(args, kwargs['timeout'], output=b"guest still working")
            code = self.install_exit
        elif args[2] == "launch":
            self.launch_env = kwargs['env']
            output = sim.bundle_identity(self.source)["bundle_id"] + ": 12345\n"
        return subprocess.CompletedProcess(args, code, output)

    def run_helper(self, **kwargs):
        with patch.object(sim.platform, 'machine', return_value='x86_64'):
            return sim.launch_simulator(self.source, evidence_root=self.root/'evidence',
                runner=self.runner, clock=self.clock, sleep=self.clock.sleep, **kwargs)

    def count(self, action):
        return sum(len(c)>2 and c[1]=='simctl' and c[2]==action for c in self.commands)

    def test_matching_payload_skips_install_and_does_not_claim_ui(self):
        self.current = self.source
        result = self.run_helper()
        self.assertEqual(self.count('install'), 0)
        self.assertTrue(result['install_skipped'])
        self.assertTrue(result['launch_process_started'])
        self.assertFalse(result['menu_verified'])
        self.assertFalse(result['gameplay_verified'])
        self.assertEqual(result['pid'], 12345)
        self.assertTrue(Path(result['manifest']).is_file())
        self.assertFalse(any('terminate' in str(c) or 'uninstall' in c or 'erase' in c for c in self.commands))

    def test_timeout_then_delayed_guest_install_is_verified_without_retry(self):
        self.current = self.app('old.app', version='0.4.7', build='11')
        self.install_timeout = True
        self.appear_after = 3
        result = self.run_helper(timeout=120)
        self.assertTrue(result['install_host_timed_out'])
        self.assertTrue(result['installed_payload_verified'])
        self.assertEqual(self.count('install'), 1)
        self.assertEqual(self.after_reads, 3)
        self.assertEqual(self.count('launch'), 1)

    def test_timeout_without_matching_bundle_stops_at_deadline(self):
        self.current = self.app('old.app', payload=b'wrong')
        self.install_timeout = True
        self.appear_after = 1000
        with self.assertRaises(sim.SimulatorError) as caught:
            self.run_helper(timeout=70)
        self.assertEqual(self.count('install'), 1)
        self.assertEqual(self.count('launch'), 0)
        self.assertLessEqual(self.clock.now, 70)
        self.assertFalse(caught.exception.report['launch_process_started'])
        self.assertEqual(json.loads(Path(caught.exception.report['manifest']).read_text())['status'], 'blocked')

    def test_install_success_does_not_bypass_actual_payload_verification(self):
        self.current = self.app('wrong.app', payload=b'wrong')
        self.appear_after = 1000
        with self.assertRaises(sim.SimulatorError):
            self.run_helper(timeout=12)
        self.assertEqual(self.count('install'), 1)
        self.assertEqual(self.count('launch'), 0)

    def test_each_identity_field_requires_a_match(self):
        expected = sim.bundle_identity(self.source)
        for key in ['version', 'build', 'pck_sha256', 'executable_sha256', 'bundle_id']:
            actual = dict(expected, **{key: 'different'})
            self.assertFalse(sim._matches(actual, expected), key)

    def test_nonzero_install_does_not_trigger_blind_retry(self):
        self.install_exit = 5
        self.appear_after = 1000
        with self.assertRaises(sim.SimulatorError):
            self.run_helper()
        self.assertEqual(self.count('install'), 1)
        self.assertEqual(self.count('launch'), 0)

    def test_boot_is_bounded_and_no_qa_environment_leaks(self):
        self.booted = False
        self.current = self.source
        with patch.dict(os.environ, {'SIMCTL_CHILD_CITY_BUILDER_QA_SLOT': 'unrelated'}):
            self.run_helper(qa_name='report-only')
        self.assertEqual(self.count('boot'), 1)
        self.assertEqual(self.count('bootstatus'), 1)
        self.assertNotIn('SIMCTL_CHILD_CITY_BUILDER_QA_SLOT', self.launch_env)

    def test_qa_clone_changes_only_metadata_and_preserves_source(self):
        original = {str(p.relative_to(self.source)): p.read_bytes() for p in self.source.rglob('*') if p.is_file()}
        destination = sim.prepare_qa_app(self.source, self.root/'staging'/'QA.app')
        info = plistlib.loads((destination/'Info.plist').read_bytes())
        self.assertEqual(info['CFBundleIdentifier'], 'com.example.citybuilder.simulatorqa')
        self.assertEqual(info['CFBundleDisplayName'], 'City Builder QA')
        for path, content in original.items():
            self.assertEqual((self.source/path).read_bytes(), content)
            if path != 'Info.plist':
                self.assertEqual((destination/path).read_bytes(), content)
        self.assertTrue(os.access(destination/'CityBuilder', os.X_OK))

    def test_prepared_qa_bundle_is_the_only_launch_target(self):
        normal = self.source
        self.source = sim.prepare_qa_app(normal, self.root/'QA.app')
        self.current = self.source
        result = self.run_helper()
        self.assertEqual(result['expected']['bundle_id'], 'com.example.citybuilder.simulatorqa')
        launch = next(c for c in self.commands if c[2] == 'launch')
        self.assertEqual(launch[-1], 'com.example.citybuilder.simulatorqa')
        self.assertNotEqual(launch[-1], sim.bundle_identity(normal)['bundle_id'])

    def test_cold_boot_timeout_shares_global_deadline(self):
        self.booted = False
        base = self.runner
        def runner(args, **kwargs):
            if args[2] == 'bootstatus':
                self.clock.now += kwargs['timeout']
                raise subprocess.TimeoutExpired(args, kwargs['timeout'])
            return base(args, **kwargs)
        self.runner = runner
        with self.assertRaises(sim.SimulatorError):
            self.run_helper(timeout=35)
        self.assertLessEqual(self.clock.now, 35)
        self.assertEqual(self.count('install'), 0)

    def test_qa_clone_refuses_device_signed_or_overlapping_bundle(self):
        device = self.app('device.app', platform='iPhoneOS')
        with self.assertRaises(RuntimeError):
            sim.prepare_qa_app(device, self.root/'bad.app')
        self.assertFalse((self.root/'bad.app').exists())
        (self.source/'_CodeSignature').mkdir()
        with self.assertRaises(ValueError):
            sim.prepare_qa_app(self.source, self.root/'signed-clone.app')
        with self.assertRaises(ValueError):
            sim.prepare_qa_app(self.source, self.source/'child.app')

    def test_launch_requires_pid_not_just_zero_exit(self):
        self.current = self.source
        base = self.runner
        def runner(args, **kwargs):
            result = base(args, **kwargs)
            if args[2] == 'launch':
                result.stdout = 'No process launched'
            return result
        self.runner = runner
        with self.assertRaises(sim.SimulatorError):
            self.run_helper()


if __name__ == '__main__':
    unittest.main()
