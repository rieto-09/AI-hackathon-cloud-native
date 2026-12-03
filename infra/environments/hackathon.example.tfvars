# Phase 1: create network, fixed IP, FLB, and WAF without a listener.
# Pass this file with -var-file; it is not loaded automatically.
region         = "ap-osaka-1"
compartment_id = "ocid1.compartment.oc1..aaaaaaaaao7sf7k7w66xycvd4zof3mqhxvp74uwkp57jg2gg35lf5lh4n34a"

admin_allowed_cidrs  = ["192.86.158.72/32"]
web_allowed_cidrs    = ["0.0.0.0/0"]
runner_private_cidrs = []

deploy_database = false
enable_https    = false

# Phase 2: retain deploy_database=true thereafter.
# deploy_database          = true
# adb_admin_secret_id      = "ocid1.vaultsecret.oc1.ap-osaka-1.REPLACE_ME"
# adb_admin_secret_version = 1

# Phase 3: retain deploy_database=true and enable HTTPS.
# enable_https             = true
# listener_certificate_id = "ocid1.certificate.oc1.ap-osaka-1.REPLACE_ME"
# adb_backend_ca_bundle_ids = ["ocid1.cabundle.oc1.ap-osaka-1.REPLACE_ME"]
