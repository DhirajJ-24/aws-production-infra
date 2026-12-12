# AWS production infrastructure

A small to-do list app (FastAPI + PostgreSQL) that runs on AWS. Terraform creates
all the infrastructure, including the servers, database and load balancer.

## How it works

```
Visitor --> Load balancer --> EC2 running Docker --> RDS PostgreSQL
            public subnets    private subnet        private subnet
```

- **Private by default:** the server and database have no public IP addresses.
  Each part accepts connections only from the part before it.
- **Self-healing:** Auto Scaling replaces the server if it fails its health check.
- **No AWS passwords in the code:** Terraform generates the database password and saves it
  encrypted in AWS Parameter Store.

**Built with:** Python, FastAPI, PostgreSQL, Docker, Terraform and AWS (VPC, ALB,
EC2 Auto Scaling, RDS, ECR, IAM).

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
