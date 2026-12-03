"""Create non-secret Terraform CI inputs; never fetch secret values."""

import json
import os
from pathlib import Path
import sys


def main():
    if len(sys.argv) != 2:
        raise SystemExit("Usage: terraform-inputs.py OUTPUT_FILE")
    stage = os.environ.get("DEPLOYMENT_STAGE", "network")
    if stage not in {"network", "database", "https"}:
        raise SystemExit("Unsupported deployment stage")
    values = {
        "oci_auth": "SecurityToken",
        "oci_config_profile": os.environ.get("OCI_CLI_PROFILE", "HACKATHON"),
        "deploy_database": stage in {"database", "https"},
        "enable_https": stage == "https",
    }
    if values["deploy_database"]:
        secret_id = os.environ.get("ADB_ADMIN_SECRET_ID", "").strip()
        if not secret_id.startswith("ocid1.vaultsecret."):
            raise SystemExit("Configure the ADB_ADMIN_SECRET_ID repository variable (OCID only)")
        values["adb_admin_secret_id"] = secret_id
        try:
            values["adb_admin_secret_version"] = int(os.environ.get("ADB_ADMIN_SECRET_VERSION", "") or "1")
        except ValueError:
            raise SystemExit("ADB_ADMIN_SECRET_VERSION must be an integer") from None
    if stage == "https":
        certificate_id = os.environ.get("LISTENER_CERTIFICATE_ID", "").strip()
        if not certificate_id.startswith("ocid1.certificate."):
            raise SystemExit("Configure LISTENER_CERTIFICATE_ID (OCI Certificates OCID only)")
        values["listener_certificate_id"] = certificate_id
        try:
            bundles = json.loads(os.environ.get("ADB_BACKEND_CA_BUNDLE_IDS", "") or "[]")
        except json.JSONDecodeError:
            raise SystemExit("ADB_BACKEND_CA_BUNDLE_IDS must be a JSON array of OCIDs") from None
        if not isinstance(bundles, list) or not bundles or not all(
            isinstance(item, str) and item.startswith(("ocid1.cabundle.", "ocid1.certificateauthority."))
            for item in bundles
        ):
            raise SystemExit("Supply at least one ADB_BACKEND_CA_BUNDLE_IDS CA/CA bundle OCID")
        values["adb_backend_ca_bundle_ids"] = bundles
    output = Path(sys.argv[1])
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(values, indent=2) + "\n", encoding="utf-8")
    print(f"Terraform inputs prepared for stage: {stage} (OCIDs only, no passwords)")


if __name__ == "__main__":
    main()
