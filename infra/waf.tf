resource "oci_waf_web_app_firewall_policy" "main" {
  compartment_id = var.compartment_id
  display_name   = "${var.name_prefix}-waf-policy"
  freeform_tags  = local.tags

  actions {
    name = "allow"
    type = "ALLOW"
  }
  actions {
    name = "block"
    type = "RETURN_HTTP_RESPONSE"
    code = 403
    body {
      type = "STATIC_TEXT"
      text = "Blocked by hackathon WAF policy"
    }
  }
  request_access_control {
    # OCI permits ALLOW or RETURN_HTTP_RESPONSE here, not CHECK.
    # ALLOW continues with later modules, including request protection.
    default_action_name = "allow"
    rules {
      name               = "hackathon-demo-block"
      type               = "ACCESS_CONTROL"
      action_name        = "block"
      condition_language = "JMESPATH"
      condition          = "http.request.headers.\"x-hackathon-demo\"[0] == 'block'"
    }
  }
  dynamic "request_protection" {
    for_each = length(var.waf_protection_capabilities) > 0 ? [1] : []
    content {
      body_inspection_size_limit_in_bytes = 8192
      rules {
        name                       = "reviewed-managed-protections"
        type                       = "PROTECTION"
        action_name                = "block"
        is_body_inspection_enabled = true
        dynamic "protection_capabilities" {
          for_each = var.waf_protection_capabilities
          content {
            key     = protection_capabilities.key
            version = protection_capabilities.value
          }
        }
      }
    }
  }
}

resource "oci_waf_web_app_firewall" "main" {
  compartment_id             = var.compartment_id
  display_name               = "${var.name_prefix}-waf"
  backend_type               = "LOAD_BALANCER"
  load_balancer_id           = oci_load_balancer_load_balancer.main.id
  web_app_firewall_policy_id = oci_waf_web_app_firewall_policy.main.id
  freeform_tags              = local.tags
}
