output "flb_public_ip" {
  description = "Use this stable address for the listener certificate IP SAN."
  value       = oci_core_public_ip.flb.ip_address
}

output "flb_id" {
  value = oci_load_balancer_load_balancer.main.id
}

output "apex_entry_url" {
  description = "Only populated after HTTPS is enabled. IP-based APEX redirects/login still require live validation."
  value       = var.enable_https ? "https://${oci_core_public_ip.flb.ip_address}/ords/" : null
}

output "network" {
  description = "Runner needs routed connectivity and DNS resolution to this VCN; no runner VM is created by this stack."
  value = {
    vcn_id        = oci_core_vcn.main.id
    flb_subnet_id = oci_core_subnet.flb.id
    adb_subnet_id = oci_core_subnet.adb.id
    adb_nsg_id    = oci_core_network_security_group.adb.id
  }
}

output "adb_id" {
  value = try(oci_database_autonomous_database.apex[0].id, null)
}

output "adb_state" {
  description = "Confirm AVAILABLE after the database stage completes."
  value       = try(oci_database_autonomous_database.apex[0].state, null)
}

output "adb_apex_url" {
  description = "ADB-provided APEX URL, separate from the future FLB entry URL; reachability depends on network access."
  value       = try(oci_database_autonomous_database.apex[0].connection_urls[0].apex_url, null)
}

output "adb_private_ip" {
  value = try(oci_database_autonomous_database.apex[0].private_endpoint_ip, null)
}

output "adb_apex_version" {
  description = "Compare with the export source (26.1.6) before application import."
  value       = try(oci_database_autonomous_database.apex[0].apex_details[0].apex_version, null)
}

output "adb_public_endpoint" {
  description = "Verify that the corporate ACL and dual endpoint are reflected in the OCI console after apply."
  value       = try(oci_database_autonomous_database.apex[0].public_endpoint, null)
}

output "log_group_id" {
  description = "FLB access/error logs and regional WAF logs (30-day retention)."
  value       = oci_logging_log_group.main.id
}
