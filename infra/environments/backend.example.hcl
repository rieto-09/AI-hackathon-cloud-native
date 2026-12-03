# Existing PRIVATE, versioned Object Storage bucket. Do not use a PAR.
# This is a template: replace namespace and bucket before initializing.
region    = "ap-osaka-1"
namespace = "REPLACE_WITH_OBJECT_STORAGE_NAMESPACE"
bucket    = "REPLACE_WITH_PRIVATE_STATE_BUCKET"
key       = "hackathon/terraform.tfstate"
auth      = "InstancePrincipal"
