#!/bin/bash
# Run ONCE in AWS CloudShell (ap-south-1): bash bootstrap.sh <github-user> <repo-name>
# The repository must already exist and be public.
set -euo pipefail

OWNER="$1"
REPO="$2"
REGION="ap-south-1"
PREFIX="guvi-p3"
ROLE="github-actions-terraform"

ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
STATE_BUCKET="$PREFIX-tfstate-$ACCOUNT"

# 1. State bucket
aws s3api create-bucket --bucket "$STATE_BUCKET" --region "$REGION" \
  --create-bucket-configuration LocationConstraint="$REGION"
aws s3api put-bucket-versioning --bucket "$STATE_BUCKET" \
  --versioning-configuration Status=Enabled
aws s3api put-bucket-encryption --bucket "$STATE_BUCKET" \
  --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
aws s3api put-public-access-block --bucket "$STATE_BUCKET" \
  --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

# 2. GitHub OIDC provider (skipped if it already exists)
PROVIDER="arn:aws:iam::$ACCOUNT:oidc-provider/token.actions.githubusercontent.com"
aws iam get-open-id-connect-provider --open-id-connect-provider-arn "$PROVIDER" >/dev/null 2>&1 ||
  aws iam create-open-id-connect-provider \
    --url https://token.actions.githubusercontent.com \
    --client-id-list sts.amazonaws.com

# 3. Numeric IDs, used in the newer GitHub subject format
INFO=$(curl -fsS "https://api.github.com/repos/$OWNER/$REPO")
FULL=$(echo "$INFO" | jq -r .full_name)
OWNER=${FULL%/*}
REPO=${FULL#*/}
NEW="repo:$OWNER@$(echo "$INFO" | jq -r .owner.id)/$REPO@$(echo "$INFO" | jq -r .id)"
OLD="repo:$OWNER/$REPO"

cat > trust.json <<JSON
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": { "Federated": "$PROVIDER" },
    "Action": "sts:AssumeRoleWithWebIdentity",
    "Condition": {
      "StringEquals": {
        "token.actions.githubusercontent.com:aud": "sts.amazonaws.com",
        "token.actions.githubusercontent.com:sub": [
          "$NEW:ref:refs/heads/main",
          "$NEW:environment:production",
          "$OLD:ref:refs/heads/main",
          "$OLD:environment:production"
        ]
      }
    }
  }]
}
JSON

cat > policy.json <<JSON
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": "ec2:*",
      "Resource": "*",
      "Condition": { "StringEquals": { "aws:RequestedRegion": "$REGION" } }
    },
    {
      "Effect": "Allow",
      "Action": "s3:*",
      "Resource": ["arn:aws:s3:::$PREFIX-*", "arn:aws:s3:::$PREFIX-*/*"]
    },
    {
      "Effect": "Allow",
      "Action": "iam:*",
      "Resource": [
        "arn:aws:iam::$ACCOUNT:role/$PREFIX-*",
        "arn:aws:iam::$ACCOUNT:instance-profile/$PREFIX-*"
      ]
    }
  ]
}
JSON

aws iam create-role --role-name "$ROLE" --assume-role-policy-document file://trust.json >/dev/null
aws iam put-role-policy --role-name "$ROLE" --policy-name terraform-deploy --policy-document file://policy.json

AMI=$(aws ssm get-parameter --region "$REGION" \
  --name /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 \
  --query Parameter.Value --output text)

echo
echo "Add these as GitHub repository VARIABLES:"
echo "AWS_ROLE_ARN    = arn:aws:iam::$ACCOUNT:role/$ROLE"
echo "TF_STATE_BUCKET = $STATE_BUCKET"
echo "AMI_ID          = $AMI"
