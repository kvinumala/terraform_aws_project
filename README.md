# Project-03: AWS Infrastructure with Terraform and GitHub Actions

Push to `main` -> fmt, init, validate, plan -> plan artifact -> manual approval -> apply -> outputs -> validation.

## Resources
VPC, two public subnets, internet gateway, route table, security group, EC2 (Nginx), Elastic IP,
encrypted and versioned private S3 bucket, IAM role and instance profile.

## Structure
- `terraform/` root configuration, S3 backend with native locking
- `terraform/modules/networking`, `terraform/modules/compute`
- `.github/workflows/terraform.yml` (deploy), `destroy.yml` (cleanup)
- `scripts/bootstrap.sh` one-time setup of state bucket and OIDC role

## Setup
1. Create a public GitHub repository.
2. In AWS CloudShell (ap-south-1): `bash bootstrap.sh <github-user> <repo>`.
3. Add repository variables `AWS_ROLE_ARN`, `TF_STATE_BUCKET`, `AMI_ID`.
4. Create environment `production` with yourself as required reviewer.
5. Push to `main`, then approve the deployment.

## Security
OIDC (no stored AWS keys), no SSH, IMDSv2, encrypted volume and buckets, state kept out of Git.

## Application URL
_Add after deployment._
