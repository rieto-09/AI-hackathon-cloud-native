variable "region" {
  description = "OCI region identifier for this deployment."
  type        = string
}

variable "compartment_id" {
  description = "OCID of the compartment containing the hackathon resources."
  type        = string

  validation {
    condition     = can(regex("^ocid1\\.compartment\\.", var.compartment_id))
    error_message = "compartment_id must be a compartment OCID."
  }
}

variable "oci_auth" {
  description = "Use an existing user's short-lived session; no dynamic group or IAM policy changes."
  type        = string
  default     = "SecurityToken"
  validation {
    condition     = var.oci_auth == "SecurityToken"
    error_message = "This workflow uses SecurityToken authentication with existing user permissions."
  }
}

variable "oci_config_profile" {
  description = "Session profile imported into ~/.oci/config of the runner service account."
  type        = string
  default     = "HACKATHON"
  validation {
    condition     = can(regex("^[A-Za-z0-9_-]+$", var.oci_config_profile))
    error_message = "Use a profile name containing letters, digits, underscores, or hyphens."
  }
}

variable "name_prefix" {
  type    = string
  default = "hackathon"
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,19}$", var.name_prefix))
    error_message = "Use 2-20 lowercase letters, digits, or hyphens, starting with a letter."
  }
}

variable "vcn_cidr" {
  description = "New dedicated VCN. Review overlap with existing networks before applying."
  type        = string
  default     = "10.42.0.0/16"
  validation {
    condition     = can(cidrnetmask(var.vcn_cidr)) && can(cidrsubnet(var.vcn_cidr, 8, 20))
    error_message = "Use an IPv4 VCN CIDR with room for the generated subnets (normally /16)."
  }
}

variable "admin_allowed_cidrs" {
  description = "Public corporate egress IPv4 CIDRs allowed on the ADB public endpoint."
  type        = set(string)
  default     = ["192.86.158.72/32"]
  validation {
    condition = length(var.admin_allowed_cidrs) > 0 && alltrue([
      for cidr in var.admin_allowed_cidrs : can(cidrnetmask(cidr)) && !endswith(cidr, "/0")
    ])
    error_message = "Supply explicit corporate IPv4 CIDRs; /0 is prohibited."
  }
}

variable "web_allowed_cidrs" {
  description = "Public IPv4 source CIDRs allowed to reach FLB HTTPS; internet-wide by default. ADB direct and SQL access are controlled separately."
  type        = set(string)
  default     = ["0.0.0.0/0"]
  validation {
    condition     = length(var.web_allowed_cidrs) > 0 && alltrue([for cidr in var.web_allowed_cidrs : can(cidrnetmask(cidr))])
    error_message = "Supply at least one IPv4 CIDR."
  }
}

variable "runner_private_cidrs" {
  description = "Dedicated runner private IPv4 /32s with routed access to this VCN. Empty means SQL access is closed."
  type        = set(string)
  default     = []
  validation {
    condition     = alltrue([for cidr in var.runner_private_cidrs : can(cidrnetmask(cidr)) && endswith(cidr, "/32")])
    error_message = "Use individual private runner IPv4 /32s, not an entire subnet."
  }
}

variable "runner_sql_ports" {
  description = "ADB TCPS ports; TLS uses 1521 and mTLS uses 1522. Check the actual connection string."
  type        = set(number)
  default     = [1521]
  validation {
    condition     = length(var.runner_sql_ports) > 0 && alltrue([for port in var.runner_sql_ports : contains([1521, 1522], port)])
    error_message = "Only ADB TCPS ports 1521 and 1522 are allowed."
  }
}

variable "deploy_database" {
  description = "false for network/IP bootstrap; true after the ADMIN secret is prepared. Do not switch back to false after creation."
  type        = bool
  default     = false
}

variable "adb_admin_secret_id" {
  description = "Existing OCI Secret OCID containing the ADMIN password. Never supply the password itself."
  type        = string
  default     = null
  validation {
    condition     = var.adb_admin_secret_id == null ? true : can(regex("^ocid1\\.vaultsecret\\.", var.adb_admin_secret_id))
    error_message = "Supply an OCI vaultsecret OCID."
  }
}

variable "adb_admin_secret_version" {
  description = "Explicit existing secret version for reproducible creation/rotation."
  type        = number
  default     = 1
  validation {
    condition     = var.adb_admin_secret_version >= 1 && floor(var.adb_admin_secret_version) == var.adb_admin_secret_version
    error_message = "Secret version must be a positive integer."
  }
}

variable "adb_name" {
  type    = string
  default = "HACKAPEX"
  validation {
    condition     = can(regex("^[A-Za-z][A-Za-z0-9]{0,13}$", var.adb_name))
    error_message = "Use 1-14 alphanumeric characters, starting with a letter."
  }
}

variable "adb_ecpu_count" {
  description = "Paid ECPU model; verify Osaka service limits before apply."
  type        = number
  default     = 2
  validation {
    condition     = var.adb_ecpu_count >= 2 && floor(var.adb_ecpu_count) == var.adb_ecpu_count
    error_message = "Use at least 2 ECPUs."
  }
}

variable "adb_storage_gb" {
  type    = number
  default = 20
  validation {
    condition     = var.adb_storage_gb >= 20 && var.adb_storage_gb <= 393216 && floor(var.adb_storage_gb) == var.adb_storage_gb
    error_message = "Use an integer storage size of at least 20 GB within service limits."
  }
}

variable "enable_https" {
  description = "Enable only after database, listener certificate, and backend CA bundle are ready."
  type        = bool
  default     = false
}

variable "listener_certificate_id" {
  description = "OCI Certificates certificate OCID, imported manually. No private key is read by Terraform."
  type        = string
  default     = null
  validation {
    condition     = var.listener_certificate_id == null ? true : can(regex("^ocid1\\.certificate\\.", var.listener_certificate_id))
    error_message = "Supply an OCI Certificates certificate OCID."
  }
}

variable "adb_backend_ca_bundle_ids" {
  description = "OCI Certificates CA bundle/CA OCIDs that trust the ADB ORDS server certificate chain."
  type        = list(string)
  default     = []
  validation {
    condition     = alltrue([for id in var.adb_backend_ca_bundle_ids : can(regex("^ocid1\\.(cabundle|certificateauthority)\\.", id))])
    error_message = "Supply OCI CA bundle or certificate authority OCIDs."
  }
}

variable "waf_protection_capabilities" {
  description = "Optional reviewed managed protections: map of capability key to version from the regional WAF catalogue. Initially only the explicit demo access rule is enabled."
  type        = map(number)
  default     = {}
  validation {
    condition     = alltrue([for version in values(var.waf_protection_capabilities) : version >= 1 && floor(version) == version])
    error_message = "Protection capability versions must be positive integers."
  }
}
