# AWS production infrastructure

A small to-do list app (FastAPI + PostgreSQL) that runs on AWS. Terraform creates
all the infrastructure, including the servers, database and load balancer, in two
separate copies: **dev** for testing and **prod** for users.

## How it works

```
Visitor --> Load balancer --> EC2 running Docker --> RDS PostgreSQL
            public subnets    private subnets       private subnets
```

- **Private by default:** the servers and database have no public IP addresses.
  Each part accepts connections only from the part before it.
- **Self-healing:** Auto Scaling replaces any server that fails its health check.
- **No AWS passwords in the code:** Terraform generates the database password and saves it
  encrypted in AWS Parameter Store. GitHub Actions logs in to AWS with OIDC, so no
  AWS keys are stored in GitHub.
- **Monitoring:** CloudWatch collects the app's logs, shows a dashboard and emails
  an alert when the app is down, returns errors or runs short of CPU or storage.

## Dev and prod

Dev and prod are built from the same Terraform module, so they work the same way.
Each has its own network, load balancer, servers, database, alarms and Terraform
state, so a change or `terraform destroy` in dev can't affect prod.

|            | Dev                    | Prod                                      |
|------------|------------------------|-------------------------------------------|
| Servers    | 1                      | 2, one in each Availability Zone          |
| Deployment | Automatic on each push | Only after approval on GitHub             |
| Subnets    | `172.31.48–51.0/24`    | `172.31.52–55.0/24`                       |

## Deployment

```
git push --> tests --> build image --> deploy to dev --> approve --> deploy to prod
```

1. Each push to `main` runs the tests and builds one Docker image, saved in ECR.
2. The image is deployed to dev.
3. Prod waits until it's approved in GitHub's `production` environment. Prod then
   gets **the same image** that ran in dev, without a rebuild.

Each deployment starts new servers before removing the old ones, so the app stays
up. If the new version doesn't become healthy, the deployment goes back to the old
one. The AWS role for prod can only be used after approval, and it can't upload images.

## Project layout

```
app/                      FastAPI app and web page
migrations/               Database tables (Alembic)
tests/                    Tests (pytest)
.github/workflows/        deploy.yml: test, build, dev, prod
                          deploy-to.yml: the deploy steps, shared by dev and prod
terraform/
├── bootstrap/            Shared: state bucket, ECR, GitHub roles, alert email
├── modules/todo/         Everything one copy of the app needs
├── dev/                  The dev copy
└── prod/                 The prod copy
```

**Built with:** Python, FastAPI, PostgreSQL, Docker, Terraform, GitHub Actions and
AWS (VPC, ALB, EC2 Auto Scaling, RDS, ECR, IAM, Parameter Store, CloudWatch, SNS).

## Status

- [x] To-do app running in Docker
- [x] AWS infrastructure with Terraform
- [x] Automatic deployment with GitHub Actions
- [x] Monitoring and alarms with CloudWatch
- [x] Separate dev and prod environments

The AWS environment is turned off when not in use, so there's no live link.

## Run it on your computer

With Docker Desktop running:

```bash
docker compose up --build
```

- To-do list: http://localhost:8000
- API docs: http://localhost:8000/docs

Press Ctrl+C to stop. Your tasks are kept for next time. To delete them too, run
`docker compose down -v`.

## Run the tests

```bash
python3 -m venv .venv
.venv/bin/pip install -r requirements-dev.txt
.venv/bin/python -m pytest
```

## Turn it on in AWS

The `bootstrap` folder is applied once and stays on. Then each copy is turned on
and off separately, from its own folder:

```bash
cd terraform/dev    # or terraform/prod
terraform init -backend-config="bucket=$(terraform -chdir=../bootstrap output -raw bucket_name)"
terraform apply     # turn on
terraform destroy   # turn off
```

Each folder needs a `my-ip.auto.tfvars` file with your IP address, the only one
allowed to open the app:

```hcl
my_ip = "203.0.113.10"
```
