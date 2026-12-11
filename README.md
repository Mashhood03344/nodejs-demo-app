# Secure Cloud-Native CI/CD and GitOps Delivery Platform

**Elevate Labs — Task 1 | Mash-hood Hamid Malik**

A Node.js application delivery pipeline that builds, tests, scans and publishes immutable container artifacts with GitHub Actions, then promotes approved artifacts through Git to Kubernetes using Argo CD. The implementation extends the assignment into a production-oriented delivery platform with explicit security, release governance and operational verification.

## Assignment requirements

| Requirement | Implementation |
|---|---|
| Sample Node.js application | Express application in `src/app.js`, HTTP integration tests in `tests/` |
| Containerization | Multi-stage Dockerfile, deterministic dependencies and non-root runtime |
| GitHub Actions workflow | `.github/workflows/main.yml` validates PRs and publishes releases on relevant pushes to `main` |
| Automated test, build and push | Application tests, dependency audit, container smoke tests, Trivy gate and Docker Hub publishing |
| Evidence and repository documentation | This README, engineering documents and screenshots |

## Delivery architecture

```mermaid
flowchart LR
  A[Developer feature branch] --> B[Protected application PR]
  B --> C[GitHub Actions release]
  C --> D[Docker Hub immutable artifact]
  C --> E[Automated promotion PR]
  D --> E
  E --> F[Maintainer approval and validation]
  F --> G[Main: production Kustomize overlay]
  G --> H[Argo CD reconciliation]
  H --> I[Kubernetes deployment]
  I --> J[Application verification]
```

GitHub Actions does not hold Kubernetes deployment credentials. Git is the deployment source of truth. Argo CD pulls desired state and reconciles it; Kubernetes manages the workload lifecycle. The promotion PR requires maintainer approval, including approval of bot-created workflow runs. This is controlled continuous delivery, not unattended deployment.

## Technology stack

Node.js 24, Express, native Node.js test runner, Docker, Docker Hub, GitHub Actions, Trivy, Dependabot, Kustomize, Kubeconform, Kubernetes 1.30.14, containerd, Calico and Argo CD. The application runs on an existing kubeadm cluster, not a newly provisioned cloud service.

## Application endpoints

| Path | Purpose |
|---|---|
| `/` | Visible release homepage |
| `/health` | Liveness response |
| `/ready` | Readiness response |
| `/api/info` | Application name and source commit SHA |
| Unknown path | HTTP 404 |

## Demonstrated lifecycle

The baseline release was deployed, a visible application change was tested and published, the new artifact was promoted automatically through a bot-created PR, and Argo CD automatically deployed it. A Git-only rollback restored the previous artifact. The restoration merge subsequently produced an OutOfSync → Synced/Progressing → Synced/Healthy transition. See [verification](docs/verification.md) for evidence and the final identity acceptance check.

| Release | Source commit | Registry digest prefix |
|---|---|---|
| Baseline | `bea22b1` | `afb378493437` |
| Release 2.0 | `cec0903` | `d0575e95aba8` |

![Original application](screenshots/e2e-01-original-application.png)

![Updated application](screenshots/e2e-16-updated-application.png)

![Successful release pipeline](screenshots/e2e-05-release-pipeline-success.png)

![Argo CD terminal synchronization and automated deployment history](screenshots/e2e-15-argocd-deployment-success.png)

## Repository guide

- `.github/workflows/`: application delivery and independent manifest validation
- `.github/dependabot.yml`: dependency update proposals
- `src/`, `tests/`: application and integration tests
- `Dockerfile`, `.dockerignore`, `package.json`, `package-lock.json`: container and dependency definitions
- `deploy/base/`: reusable workload configuration
- `deploy/overlays/production/`: environment-specific image digest, scheduling, quota and network policy
- `deploy/bootstrap/`: administrator-owned namespace
- `argocd/`: restricted AppProject and Application
- `screenshots/`: execution evidence

## Engineering documentation

- [Architecture and design decisions](docs/architecture.md)
- [Security controls and boundaries](docs/security.md)
- [Deployment and operating procedures](docs/deployment.md)
- [Rollback and restoration](docs/rollback.md)
- [Verification, evidence and troubleshooting](docs/verification.md)

Repository: https://github.com/Mashhood03344/nodejs-demo-app

Registry: https://hub.docker.com/r/mashhood101/nodejs-demo-app

## Scope

Production-oriented controls were exercised on a single application replica and a shared existing cluster. No public ingress, HA guarantee, load testing, signed artifact attestations, or comprehensive disaster recovery claim is made. See the individual documents for tested controls and remaining limitations.
