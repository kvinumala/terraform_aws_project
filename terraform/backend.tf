terraform {
  backend "s3" {
    # bucket is passed by the pipeline: -backend-config="bucket=..."
    key          = "project-03/terraform.tfstate"
    region       = "ap-south-1"
    encrypt      = true
    use_lockfile = true # S3 native state locking
  }
}
