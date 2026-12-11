# Deployment and operating procedures

## Prerequisites

GitHub repository and hosted Actions runners, Docker Hub repository and secrets `DOCKERHUB_USERNAME` / `DOCKERHUB_TOKEN` (write-capable for publishing), existing Kubernetes cluster with kubectl on the administration host, Calico and Argo CD. Public image pulls do not require an image pull secret. Local Node.js or Docker is not required for the demonstrated hosted CI flow.

## Application workflow (`.github/workflows/main.yml`)

- PR to main: validate all application changes without publishing or promotion. Manual dispatch is validation-only.
- Push to main: release when `src/**`, `tests/**`, `package.json`, `package-lock.json`, `Dockerfile`, `.dockerignore` or the application workflow change.
- Concurrency groups isolate refs; obsolete non-main runs may be cancelled, main runs are not deliberately cancelled by this setting.
- Application Validation: checkout pinned action, Node 24 setup with npm cache, `npm ci`, `npm test`, production dependency audit.
- Build, Verify and Publish: build linux/amd64 with source SHA as `APP_VERSION` and OCI revision/source labels; execute restricted container and verify runtime endpoints, UID and shutdown; collect logs on failure, remove test container, Trivy image scan; authenticate and publish only on main push. Inspect repository digest, validate SHA-256 format and transfer digest through job outputs; logout.
- Create GitOps Promotion PR: verify published digest with registry inspection, install pinned Kustomize v5.7.1, edit image using `kustomize edit set image`, render overlay, verify desired reference, check Git diff, verify main has not advanced, validate/reuse or create automation branch and open PR. Maintainer approves bot-created workflow runs and merges only after checks pass.

### Application release evidence

![Required application pull request validation](../screenshots/e2e-04-application-pr-checks.png)

*Required application pull request validation.*

![Successful main-branch release workflow](../screenshots/e2e-05-release-pipeline-success.png)

*Successful main-branch release workflow.*

![Published commit-tagged registry artifacts](../screenshots/e2e-08-dockerhub-release-artifacts.png)

*Published commit-tagged registry artifacts.*
### Promotion evidence

![Automated promotion job and PR creation](../screenshots/e2e-09-automated-promotion.png)

*Automated promotion job and PR creation.*

![Desired image digest change in the promotion PR](../screenshots/e2e-10-promotion-digest-change.png)

*Desired image digest change in the promotion PR.*

![Approved bot-created promotion PR merged](../screenshots/e2e-12-promotion-pr-merged.png)

*Approved bot-created promotion PR merged.*

![Actions history demonstrating release-trigger filtering](../screenshots/e2e-13-cyclic-trigger-prevention.png)

*Actions history demonstrating release-trigger filtering.*

### Release job configuration details

The hosted jobs use Ubuntu 24.04. The checkout and Node setup actions are pinned by full commit SHA. The release build uses `APP_VERSION` equal to the triggering main commit, and OCI source/revision metadata. The smoke-test container uses loopback port 3000, 128 MiB memory and memory-swap limits, 0.2 CPU and 128 PIDs; capabilities are dropped and the filesystem is read-only. The test verifies HTTP health/readiness and release identity, then stops the container and checks exit status and shutdown logs. Publishing uses the source SHA tag; `docker image inspect` extracts the repository digest and a SHA-256 format check guards the job output. The promotion job uses a ten-minute timeout and `go install` for pinned Kustomize.

The promotion branch is named from the release commit. Existing remote branches are fetched and the intended manifest compared before an existing open PR is accepted. If main has advanced, promotion stops rather than overwriting a newer release. This is a conservative check: unrelated main commits can also stop promotion. The branch comparison covers the promotion manifest, not every possible changed file; concurrency/race and closed-PR edge cases were not exhaustively tested.

## Manifest workflow (`.github/workflows/validate-manifests.yml`)

All PRs to main are checked; main pushes affecting deployment/Argo configuration or the workflow also trigger validation. Full Git history supports release ordering checks on automated promotion branches. Kustomize renders production manifests, Kubeconform v0.7.0 validates Kubernetes v1.30.14 schemas including the bootstrap Namespace, registry inspection checks the immutable image reference, and Trivy checks rendered configuration for HIGH/CRITICAL misconfigurations. Argo CD custom resources are not covered by the native Kubernetes schema gate; their server-side dry runs passed. Bootstrap namespace is schema-validated separately, not included in the rendered workload scan.


