locals {
  tags = {
    Project   = "AI-hackathon-cloud-native"
    ManagedBy = "Terraform"
  }
  flb_subnet_cidr = cidrsubnet(var.vcn_cidr, 8, 10)
  adb_subnet_cidr = cidrsubnet(var.vcn_cidr, 8, 20)
  runner_sql_rules = {
    for pair in setproduct(var.runner_private_cidrs, var.runner_sql_ports) :
    "${pair[0]}:${pair[1]}" => { cidr = pair[0], port = pair[1] }
  }
}
