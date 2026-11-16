# Payment service



![Traffic from DNS to the pod](docs/traffic.svg)

![Infrastructure availability, scale, and failure](docs/platform.svg)

![DevSecOps pipeline](docs/pipeline.svg)


This service listens on port 8005. SQL migration `python migrate.py` runs as an Argo CD PreSync job before the new pods. It changes `{env}_payments`.

## How to verify this service

1. Open a pull request. Gitleaks, tests, Helm lint, SonarQube, the repository scan, and the image scan must be green. The image is not pushed.
2. Merge to `main`. The pipeline scans again, writes the SBOM, pushes `shopsphere-payment-service`, signs it, and updates only `values/dev.yaml`.
3. In Argo CD at `https://argocd.dev.infralabx.space`, the dev application syncs. A column change is migrated, then the pods roll. Check the PreSync job is Complete and the Deployment is Ready.
4. QA, UAT, pre-prod, and prod move only by a pull request in shopsphere-gitops. Prod still needs a person to press Sync.

Account numbers in these pictures are masked. Non-prod ends in 7726. Prod ends in 6823. Management ends in 5105.

Every environment in both accounts has the same shape. ECR images and the private image bucket are copied to `us-west-1` as well as across accounts. The database password, the queue password, and the JWT are created by a Lambda in that account and stored in Secrets Manager. Terraform keeps the secret name. External Secrets mounts the value into the pod. Redis uses IAM authentication and has no stored password. The Lambda rotates those passwords every 7 days. The shop does not accept file uploads, so there is no virus-scanning function.

The payment service creates a Razorpay order, checks the signature, and records the payment. It is a Python service and listens on port 8005.


## Platform path

This is the path from DNS to the pod. The service below is one hop on it.

```mermaid
flowchart TD
  browser[Browser] --> dns[Route 53 shop.env.infralabx.space]
  dns --> cf[CloudFront]
  cf -->|/images/*| s3[Private S3]
  cf -->|/api/*| alb[ALB]
  alb --> ing[Ingress]
  ing --> gw[api-gateway]
  gw --> svc[This service]
  svc --> data[Aurora Redis or Amazon MQ]
```

The platform is highly available in two Availability Zones: two nodes, two pod replicas spread across zones, a PodDisruptionBudget, and a Horizontal Pod Autoscaler up to six replicas. Aurora has a writer and a reader behind RDS Proxy. Pre-prod and prod also replicate Aurora to `us-west-1`. Account numbers in docs are masked. Non-prod ends in `7726`. Prod ends in `6823`. Management ends in `5105`.


## Where it sits

```mermaid
flowchart LR
  browser[Browser] --> gw[api-gateway]
  gw -->|/api/payments| pay[payment-service:8005]
  pay --> razor[Razorpay]
  pay --> proxy[RDS Proxy]
  proxy --> db["Aurora database env_payments"]
  pay --> order[order status]
```

1. The browser calls `/api/payments` with the JWT.
2. The gateway rewrites the path to `/api/v1/payments` and proxies to port 8005.
3. The service creates the payment with Razorpay and stores the record in `{env}_payments` through the RDS Proxy.
4. After a verified payment it updates the order status.
5. Razorpay keys live in Secrets Manager for that environment. The pipeline does not copy them into GitHub.

## How this service is released

The service repository holds the code, the Dockerfile, and the Helm chart. GitHub Actions is CI only.

1. A pull request runs Gitleaks, tests, Helm lint, a Trivy scan of the repository, and an image build. Trivy scans that image. The image is not pushed.
2. A merge to `main` repeats the image scan, writes a CycloneDX SBOM, pushes one tag, and signs it with Cosign to the dev ECR repository `dev-shopsphere-payment-service`.
3. The same workflow updates only `payment-service/values/dev.yaml` in [shopsphere-gitops](https://github.com/Johnson9393/shopsphere-gitops). The write uses a short-lived GitHub App token.
4. Argo CD in the dev cluster sees the new tag and syncs. QA, UAT, pre-prod, and prod do not change until a pull request in the GitOps repository copies that tag into the value file for that environment.
5. `@Johnson9393/qa-team` owns the QA and UAT value files. `@Johnson9393/release-team` owns pre-prod and prod. Prod does not sync itself. A person presses Sync in Argo CD.

The chart runs at least two replicas, spreads them across Availability Zones, keeps one pod available during a voluntary disruption, and scales up to six replicas when CPU stays above 70 percent.

Dev, QA, and UAT pull from the non-prod account registry. Pre-prod and prod value files name the registry in the prod account. The platform repository is [shopsphere-infra](https://github.com/Johnson9393/shopsphere-infra).

## Service reference

Payment processing microservice with Razorpay integration built with Python and Flask.

## Features

- Create Razorpay payment orders
- Verify payment signatures
- Handle Razorpay webhooks
- Update order status after successful payment
- PostgreSQL for payment records
- JWT authentication

## Technology Stack

- Python 3.11+, Flask, SQLAlchemy, PostgreSQL, Razorpay SDK

## API Endpoints

- `POST /api/v1/payments/create-order` - Create Razorpay order
- `POST /api/v1/payments/verify` - Verify payment
- `GET /api/v1/payments/order/:orderId` - Get payment details
- `POST /api/v1/payments/webhook` - Razorpay webhook handler
- `GET /health` - Health check

## Razorpay Test Card

- Card: 4111 1111 1111 1111
- Expiry: Any future date
- CVV: Any 3 digits

## Environment Variables

See `.env.example` for configuration.

## Running Locally

```bash
pip install -r requirements.txt
python app.py
```

Service runs on port 8005.
