# c7n-policies

Starter Cloud Custodian policies. Run these inside the dev container.

## Log in

Use read-only access while exploring (AWS `ReadOnlyAccess`, Azure `Reader`).

    # AWS (IAM Identity Center)
    aws configure sso
    aws sso login --use-device-code --profile <profile>

    # Azure
    az login --use-device-code
    az account set --subscription <sandbox-id>

## Run

    custodian validate policies/aws/inventory.yml policies/azure/inventory.yml

    custodian run --dryrun --profile <profile> --region <region> \
      -s output/aws policies/aws/inventory.yml
    custodian report -s output/aws -p ec2-inventory policies/aws/inventory.yml

    custodian run --dryrun -s output/azure policies/azure/inventory.yml
    custodian report -s output/azure -p vm-inventory policies/azure/inventory.yml

`output/` is git-ignored. Do not commit it.

## Tag compliance (AWS)

`policies/aws/tag-compliance.yml` finds EC2 instances, RDS instances, S3 buckets
and ECS services missing any of `costcentre`, `technical-owner` or
`business-owner`. Tag keys are case-sensitive, and a tag with an empty value
counts as present.

    custodian validate policies/aws/tag-compliance.yml

    # Report only (no notifications sent)
    custodian run --dryrun --profile <profile> --region <region> \
      -s output/tags policies/aws/tag-compliance.yml
    custodian report -s output/tags --format grid \
      --field costcentre=tag:costcentre \
      --field technical-owner=tag:technical-owner \
      --field business-owner=tag:business-owner \
      policies/aws/tag-compliance.yml

Running without `--dryrun` sends matches to SQS. That needs `sqs:SendMessage`
(more than `ReadOnlyAccess`) and a deployed
[c7n-mailer](https://cloudcustodian.io/docs/tools/c7n-mailer.html). Replace the
example email, account ID, region and queue URL in the policy first. For
`resource-owner` to use the owner tags, set this in `mailer.yml`:

    contact_tags:
      - technical-owner
      - business-owner