![Independent Kubernetes manifest validation](../screenshots/e2e-07-kubernetes-manifest-validation.png)

*Independent Kubernetes manifest validation.*

![Positive release-ordering check on the automated promotion PR](../screenshots/e2e-11-release-ordering-validation.png)

*Positive release-ordering check on the automated promotion PR.*

## Administrator bootstrap (one-time)

From the approved repository on the control-plane host:

```bash
git clone --branch main --single-branch https://github.com/Mashhood03344/nodejs-demo-app.git
cd nodejs-demo-app
kubectl get nodes -L node-role.kubernetes.io/worker
kubectl top nodes
kubectl get applications,appprojects -n argocd
kubectl apply --dry-run=server -f deploy/bootstrap/namespace.yaml
kubectl apply --dry-run=server -f argocd/appproject.yaml
kubectl apply --dry-run=server -f argocd/application.yaml
kubectl apply -f deploy/bootstrap/namespace.yaml
kubectl apply -f argocd/appproject.yaml
kubectl apply -f argocd/application.yaml
kubectl get application nodejs-demo-app -n argocd -w
```

Verify expected node label, resource capacity, absence of naming conflicts and approved Git revision before applying. The three resources are administrator-owned; Argo CD manages the five workload resource kinds from the production overlay. No manual workload apply or restart is part of normal delivery.

## Release procedure

```bash
git switch main
git pull --ff-only origin main
git switch -c feature/application-change
# Modify application and corresponding tests.
git add src/app.js tests/app.test.js
git diff --cached --check
git commit -m "feat: update application"
git push -u origin feature/application-change
```

Open PR; wait for required checks; merge. Inspect release pipeline, registry digest and bot-created promotion PR; approve workflow execution, verify only the intended deployment configuration changed, confirm release ordering, merge. Observe Argo CD reconciliation without manual sync. Confirm the desired digest in the Deployment before waiting for rollout; an already healthy old Deployment can otherwise produce a misleading successful rollout status.

```bash
kubectl get application nodejs-demo-app -n argocd
kubectl get deployment nodejs-demo-app -n nodejs-demo-app -o jsonpath='{.spec.template.spec.containers[0].image}'
kubectl rollout status deployment/nodejs-demo-app -n nodejs-demo-app --timeout=180s
kubectl get pods -n nodejs-demo-app -o wide
```

### Reconciliation evidence

![Terminal evidence of Argo CD synchronization, managed resources and deployment history](../screenshots/e2e-15-argocd-deployment-success.png)

*Terminal evidence of Argo CD synchronization, managed resources and deployment history.*

![Automatic reconciliation transitions after restoration](../screenshots/e2e-26-argocd-automatic-reconciliation.png)

*Automatic reconciliation transitions after restoration.*

## Browser verification via PuTTY

On administration host:

```bash
kubectl port-forward -n nodejs-demo-app svc/nodejs-demo-app 8085:80 --address 127.0.0.1
```

In a working PuTTY session configure Connection → SSH → Tunnels, local source `8085`, destination `127.0.0.1:8085`, other-host connections disabled. Open `http://127.0.0.1:8085/`, `/health`, `/ready`, `/api/info`. Restart the Kubernetes port-forward if the backend pod is replaced. Keep the SSH tunnel open.

Optional Argo CD UI: forward `svc/argocd-server` port 443 to remote loopback 8443 and configure a second PuTTY local forwarding `8443` → `127.0.0.1:8443`. Try HTTPS; confirm effective server TLS configuration if necessary. Use existing authorized credentials. The server-side HTTPS test returned HTTP 200 with the Argo CD HTML. SSH transport errors persisted across two clients and alternative cipher/port tests; root cause remains unresolved. The final evidence uses CLI Application status, resources and automated history instead of a UI capture. Do not modify global Argo settings to obtain a screenshot.

## Troubleshooting order

Compare remote main and its production digest with Argo CD observed revision, last successful operation and Deployment image. Inspect conditions and controller/repo-server logs if they differ. A healthy/synced application can correctly represent a rollback if restoration has not been merged. Avoid manual refresh or synchronization until the discrepancy is understood.
