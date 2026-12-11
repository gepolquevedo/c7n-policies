# c7n-policies

Starter Cloud Custodian policies.

Run `custodian` from a local install (`uv tool install c7n` or `pipx install c7n`),
or on demand without installing: `uv tool run --from c7n custodian ...`.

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

`policies/aws/tag-compliance.yml` is report only: it has no actions. A resource
is non-compliant if any of these tags is missing, empty or invalid:

- `costcentre` or `CostCentre` (either spelling is accepted), which must be a
  whole number (digits only, so `CC100`, `12.5`, `-1` and `" 42"` are invalid)
- `technical-owner`
- `business-owner`
- `data-classification`, which must also be one of `public`, `internal`,
  `confidential` or `restricted` (placeholder values: confirm against company policy)

Tag keys and values are case-sensitive, so `Confidential` is invalid.

Resources checked: EC2 instances (not terminated), EBS volumes, RDS instances
and clusters, S3 buckets, ECS services, Lambda functions, DynamoDB tables, EFS,
classic and application/network load balancers, VPCs, customer-managed KMS
keys, Secrets Manager secrets, SQS queues and SNS topics.

    scripts/tag-report.sh <profile> [region]   # region defaults to ap-southeast-2

The script validates the policies, dry-runs them and writes
`output/tags/tag-compliance.csv`: one row per non-compliant resource with its
tag values and what is wrong. It works with `ReadOnlyAccess`.

Notifying owners (c7n-mailer) and enforcement are planned for later phases.

## Tag compliance (Azure)

`policies/azure/tag-compliance.yml` applies the same rules as the AWS policy
(four required tags, same allowed `data-classification` values, report only) to
23 Azure resource types: resource groups, VMs, scale sets, disks, snapshots,
storage accounts, SQL servers and databases, PostgreSQL and MySQL flexible
servers, Cosmos DB, Key Vaults, web apps, App Service plans, AKS, container
registries, load balancers, public IPs, VNets, NSGs, Redis, Service Bus and Event Hub.
Resource groups that Azure manages itself (`MC_*`, `NetworkWatcherRG`,
`DefaultResourceGroup-*`, `cloud-shell-storage-*`) are skipped.

    custodian validate policies/azure/tag-compliance.yml

    az login --use-device-code
    az account set --subscription <sandbox-id>
    custodian run --dryrun -s output/azure-tags policies/azure/tag-compliance.yml

Azure treats tag names as case-insensitive, but Custodian does not: apart from
the two accepted cost centre spellings, a tag such as `Business-Owner` is
reported as missing `business-owner`. Install the Azure
provider with `uv tool install c7n --with c7n-azure`, or run on demand with
`uv tool run --from c7n-azure custodian ...`. `scripts/tag-report.sh` is
AWS-only for now.
