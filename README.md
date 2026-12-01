# AWS Secure Account Baseline (Terraform)

[![terraform-ci](https://github.com/dhramns/aws-secure-baseline-terraform/actions/workflows/terraform-ci.yml/badge.svg)](https://github.com/dhramns/aws-secure-baseline-terraform/actions/workflows/terraform-ci.yml)
![AWS](https://img.shields.io/badge/AWS-provider%205.x-FF9900?logo=amazonaws)

Everything a new AWS account should have **before** the first workload lands: a sensible VPC, tamper-evident audit logs, threat detection, posture checks, alerts that reach a human, and keyless CI/CD access.

It's the AWS counterpart of my [Azure landing zone](https://github.com/dhramns/azure-landing-zone-terraform).

## What it builds

| Module | Resources |
|---|---|
| `network` | VPC across 2–3 AZs with public and private subnets, an optional single NAT gateway, a free S3 gateway endpoint, a **locked-down default security group**, and VPC flow logs to CloudWatch |
| `audit-logging` | Multi-region CloudTrail with log file validation, encrypted with a **customer-managed KMS key** (rotation on). An audit S3 bucket with public access blocked, versioning, owner-enforced objects, TLS-only access and lifecycle tiering. AWS Config recording all resources, plus 10 managed rules |
| `threat-detection` | GuardDuty (S3 and EBS malware protection), Security Hub with the **AWS FSBP** and **CIS 1.4** standards, IAM Access Analyzer, an IAM password policy, account-wide S3 public access block, and EBS encryption by default |
| `alerting` | KMS-encrypted SNS topic, and EventBridge rules for **GuardDuty sev ≥ 7**, **critical Security Hub findings**, **any root user activity** and **IAM policy or access key changes**. Input transformers turn the JSON into readable one-line alerts. Also a monthly budget (80% actual, 100% forecast) |
| `github-oidc` | GitHub OIDC provider and a deploy role that only `main` and protected environments of named repos can assume |

## Architecture

![Architecture](docs/architecture.png)

<details><summary>Mermaid source</summary>

```mermaid
flowchart TB
  subgraph vpc[VPC 10.20.0.0/16]
    PUB[Public subnets x AZ] --- IGW[Internet GW]
    PRIV[Private subnets x AZ] --> NAT[NAT GW<br/>optional]
    PRIV --> S3E[S3 gateway endpoint]
  end
  vpc -->|flow logs| CWL[CloudWatch Logs]

  CT[CloudTrail<br/>all regions] -->|KMS| B[(Audit bucket)]
  CFG[AWS Config] -->|KMS| B
  GD[GuardDuty] --> EB{{EventBridge}}
  SH[Security Hub<br/>FSBP + CIS] --> EB
  CT -.root / IAM events.-> EB
  EB --> SNS[SNS topic<br/>KMS] --> MAIL[Email / on-call]
  BUD[Budget] --> SNS

  GH[GitHub Actions] -- OIDC --> ROLE[Deploy role]
```

</details>

## Usage

```bash
cp backend.hcl.example backend.hcl
terraform init -backend-config=backend.hcl
terraform plan  -var-file=environments/prod.tfvars -out=tfplan
terraform apply tfplan
```

SNS sends a confirmation email to each address in `alert_emails`. Alerts are delivered only after the link in that email is clicked.

## Design decisions

- **Policies use `aws_iam_policy_document`**, never inline JSON strings, so policies get validated and diffs stay readable.
- **The trail ARN is built from its parts** so the KMS and bucket policies can scope `aws:SourceArn` to *this* trail without a dependency cycle.
- **The default security group is emptied.** Resources that forget to set a group get no access instead of "allow all from self".
- **The OIDC trust is scoped to `ref:refs/heads/main` and `environment:*`.** A fork or a feature branch can't assume the deploy role.
- **One single NAT gateway, off by default.** That's fine for dev. Production should use one per AZ for resilience.

## Notes

- IAM and console sign-in events are global and are published in **us-east-1**. To alert on them, also deploy the `alerting` module with a `us-east-1` provider alias.
- Security Hub, GuardDuty and Config are charged by usage. On a quiet account they cost a few dollars a month.
- For multi-account setups, move CloudTrail and GuardDuty to organization level, delegated to a security account.
