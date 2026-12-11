# Verification and evidence

## Test record

| Test | Observed result |
|---|---|
| Application HTTP integration tests, audit | CI passed |
| Container build, endpoint smoke tests, UID, shutdown | CI passed |
| Trivy image scan | HIGH/CRITICAL gate passed after remediation |
| Registry publication | Release artifacts retained and commit-tagged |
| Kustomize / Kubeconform / Trivy config | Validation passed |
| Bot promotion | PR #7 and later PR #9 created by automation and merged |
| Recursive trigger prevention | PR #7 merge `6dae793` changed only production Kustomization; Actions showed manifest-only push validation |
| Bootstrap server-side dry runs | All three accepted |
| Namespace and AppProject | Created with configured restricted policies |
| Initial deployment | Argo CD Synced and Healthy, automatic history entry |
| Pod scheduling | Intended worker, one ready replica, zero restarts |
| Baseline artifact | Desired Deployment and runtime repository digest matched `afb378493437…` |
| Service discovery | ClusterIP port 80, EndpointSlice mapped to pod port 3000 |
| Application HTTP | Homepage returned; health/ready/info HTTP 200, unknown path HTTP 404 |
| Runtime hardening | UID/GID 1000, all capability masks zero, NoNewPrivs 1, Seccomp 2, read-only mount/write rejection, default SA token absent |
| Network isolation | Four pod/Service inbound attempts timed out; external listener responded locally; outbound attempt timed out |
| Diagnostic cleanup | Temporary pod and namespace deleted; application still healthy/synced |
| Release 2.0 | Source PR #8; promotion PR #9; Argo automatic deployment at `a016a52` |
| Git rollback | PR #10, revision `27d2265`; automatic sync, old image and version verified |
| Restoration | User reports restoration merged; watch output confirms OutOfSync → Synced/Progressing → Synced/Healthy; final artifact identity must be checked against final screenshot |

## Baseline and application release evidence

The baseline was recorded before changing application content. Release 2.0 was introduced through application PR #8 and promoted through PR #9. The visible homepage change and source SHA provide application-level evidence in addition to the registry and Kubernetes identity checks.

![Original application homepage](../screenshots/e2e-01-original-application.png)

*Original application homepage.*

![Original source commit returned by the version endpoint](../screenshots/e2e-02-original-release-version.png)

*Original source commit returned by the version endpoint.*

![Initial workload and deployment state](../screenshots/e2e-03-original-deployment.png)

*Initial workload and deployment state.*

![Updated Release 2.0 homepage](../screenshots/e2e-16-updated-application.png)

*Updated Release 2.0 homepage.*

![Updated source commit returned by the version endpoint](../screenshots/e2e-17-updated-release-version.png)

*Updated source commit returned by the version endpoint.*

![Desired and running image identity comparison](../screenshots/e2e-18-deployed-image-verification.png)

*Desired and running image identity comparison.*

![Application health, readiness, version and error response verification](../screenshots/e2e-19-application-endpoint-verification.png)

*Application health, readiness, version and error response verification.*

## Automated history

| Stage | Git revision | Started (UTC) | Initiator |
|---|---|---|---|
| Initial | `6dae793` | 2026-12-10 22:03:05 | Automated |
| Upgrade | `a016a52` | 2026-12-10 23:57:22 | Automated |
| Rollback | `27d2265` | 2026-12-11 00:21:35 | Automated |
| Restoration | See final evidence | See final evidence | Watch shows reconciliation; confirm history |

## Reproducible runtime evidence

```bash
kubectl get deployment,pods -n nodejs-demo-app -o wide
kubectl top pods -n nodejs-demo-app
kubectl get resourcequota -n nodejs-demo-app
kubectl get endpointslices -n nodejs-demo-app -l kubernetes.io/service-name=nodejs-demo-app
POD=$(kubectl get pods -n nodejs-demo-app -l app.kubernetes.io/name=nodejs-demo-app -o jsonpath='{.items[0].metadata.name}')
kubectl get pod "$POD" -n nodejs-demo-app -o jsonpath='{.status.containerStatuses[0].imageID}'
kubectl exec -n nodejs-demo-app "$POD" -- id
kubectl exec -n nodejs-demo-app "$POD" -- cat /proc/1/status | grep -E '^(Uid|Gid|CapInh|CapPrm|CapEff|CapBnd|CapAmb|NoNewPrivs|Seccomp):'
kubectl exec -n nodejs-demo-app "$POD" -- touch /tmp/readonly-verification
kubectl exec -n nodejs-demo-app "$POD" -- sh -c 'test ! -e /var/run/secrets/kubernetes.io/serviceaccount/token'
```

The `touch` command should fail with a read-only filesystem error. Baseline metrics: 2m CPU and 17Mi memory; requests 50m and 64Mi, limits 200m and 128Mi. No load-based rightsizing was attempted. Two initial startup probe connection refusals occurred before the HTTP server listened; the startup probe tolerated them and no restart occurred.

Network tests used two temporary restricted diagnostic pods running the validated Node image, direct IPs and bounded `fetch()` timeouts. Same namespace and external namespace connections to application pod and ClusterIP timed out. A listener in the external namespace responded to its own request, and the application outbound request timed out. An initial shell variable error was corrected by initializing the pod name in the second terminal. No unrestricted cross-pod positive control was performed. Temporary pods and namespace were removed.

## Troubleshooting and engineering decisions

