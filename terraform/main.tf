data "aws_caller_identity" "current" {}

locals {
  name = "${var.project}-${var.environment}"
}

module "networking" {
  source = "./modules/networking"

  name         = local.name
  vpc_cidr     = var.vpc_cidr
  subnet_cidrs = var.subnet_cidrs
}

module "compute" {
  source = "./modules/compute"

  name              = local.name
  ami_id            = var.ami_id
  instance_type     = var.instance_type
  subnet_id         = module.networking.public_subnet_ids[0]
  security_group_id = module.networking.web_sg_id
  bucket_arn        = aws_s3_bucket.app.arn
  environment       = var.environment

  # The instance needs a working route to the internet to install Nginx
  depends_on = [module.networking]
}
