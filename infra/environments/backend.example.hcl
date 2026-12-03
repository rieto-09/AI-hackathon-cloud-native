# User-provided state location. Verify PRIVATE access and versioning in OCI.
# GitHub Actions uses the same location through repository variables.
# Never use a PAR or store credentials in this file.
region    = "ap-osaka-1"
namespace = "orasejapan"
bucket    = "bucket-AI-hackathon"
key       = "hackathon/terraform.tfstate"
auth                = "SecurityToken"
config_file_profile = "HACKATHON"