| Issue | Resolution / outcome |
|---|---|
| Incorrect initial default branch | Restored main |
| No local Node runtime/lockfile | Generated lockfile using remote initialization CI; retained lockfile and removed temporary workflow |
| Action runtime warning | Updated/pinned actions |
| HIGH findings from bundled npm tooling | Removed unneeded runtime tooling and re-ran scan |
| Readiness variable typo | Corrected to update `ready` on shutdown |
| Premature merge risk | Added mandatory PR checks |
| Recursive release risk | Path-filtered main pushes; PR checks remain unfiltered |
| Excessive namespace scope | Separated administrator bootstrap and removed cluster resource whitelist |
| Brittle text replacement | Native Kustomize edit |
| Duplicate/stale promotion risk | Branch verification, existing PR detection and release freshness gate |
| Bot workflow approval | Maintainer approval with job-scoped short-lived token; no bypass |
| Initial probe connection refused | Tolerated startup delay; no restart |
| Missing OpenSSH key | Used existing PuTTY key and local SSH forwarding |
| Restoration appeared stuck | Remote main still pointed to rollback; merge missing, not an Argo fault |
| Argo UI inaccessible | Server-side loopback HTTPS returned HTTP 200 and the Argo CD HTML; both PuTTY and OpenSSH encountered SSH packet integrity errors, including with an alternative cipher and ports. The precise transport cause was not established. Terminal/API evidence replaces the UI capture; no server security changes were made. |

## Dependency initialization evidence

![Remote dependency initialization workflow](../screenshots/01-dependency-initialization-success.png)

*Remote dependency initialization workflow.*

![Dependency initialization job details](../screenshots/02-dependency-initialization-job-details.png)

*Dependency initialization job details.*

## Screenshot evidence index

All images belong in the repository `screenshots/` directory. This index follows the agreed final naming sequence; retain only real captured evidence and correct links to actual filenames before submission.

| Screenshot | Evidence |
|---|---|
| [e2e-01-original-application.png](../screenshots/e2e-01-original-application.png) | Original application |
| [e2e-02-original-release-version.png](../screenshots/e2e-02-original-release-version.png) | Original release version |
| [e2e-03-original-deployment.png](../screenshots/e2e-03-original-deployment.png) | Original deployment |
| [e2e-04-application-pr-checks.png](../screenshots/e2e-04-application-pr-checks.png) | Application pr checks |
| [e2e-05-release-pipeline-success.png](../screenshots/e2e-05-release-pipeline-success.png) | Release pipeline success |
| [e2e-06-container-security-scan.png](../screenshots/e2e-06-container-security-scan.png) | Container security scan |
| [e2e-07-kubernetes-manifest-validation.png](../screenshots/e2e-07-kubernetes-manifest-validation.png) | Kubernetes manifest validation |
| [e2e-08-dockerhub-release-artifacts.png](../screenshots/e2e-08-dockerhub-release-artifacts.png) | Dockerhub release artifacts |
| [e2e-09-automated-promotion.png](../screenshots/e2e-09-automated-promotion.png) | Automated promotion |
| [e2e-10-promotion-digest-change.png](../screenshots/e2e-10-promotion-digest-change.png) | Promotion digest change |
| [e2e-11-release-ordering-validation.png](../screenshots/e2e-11-release-ordering-validation.png) | Release ordering validation |
| [e2e-12-promotion-pr-merged.png](../screenshots/e2e-12-promotion-pr-merged.png) | Promotion pr merged |
| [e2e-13-cyclic-trigger-prevention.png](../screenshots/e2e-13-cyclic-trigger-prevention.png) | Cyclic trigger prevention |
| [e2e-14-kubernetes-rolling-update.png](../screenshots/e2e-14-kubernetes-rolling-update.png) | Kubernetes rolling update (optional) |
| [e2e-15-argocd-deployment-success.png](../screenshots/e2e-15-argocd-deployment-success.png) | Argo CD terminal evidence: status, revision, managed resources and automated history |
| [e2e-16-updated-application.png](../screenshots/e2e-16-updated-application.png) | Updated application |
| [e2e-17-updated-release-version.png](../screenshots/e2e-17-updated-release-version.png) | Updated release version |
| [e2e-18-deployed-image-verification.png](../screenshots/e2e-18-deployed-image-verification.png) | Deployed image verification |
| [e2e-19-application-endpoint-verification.png](../screenshots/e2e-19-application-endpoint-verification.png) | Application endpoint verification |
| [e2e-20-rollback-pr.png](../screenshots/e2e-20-rollback-pr.png) | Rollback pr |
| [e2e-21-rollback-application.png](../screenshots/e2e-21-rollback-application.png) | Rollback application |
| [e2e-22-rollback-version.png](../screenshots/e2e-22-rollback-version.png) | Rollback version |
| [e2e-23-release-restoration-pr.png](../screenshots/e2e-23-release-restoration-pr.png) | Release restoration pr |
| [e2e-24-restored-latest-release.png](../screenshots/e2e-24-restored-latest-release.png) | Restored latest release |
| [e2e-25-final-platform-state.png](../screenshots/e2e-25-final-platform-state.png) | Final platform state |
| [e2e-26-argocd-automatic-reconciliation.png](../screenshots/e2e-26-argocd-automatic-reconciliation.png) | Argocd automatic reconciliation |
| [01-dependency-initialization-success.png](../screenshots/01-dependency-initialization-success.png) | Initial lockfile workflow |
| [02-dependency-initialization-job-details.png](../screenshots/02-dependency-initialization-job-details.png) | Initialization job details |

## Verification boundaries

The actual screenshot files are retained by the repository owner; this document indexes the agreed filenames, not a claim that every image was independently inspected. Confirm the final identity screenshot and ruleset before submission. Positive release ordering is supported by successful promotion PR validation; inspect the expanded log for exact requested/latest SHA match. Negative stale-release tests, idempotency edge cases, exhaustive drift/pruning tests, unrestricted cross-pod network positive control, load/HA testing, signed provenance and disaster recovery were not independently exercised. No claim of zero downtime is made. The restore watch shows health and sync, not artifact identity by itself.
