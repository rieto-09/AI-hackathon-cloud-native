"""Local readiness guard: never prints or uploads session credentials.

This checks file permissions and expiry, not token authenticity or IAM grants.
Terraform/OCI perform authentication and authorization when the job runs.
"""

import argparse
import base64
import configparser
import json
import os
from pathlib import Path
import stat
import sys
import time


class SessionReadinessError(ValueError):
    """Only fixed, credential-free messages may use this exception."""


def check_session(config_path, profile, minimum_seconds):
    config_path = Path(config_path).expanduser()
    config = configparser.ConfigParser(interpolation=None)
    if not config.read(config_path, encoding="utf-8") or not config.has_section(profile):
        raise SessionReadinessError("Session profile missing. Import a fresh HACKATHON session as the runner service account.")
    if os.name != "nt" and stat.S_IMODE(config_path.stat().st_mode) & 0o077:
        raise SessionReadinessError("OCI config must be readable only by its owner (chmod 600).")
    paths = []
    for field in ("key_file", "security_token_file"):
        value = config.get(profile, field, fallback="")
        if not value:
            raise SessionReadinessError("The selected profile must contain both key_file and security_token_file.")
        path = Path(value).expanduser()
        if not path.is_absolute() or not path.is_file():
            raise SessionReadinessError("Session credential file missing; import the session with OCI CLI.")
        if os.name != "nt" and stat.S_IMODE(path.stat().st_mode) & 0o077:
            raise SessionReadinessError("Session credential files must be readable only by their owner (chmod 600).")
        paths.append(path)
    try:
        token = paths[1].read_text(encoding="utf-8").strip()
        payload_part = token.split(".")[1]
        payload = json.loads(base64.urlsafe_b64decode(payload_part + "=" * (-len(payload_part) % 4)))
        expiry = float(payload["exp"])
        if not (0 < expiry < float("inf")):
            raise ValueError
    except (ValueError, KeyError, IndexError, TypeError, UnicodeError):
        raise SessionReadinessError("Cannot read session expiration; import a fresh OCI CLI session.") from None
    remaining = expiry - time.time()
    if remaining < minimum_seconds:
        raise SessionReadinessError("Session expired or insufficient lifetime. Authenticate again and import a fresh session before continuing.")
    return int(remaining // 60)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--min-remaining-seconds", type=int, default=900)
    args = parser.parse_args()
    if args.min_remaining_seconds < 0:
        parser.error("Minimum remaining lifetime cannot be negative")
    try:
        minutes = check_session(
            os.environ.get("OCI_CONFIG_FILE", "~/.oci/config"),
            os.environ.get("OCI_CLI_PROFILE", "HACKATHON"),
            args.min_remaining_seconds,
        )
    except SessionReadinessError as error:
        # These messages are fixed literals, never parser/file exception text.
        print(f"OCI session readiness failed: {error}", file=sys.stderr)
        return 1
    except (ValueError, OSError, configparser.Error):
        # Never propagate parser/file errors that could contain secret values.
        print("OCI session is missing, unreadable, insecure, expired, or too close to expiry. Import a fresh owner-only HACKATHON session as the runner service account.", file=sys.stderr)
        return 1
    print(f"Local session readiness check passed ({minutes} minutes remaining); OCI permissions are not yet verified.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
