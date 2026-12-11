# Architecture and design decisions

## Responsibilities and trust boundaries

| Component | Responsibility |
|---|---|
| Developer | Feature branch, reviewed application and configuration changes |
| GitHub ruleset | Required PR checks, up-to-date branch and protected main |
| Application CI | Dependency validation, build, test, scan, publish and promotion proposal |
| Manifest CI | Render, schema/security validation, registry reference and release ordering checks |
| Docker Hub | Retain SHA-tagged release images and serve immutable digests |
| Git | Approved desired state, audit trail and rollback history |
| Argo CD repo server | Retrieve and render Kustomize configuration |
| Argo CD controller | Compare desired/live state, apply permitted resources and assess health |
| Kubernetes | Admission, scheduling, Deployment/ReplicaSet lifecycle, probes and quotas |
| Containerd / Calico | Container execution / pod networking and policy enforcement |

## Infrastructure selection

An existing kubeadm cluster provides a Ready control-plane and a Ready worker, both Kubernetes v1.30.14 on Ubuntu 24.04.3 with containerd 2.2.1. No Docker daemon was installed on either node; builds run on GitHub-hosted Ubuntu runners. The production overlay selects `node-role.kubernetes.io/worker: worker1`. Existing cluster taints and unrelated workloads were left unchanged. Before deployment, worker CPU and memory usage were 18% and 79%; after deployment they were 17% and 79%. These are snapshots, not capacity or performance guarantees.

## Configuration composition

`deploy/base/kustomization.yaml` includes Deployment, Service and ServiceAccount. The production overlay sets the namespace, adds ResourceQuota and default-deny NetworkPolicy, replaces the defensive image placeholder with a registry digest and adds a JSON Patch node selector. The namespace is intentionally excluded from the overlay and bootstrapped separately. The Service exposes ClusterIP port 80, mapped to named port `http` (3000).

## Release governance

The application workflow validates every PR to main. Relevant application/dependency/Docker/workflow changes merged into main trigger a release; deployment-only merges trigger manifest validation instead. This prevents a promotion PR from recursively producing another release. CI publishes the tested local image under the release source commit SHA and passes its registry digest to the promotion job. The job verifies registry availability and uses native Kustomize editing, then creates a dedicated `automation/image-promotion-<source-sha>` branch and PR. Maintainer approval and required checks precede merge. The Application tracks main, not feature branches.

The promotion job refuses to overwrite a different existing manifest on an automation branch and reuses an existing matching branch/open PR. It also refuses promotion when main advances during release creation. The independent manifest workflow checks automated branch names, ancestry and the most recent first-parent release-triggering commit. This is conservative freshness protection, not a proof of artifact provenance. Deliberate rollback branches are not subject to the automated branch-prefix ordering gate.

The [rolling update capture (optional)](../screenshots/e2e-14-kubernetes-rolling-update.png) records the workload transition if captured; the deployment history and final workload state provide the primary evidence.

## Bootstrap and reconciliation

An administrator applies the approved Namespace, AppProject and Application from Git, in that order. The AppProject restricts source repository, local cluster, destination namespace and allowed namespaced kinds. It permits no cluster-scoped kinds. The Application uses automated synchronization, pruning, self-healing, `allowEmpty: false`, `PruneLast=true` and five retries with exponential backoff (5 seconds, factor 2, cap 3 minutes). The controller can poll Git without a public webhook. Workloads are not manually applied. The existing Argo CD controller's underlying Kubernetes RBAC is separate from AppProject restrictions.

## Workload design

One replica; revision history limit 3; progress deadline 180s; minimum readiness duration 10s; RollingUpdate with maxSurge 1 and maxUnavailable 0; termination grace 30s. Startup probe `/health` every 2s, threshold 15; readiness `/ready` every 5s, threshold 2; liveness `/health` every 10s, threshold 3; all use 2s timeouts. Node.js handles SIGTERM/SIGINT, stops reporting readiness and closes the HTTP server with a bounded shutdown fallback. This strategy is intended to retain an available replica during rollout if capacity allows; zero downtime is not independently proven.

### Resource and health boundaries

The Deployment requests 50m CPU, 64Mi memory and 32Mi ephemeral storage, with limits of 200m, 128Mi and 128Mi respectively. ResourceQuota allows four pods and two Services with aggregate requests of 200m CPU, 256Mi memory and 128Mi storage and aggregate limits of 800m CPU, 512Mi memory and 512Mi storage. The workload is Burstable rather than Guaranteed. Quota is a namespace admission budget, not a reservation of node capacity. The default-deny NetworkPolicy applies both ingress and egress; node-originated health probes and administrative forwarding are distinct from normal pod traffic.

## Access model and tradeoffs

The application has no public ingress. Administrative demonstration uses a loopback-bound Kubernetes port-forward through an authenticated PuTTY SSH local tunnel. This reaches a selected backend pod rather than independently testing normal ClusterIP traffic. The tunnel may need a new Kubernetes port-forward when that pod is replaced. No additional public firewall ports are required.

A shared single worker, single replica, manual promotion approval and public registry image are deliberate scope choices. Future work could include redundant workers/replicas, authorized ingress and TLS, workload identity, signed provenance/SBOM, monitoring/SLOs and dedicated GitHub App automation. None is claimed as implemented here.
