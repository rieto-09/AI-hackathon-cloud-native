terraform {
  required_version = ">= 1.14.0, < 2.0.0"

  required_providers {
    oci = {
      source  = "oracle/oci"
      version = ">= 8.18.0, < 9.0.0"
    }
  }

  # The bucket is bootstrapped separately, never inside its own state.
  backend "oci" {}
}
