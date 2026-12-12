import hashlib
import io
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

    def test_missing_usb_tool_installs_from_requirements(self):
        class Result:
            def __init__(self, code):
                self.returncode = code
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "requirements.txt").write_text("pymobiledevice3==11.75.0\n", encoding="utf-8")
            with patch.object(installer, "RELEASE", root), \
                 patch.object(installer, "PYTHON_PACKAGES", root / "python"), \
                 patch.object(installer.subprocess, "run", side_effect=[Result(1), Result(0)]) as run:
                installer.python_environment()
                command = run.call_args_list[1].args[0]
                self.assertIn("-r", command)
                self.assertIn(str(root / "requirements.txt"), command)

    def test_local_server_serves_prepared_package(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory)
            (path / "KidsHome.deb").write_bytes(b"test package")
            (path / "private.txt").write_text("private", encoding="utf-8")
            with patch.object(installer, "SERVER_DIR", path), \
                 patch.object(installer, "download_asset", return_value=path / "KidsHome.deb"):
                try:
                    port = installer.ensure_server()
                    with urllib.request.urlopen(f"http://127.0.0.1:{port}/", timeout=5) as response:
                        page = response.read().decode("utf-8")
                        self.assertIn('href="/KidsHome.deb"', page)
                        self.assertIn('href="/Substrate.deb"', page)
                        self.assertNotIn("private.txt", page)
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

    def test_download_latest_release_fetches_only_requested_asset(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            payloads = {"KidsIOS.ipa": b"ipa", "KidsHome.deb": b"deb"}
            assets = [{"name": name, "size": len(data), "digest": "sha256:" + hashlib.sha256(data).hexdigest(),
                       "browser_download_url": f"https://github.com/tsiens/kidsios/releases/download/v1/{name}"}
                      for name, data in payloads.items()]
            responses = [io.BytesIO(json.dumps({"tag_name": "v1", "assets": assets}).encode()),
                         io.BytesIO(payloads["KidsHome.deb"])]
            with patch.object(installer, "INSTALL_DIR", root), patch.object(installer, "release_tag", None), \
                 patch.object(installer, "release_assets", None), patch("urllib.request.urlopen", side_effect=responses) as urlopen:
                installer.download_asset("KidsHome.deb")
                self.assertEqual(installer.release_tag, "v1")
                self.assertEqual((root / "KidsHome.deb").read_bytes(), payloads["KidsHome.deb"])
                self.assertFalse((root / "KidsIOS.ipa").exists())
                installer.download_asset("KidsHome.deb")
                self.assertEqual(urlopen.call_count, 2)
                self.assertTrue(urlopen.call_args.args[0].full_url.startswith("https://gh-proxy.com/https://github.com/"))

    def test_release_checksum_failure_discards_downloads(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            assets = [{"name": name, "size": 3, "digest": "sha256:" + "0" * 64,
                       "browser_download_url": f"https://github.com/tsiens/kidsios/releases/download/v1/{name}"}
                      for name in ("KidsIOS.ipa", "KidsHome.deb")]
            responses = [io.BytesIO(json.dumps({"tag_name": "v1", "assets": assets}).encode()), io.BytesIO(b"bad")]
            with patch.object(installer, "INSTALL_DIR", root), patch.object(installer, "release_tag", None), patch.object(installer, "release_assets", None), \
                 patch("urllib.request.urlopen", side_effect=responses):
                with self.assertRaises(RuntimeError):
                    installer.download_asset("KidsIOS.ipa")
                self.assertFalse((root / "KidsIOS.ipa").exists())
                self.assertFalse((root / "KidsIOS.ipa.part").exists())

    def test_installation_rejects_device_error_even_with_zero_exit_code(self):
        class Result:
            def __init__(self, stdout="", stderr=""):
                self.returncode = 0
                self.stdout = stdout
                self.stderr = stderr
        with tempfile.TemporaryDirectory() as directory:
            (Path(directory) / "KidsIOS.ipa").write_bytes(b"ipa")
            devices = json.dumps([{"ConnectionType": "USB"}])
            with patch.object(installer, "download_asset", return_value=Path(directory) / "KidsIOS.ipa"), \
                 patch.object(installer, "python_environment", return_value={}), \
                 patch.object(installer.subprocess, "run", side_effect=[Result(devices), Result(stderr="MismatchedApplicationIdentifierEntitlement")]) as run:
                with self.assertRaises(RuntimeError):
                    installer.install_ipa()
                self.assertFalse(any("uninstall" in call.args[0] for call in run.call_args_list))


if __name__ == "__main__":
    unittest.main()
