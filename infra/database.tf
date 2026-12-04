# Actions stage=database enables this resource without enabling the FLB listener.
# OCI resolves secret_id; Terraform never retrieves the ADMIN password contents.
resource "oci_database_autonomous_database" "apex" {
  count = var.deploy_database ? 1 : 0

  compartment_id                      = var.compartment_id
  display_name                        = "${var.name_prefix}-apex"
  db_name                             = var.adb_name
  db_workload                         = "OLTP"
  compute_model                       = "ECPU"
  compute_count                       = var.adb_ecpu_count
  data_storage_size_in_gb             = var.adb_storage_gb
  license_model                       = "LICENSE_INCLUDED"
  is_free_tier                        = false
  is_dedicated                        = false
  is_auto_scaling_enabled             = false
  is_auto_scaling_for_storage_enabled = false
  is_mtls_connection_required         = false
  secret_id                           = var.adb_admin_secret_id
  secret_version_number               = var.adb_admin_secret_version
  subnet_id                           = oci_core_subnet.adb.id
  private_endpoint_label              = "hackapex"
  nsg_ids                             = [oci_core_network_security_group.adb.id]
  whitelisted_ips                     = sort(tolist(var.admin_allowed_cidrs))
  freeform_tags                       = local.tags

  lifecycle {
    prevent_destroy = true
    precondition {
      condition     = var.adb_admin_secret_id != null
      error_message = "Create the ADMIN secret in OCI and set adb_admin_secret_id first."
    }
    postcondition {
      condition     = self.public_endpoint != null && self.public_endpoint != ""
      error_message = "The requested corporate-admin public endpoint was not returned. Check ECPU dual-endpoint/ACL support in Osaka; do not broaden network access."
    }
  }
}
