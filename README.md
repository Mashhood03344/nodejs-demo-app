# Node.js CI/CD Pipeline

An automated application delivery pipeline using Node.js,
Docker, GitHub Actions, Docker Hub, Kubernetes and Argo CD.

## Objective

Implement a secure, reproducible and automated CI/CD
workflow following production engineering practices.

## Application Endpoints

| Endpoint | Purpose |
| --- | --- |
| / | Application homepage |
| /health | Liveness verification |
| /ready | Readiness verification |
| /api/info | Application metadata |

## Implementation Status

- [x] Application implementation
- [x] Automated HTTP integration tests
- [ ] Dependency lockfile verification
- [ ] Container build verification
- [ ] Container security scanning
- [ ] Continuous integration
- [ ] GitOps continuous deployment
- [ ] Deployment verification
- [ ] Rollback verification

## Documentation

Detailed architecture, security, deployment and
verification documentation will be added as the
implementation progresses.