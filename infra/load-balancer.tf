resource "oci_core_public_ip" "flb" {
  compartment_id = var.compartment_id
  lifetime       = "RESERVED"
  display_name   = "${var.name_prefix}-flb-fixed-ip"
  freeform_tags  = local.tags
  lifecycle {
    prevent_destroy = true
    # The FLB reserved_ips block owns the attachment after creation.
    # Do not unset the private_ip_id assigned by the Load Balancer service.
    ignore_changes = [private_ip_id]
  }
}

resource "oci_load_balancer_load_balancer" "main" {
  compartment_id               = var.compartment_id
  display_name                 = "${var.name_prefix}-flb"
  shape                        = "flexible"
  is_private                   = false
  ip_mode                      = "IPV4"
  is_delete_protection_enabled = true
  subnet_ids                   = [oci_core_subnet.flb.id]
  network_security_group_ids   = [oci_core_network_security_group.flb.id]
  shape_details {
    minimum_bandwidth_in_mbps = 10
    maximum_bandwidth_in_mbps = 10
  }
  reserved_ips {
    id = oci_core_public_ip.flb.id
  }
  freeform_tags = local.tags
}

resource "oci_load_balancer_backend_set" "ords" {
  count = var.enable_https ? 1 : 0

  load_balancer_id = oci_load_balancer_load_balancer.main.id
  name             = "adb-ords-https"
  policy           = "ROUND_ROBIN"
  health_checker {
    protocol            = "HTTP"
    port                = 443
    url_path            = "/ords/"
    return_code         = 302
    is_force_plain_text = false
    interval_ms         = 10000
    timeout_in_millis   = 3000
    retries             = 3
  }
  ssl_configuration {
    protocols                         = ["TLSv1.2"]
    verify_peer_certificate           = true
    verify_depth                      = 5
    trusted_certificate_authority_ids = var.adb_backend_ca_bundle_ids
  }
  lifecycle {
    precondition {
      condition     = var.deploy_database && var.listener_certificate_id != null && length(var.adb_backend_ca_bundle_ids) > 0
      error_message = "HTTPS requires deploy_database, listener_certificate_id, and an ADB backend trust bundle."
    }
  }
}

resource "oci_load_balancer_backend" "ords" {
  count = var.enable_https ? 1 : 0

  load_balancer_id = oci_load_balancer_load_balancer.main.id
  backendset_name  = oci_load_balancer_backend_set.ords[0].name
  ip_address       = try(oci_database_autonomous_database.apex[0].private_endpoint_ip, "")
  port             = 443
  weight           = 1
}

resource "oci_load_balancer_listener" "https" {
  count = var.enable_https ? 1 : 0

  load_balancer_id         = oci_load_balancer_load_balancer.main.id
  name                     = "https"
  port                     = 443
  protocol                 = "HTTP"
  default_backend_set_name = oci_load_balancer_backend_set.ords[0].name
  connection_configuration {
    idle_timeout_in_seconds = 300
  }
  ssl_configuration {
    certificate_ids         = [var.listener_certificate_id]
    protocols               = ["TLSv1.2"]
    verify_peer_certificate = false
  }
  # Ensure the first live request is already subject to WAF evaluation.
  depends_on = [oci_waf_web_app_firewall.main, oci_load_balancer_backend.ords]
}
