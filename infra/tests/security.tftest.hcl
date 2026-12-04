# Provider mocks: these plans never connect to OCI or create infrastructure.
mock_provider "oci" {
  mock_resource "oci_core_public_ip" {
    defaults = { ip_address = "203.0.113.20" }
  }
  mock_resource "oci_database_autonomous_database" {
    defaults = { private_endpoint_ip = "10.42.20.10" }
  }
}

variables {
  region         = "ap-osaka-1"
  compartment_id = "ocid1.compartment.oc1..test"
}

run "bootstrap_does_not_expose_http_or_create_a_database" {
  command = plan
  assert {
    condition     = length(oci_database_autonomous_database.apex) == 0 && length(oci_load_balancer_listener.https) == 0
    error_message = "The first stage must reserve the IP without exposing an application or creating the paid database."
  }
  assert {
    condition     = length(oci_core_network_security_group_security_rule.adb_from_runner) == 0
    error_message = "SQL must remain closed until individual runner addresses are configured."
  }
  assert {
    condition     = length(oci_core_security_list.empty.ingress_security_rules) == 0 && length(oci_core_security_list.empty.egress_security_rules) == 0
    error_message = "Security Lists must not bypass the NSG restrictions."
  }
}

run "reject_database_without_secret" {
  command = plan
  variables {
    deploy_database = true
  }
  expect_failures = [oci_database_autonomous_database.apex]
}

run "database_stage_creates_only_the_database_without_a_listener" {
  command = plan
  variables {
    deploy_database          = true
    adb_admin_secret_id      = "ocid1.vaultsecret.oc1.ap-osaka-1.test"
    adb_admin_secret_version = 1
  }
  assert {
    condition = (
      length(oci_database_autonomous_database.apex) == 1 &&
      length(oci_load_balancer_listener.https) == 0 &&
      length(oci_load_balancer_backend.ords) == 0
    )
    error_message = "The database stage must create ADB without exposing an unfinished FLB listener."
  }
  assert {
    condition = (
      oci_database_autonomous_database.apex[0].secret_id == var.adb_admin_secret_id &&
      oci_database_autonomous_database.apex[0].secret_version_number == 1 &&
      oci_database_autonomous_database.apex[0].db_workload == "OLTP" &&
      oci_database_autonomous_database.apex[0].compute_model == "ECPU" &&
      oci_database_autonomous_database.apex[0].compute_count == 2 &&
      oci_database_autonomous_database.apex[0].data_storage_size_in_gb == 20
    )
    error_message = "ADB must use the OCI secret reference and the reviewed 2 ECPU / 20 GB configuration."
  }
}

run "waf_default_allows_later_protection_modules" {
  command = plan
  # RequestAccessControl API contract: CHECK is not a valid default action.
  assert {
    condition = one([
      for action in oci_waf_web_app_firewall_policy.main.actions : action.type
      if action.name == oci_waf_web_app_firewall_policy.main.request_access_control[0].default_action_name
    ]) == "ALLOW"
    error_message = "WAF request-access default must use ALLOW so unmatched traffic continues through later protection modules. CHECK is rejected by OCI."
  }
}

run "public_frontend_does_not_open_database_ports" {
  command = plan
  assert {
    condition = (
      oci_core_network_security_group_security_rule.web["0.0.0.0/0"].source == "0.0.0.0/0" &&
      oci_core_network_security_group_security_rule.web["0.0.0.0/0"].tcp_options[0].destination_port_range[0].min == 443 &&
      oci_core_network_security_group_security_rule.web["0.0.0.0/0"].tcp_options[0].destination_port_range[0].max == 443
    )
    error_message = "Internet-wide frontend access must be limited to HTTPS port 443."
  }
  assert {
    condition = (
      oci_core_network_security_group_security_rule.adb_from_flb.source_type == "NETWORK_SECURITY_GROUP" &&
      length(oci_core_network_security_group_security_rule.adb_from_runner) == 0 &&
      !contains(var.admin_allowed_cidrs, "0.0.0.0/0")
    )
    error_message = "Opening the frontend must not broaden direct ADB or SQL access."
  }
}

run "reject_public_admin_acl" {
  command = plan
  variables {
    admin_allowed_cidrs = ["0.0.0.0/0"]
  }
  expect_failures = [var.admin_allowed_cidrs]
}

run "reject_broad_runner_sql_access" {
  command = plan
  variables {
    runner_private_cidrs = ["10.42.0.0/16"]
  }
  expect_failures = [var.runner_private_cidrs]
}

run "reject_https_without_certificates" {
  command = plan
  variables {
    deploy_database     = true
    adb_admin_secret_id = "ocid1.vaultsecret.oc1.ap-osaka-1.test"
    enable_https        = true
  }
  expect_failures = [oci_load_balancer_backend_set.ords]
}

run "https_plan_uses_secret_reference_and_fixed_ip" {
  command = plan
  variables {
    deploy_database           = true
    adb_admin_secret_id       = "ocid1.vaultsecret.oc1.ap-osaka-1.test"
    enable_https              = true
    listener_certificate_id   = "ocid1.certificate.oc1.ap-osaka-1.test"
    adb_backend_ca_bundle_ids = ["ocid1.cabundle.oc1.ap-osaka-1.test"]
    runner_private_cidrs      = ["10.42.30.10/32"]
  }
  assert {
    condition     = oci_database_autonomous_database.apex[0].secret_id == var.adb_admin_secret_id && oci_database_autonomous_database.apex[0].secret_version_number == var.adb_admin_secret_version
    error_message = "ADB must use a secret OCID, never a plaintext ADMIN password."
  }
  assert {
    condition     = oci_load_balancer_backend_set.ords[0].ssl_configuration[0].verify_peer_certificate == true
    error_message = "Backend TLS certificate verification must remain enabled."
  }
  assert {
    condition     = oci_load_balancer_listener.https[0].port == 443 && length(oci_load_balancer_listener.https[0].ssl_configuration[0].certificate_ids) == 1
    error_message = "The frontend must terminate TLS with an OCI Certificates reference."
  }
}
