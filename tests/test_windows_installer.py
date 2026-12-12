import hashlib
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import urllib.request
import urllib.error


spec = importlib.util.spec_from_file_location("kidsios_installer", Path(__file__).resolve().parents[1] / "windows/kidsios.py")
installer = importlib.util.module_from_spec(spec)
spec.loader.exec_module(installer)


class InstallerTests(unittest.TestCase):
    def test_local_package_checks_digest_before_serving(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "packages").mkdir()
            target = root / "served"
            data = b"official package"
            expected = hashlib.sha256(data).hexdigest()
            (root / "packages" / "test.deb").write_bytes(data)
            with patch.object(installer, "RELEASE", root), patch.object(installer, "SERVER_DIR", target), \
                 patch.object(installer, "PACKAGES", (("test.deb", expected),)), \
                 patch("urllib.request.urlopen", side_effect=AssertionError("unexpected network request")):
                installer.prepare_official_packages()
                self.assertEqual((target / "test.deb").read_bytes(), data)
            (root / "packages" / "bad.deb").write_bytes(b"wrong")
            with patch.object(installer, "RELEASE", root), patch.object(installer, "SERVER_DIR", target), \
                 patch.object(installer, "PACKAGES", (("bad.deb", expected),)):
                with self.assertRaises(RuntimeError):
                    installer.prepare_official_packages()
                self.assertFalse((target / "bad.deb").exists())

    def test_jailbreak_guide_does_not_open_browser(self):
        with patch("webbrowser.open") as browser:
            installer.jailbreak()
            browser.assert_not_called()

    def test_local_server_serves_prepared_package(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory)
            (path / "KidsHome.deb").write_bytes(b"test package")
            (path / "private.txt").write_text("private", encoding="utf-8")
            with patch.object(installer, "SERVER_DIR", path):
                try:
                    port = installer.ensure_server()
                    with urllib.request.urlopen(f"http://127.0.0.1:{port}/KidsHome.deb", timeout=5) as response:
                        self.assertEqual(response.read(), b"test package")
                    with self.assertRaises(urllib.error.HTTPError) as error:
                        urllib.request.urlopen(f"http://127.0.0.1:{port}/private.txt", timeout=5)
                    self.assertEqual(error.exception.code, 404)
                finally:
                    if installer.server:
                        installer.server.shutdown()
                        installer.server.server_close()
                        installer.server = None

    def test_installation_rejects_device_error_even_with_zero_exit_code(self):
        class Result:
            def __init__(self, stdout="", stderr=""):
                self.returncode = 0
                self.stdout = stdout
                self.stderr = stderr
        with tempfile.TemporaryDirectory() as directory:
            (Path(directory) / "KidsIOS.ipa").write_bytes(b"ipa")
            devices = json.dumps([{"ConnectionType": "USB"}])
            with patch.object(installer, "RELEASE", Path(directory)), \
                 patch.object(installer, "python_environment", return_value={}), \
                 patch.object(installer.subprocess, "run", side_effect=[Result(devices), Result(stderr="MismatchedApplicationIdentifierEntitlement")]) as run:
                with self.assertRaises(RuntimeError):
                    installer.install_ipa()
                self.assertFalse(any("uninstall" in call.args[0] for call in run.call_args_list))


if __name__ == "__main__":
    unittest.main()
