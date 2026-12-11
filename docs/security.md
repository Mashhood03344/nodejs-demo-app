# Security controls

## Supply chain and CI

Dependencies are locked with `package-lock.json`; `npm ci` provides deterministic installation, `npm test` executes HTTP integration tests and `npm audit --omit=dev --audit-level=high` gates production dependencies. Actions and the Node 24 Alpine base image are pinned to immutable references. Multi-stage builds separate dependency installation from runtime. The runtime contains production dependencies, root-owned application files and executes Node directly as UID/GID 1000. Unneeded npm, corepack and yarn tooling is removed from the runtime filesystem following a Trivy HIGH vulnerability failure involving npm's bundled tar dependency. Deletion in a later image layer does not erase bytes from prior layers. The final scan gate passed; no claim of zero vulnerabilities at every severity is made.

The container job exercises HTTP health/readiness, source-version identity, non-root execution and graceful shutdown before publishing the same built image. Test execution uses a read-only root filesystem, dropped capabilities, no-new-privileges, bounded CPU/memory/PIDs and loopback port binding. Trivy blocks HIGH/CRITICAL findings, including unfixed findings under the configured policy. Dependabot proposes npm, Docker and GitHub Actions updates for review; proposals are not automatically merged.


![Successful Trivy HIGH and CRITICAL vulnerability gate](../screenshots/e2e-06-container-security-scan.png)

*Successful Trivy HIGH and CRITICAL vulnerability gate.*

## Repository and credential controls

Protected main requires PRs and the Application Validation, Build, Verify and Publish and Kubernetes Manifest Validation checks. Up-to-date branches and no bypass are intended ruleset settings; inspect the live ruleset to verify all settings. Zero required human reviewer approvals is a solo-maintainer tradeoff; merging remains a human action. Do not require the promotion job as a PR check because it is release-only.

Repository-wide workflow permissions are read-only; promotion receives job-scoped contents/pull-requests write access via `GITHUB_TOKEN`. Docker Hub credentials are GitHub Actions secrets, used only for main-branch publishing, then logged out. The hosted runner's Docker config warning reflects temporary local credential storage; no token is recorded in documentation. Bot-created PR workflow runs require maintainer approval in the observed repository. The project retains this control rather than introducing a persistent PAT or broadening permissions. No Kubernetes credentials are needed by CI.

## Kubernetes controls

| Control | Configuration / evidence |
|---|---|
| Pod Security Admission | Namespace enforce/audit/warn restricted, pinned v1.30 |
| UID/GID | `runAsNonRoot: true`, UID/GID 1000; runtime `id` and PID 1 confirmed |
| Linux capabilities | Drop ALL; kernel inheritable, permitted, effective, bounding and ambient sets zero |
| Privilege escalation | `allowPrivilegeEscalation: false`; `NoNewPrivs: 1` |
| Seccomp | `RuntimeDefault`; PID 1 `Seccomp: 2` confirms filtering |
| Filesystem | `readOnlyRootFilesystem: true`; `/tmp` write rejected; root mount `ro` |
| Workload identity | Dedicated ServiceAccount, automount disabled at Pod/SA; standard token path absent |
| Image | Digest pinning, IfNotPresent; runtime imageID verified against desired reference |
| Network | Empty ingress/egress allow rules with namespace-wide pod selector |
| Resource isolation | Requests, limits and ResourceQuota including ephemeral storage |
| Deployment scope | Restricted AppProject, no cluster-scoped kinds, explicit namespaced whitelist |

Per-pod requests: 50m CPU, 64Mi memory, 32Mi ephemeral storage. Limits: 200m CPU, 128Mi memory, 128Mi ephemeral storage. Namespace quota: 4 pods, 2 Services, requests 200m/256Mi/128Mi and limits 800m/512Mi/512Mi respectively for CPU/memory/storage. This accommodates the intended rolling update subject to actual node capacity.

## Network and administrative access

Default-deny applies to all pods in the namespace, including diagnostic pods. Same-namespace and cross-namespace pod/Service IP requests timed out; an outbound request to a listening diagnostic pod also timed out. The listener responded from its own pod. These observations are consistent with policy enforcement; a separate unrestricted pod-to-pod positive control was not performed. DNS was not used for denial testing. Administrative port-forwarding and node-originated probes are not evidence of ordinary network access. Temporary diagnostic resources were removed afterward.

SSH key authentication and loopback-bound tunnels permit browser access without public exposure. PuTTY uses the existing private key; `known_hosts` is for server identity verification, not client authentication. Do not publish private keys, secrets, SSH login details, or unnecessary infrastructure addresses.

The Argo CD UI tunnel encountered repeat SSH packet integrity failures despite successful key authentication and a working server-side HTTPS endpoint. No SSH integrity checks were disabled and no public exposure was introduced. This remains an administrative access limitation, not a demonstrated workload failure.

## Residual risks

AppProject policy does not reduce the underlying controller RBAC. There is no independent signed artifact provenance, SBOM attestation, exhaustive admission negative test, penetration test or public TLS endpoint. No claim of complete security or high availability is made. The release-ordering and idempotency controls are not substitutes for authorization or cryptographic artifact verification.
