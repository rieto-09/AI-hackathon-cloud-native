resource "oci_logging_log_group" "main" {
  compartment_id = var.compartment_id
  display_name   = "${var.name_prefix}-logs"
  freeform_tags  = local.tags
}

resource "oci_logging_log" "flb" {
  for_each = toset(["access", "error"])

  display_name       = "${var.name_prefix}-flb-${each.value}"
  log_group_id       = oci_logging_log_group.main.id
  log_type           = "SERVICE"
  is_enabled         = true
  retention_duration = 30
  configuration {
    compartment_id = var.compartment_id
    source {
      source_type = "OCISERVICE"
      service     = "loadbalancer"
      resource    = oci_load_balancer_load_balancer.main.id
      category    = each.value
    }
  }
  freeform_tags = local.tags
}

resource "oci_logging_log" "waf" {
  display_name       = "${var.name_prefix}-waf"
  log_group_id       = oci_logging_log_group.main.id
  log_type           = "SERVICE"
  is_enabled         = true
  retention_duration = 30
  configuration {
    compartment_id = var.compartment_id
    source {
      source_type = "OCISERVICE"
      service     = "waf"
      resource    = oci_waf_web_app_firewall.main.id
      category    = "all"
    }
  }
  freeform_tags = local.tags
}
