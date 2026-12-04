import base64
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "scripts" / "check_oci_session.py"
spec = importlib.util.spec_from_file_location("check_oci_session", SCRIPT)
session = importlib.util.module_from_spec(spec)
spec.loader.exec_module(session)


class SessionGuardTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        root = Path(self.temp.name).resolve()
        self.config = root / "config"
        self.key = root / "key"
        self.token = root / "token"
        self.key.write_text("synthetic-test-key", encoding="utf-8")
        self.config.write_text(f"[HACKATHON]\nkey_file={self.key}\nsecurity_token_file={self.token}\n", encoding="utf-8")
        self.write_token(time.time() + 3500)
        for path in (self.config, self.key, self.token):
            path.chmod(0o600)

    def write_token(self, expiry):
        payload = base64.urlsafe_b64encode(json.dumps({"exp": expiry}).encode()).decode().rstrip("=")
        self.token.write_text("synthetic-header." + payload + ".synthetic-signature", encoding="utf-8")

    def test_fresh_user_session_passes(self):
        self.assertGreater(session.check_session(self.config, "HACKATHON", 1800), 30)

    def test_expired_and_short_sessions_stop(self):
        for expiry in (time.time() - 1, time.time() + 300):
            self.write_token(expiry)
            with self.assertRaises(ValueError):
                session.check_session(self.config, "HACKATHON", 900)

    def test_wrong_profile_stops(self):
        with self.assertRaises(ValueError):
            session.check_session(self.config, "DEFAULT", 900)

    def test_missing_signing_key_stops(self):
        self.key.unlink()
        with self.assertRaises(ValueError):
            session.check_session(self.config, "HACKATHON", 900)

    def test_malformed_token_is_not_logged(self):
        secret_marker = "SYNTHETIC_PRIVATE_TEST_VALUE"
        self.token.write_text(secret_marker, encoding="utf-8")
        result = subprocess.run(
            [sys.executable, str(SCRIPT)], capture_output=True, text=True,
            env={**os.environ, "OCI_CONFIG_FILE": str(self.config), "OCI_CLI_PROFILE": "HACKATHON"},
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn(secret_marker, result.stdout + result.stderr)

    def test_expiry_reason_is_reported_without_token(self):
        self.write_token(time.time() - 1)
        token_contents = self.token.read_text(encoding="utf-8")
        result = subprocess.run(
            [sys.executable, str(SCRIPT)], capture_output=True, text=True,
            env={**os.environ, "OCI_CONFIG_FILE": str(self.config), "OCI_CLI_PROFILE": "HACKATHON"},
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Session expired or insufficient lifetime", result.stderr)
        self.assertNotIn(token_contents, result.stdout + result.stderr)

    @unittest.skipIf(os.name == "nt", "POSIX file permission enforcement")
    def test_group_readable_credentials_stop(self):
        self.key.chmod(0o640)
        with self.assertRaises(ValueError):
            session.check_session(self.config, "HACKATHON", 900)


if __name__ == "__main__":
    unittest.main()
