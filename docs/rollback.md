# Git-based rollback and restoration

## Release inventory

| Artifact | Source revision | SHA-256 registry digest |
|---|---|---|
| Baseline | `bea22b18b932bb3f614e9f04179c58ad77c5fa21` | `afb378493437167e0454fd3f2314c3f4df911ebe2102ec1306cfa1a273dd4a56` |
| Release 2.0 | `cec090393c9aa90a1c56a5712b8c6decf3e7b007` | `d0575e95aba84993bfcb07959755094054b3372787c257def389b5d5a2a593ea` |

## Procedure

Rollback changes the desired image digest in Git, not application source code and not the live Deployment. Retain the previous artifact in Docker Hub. Create `fix/rollback-application-release` from current main; edit only `deploy/overlays/production/kustomization.yaml` to select the baseline digest; stage explicitly, inspect diff, commit, push, open PR and merge after required checks. A deployment-only main merge should not trigger a new release build. Argo CD applies the approved artifact automatically. The manual branch naming intentionally permits reviewed rollback outside the automated freshness gate.

Observe Argo CD, confirm the Deployment has the requested digest, wait for rollout, compare runtime imageID and verify homepage, health, readiness and `/api/info`. Reestablish the administrative port-forward if needed. Do not use `kubectl rollout undo` or Argo CD's direct rollback as the regular GitOps workflow: live state would diverge from Git.

## Observed rollback

PR #10 merged as `27d226564d7c93b077547d836bb74730b0886085`. Argo CD history recorded automated synchronization at 00:21:35 UTC on December 11, 2026; the operation succeeded at 00:21:37 UTC. Health returned to Healthy. The running Deployment had baseline digest and `/api/info` returned baseline source SHA. The application remained available at the post-rollback check with one ready replica and zero restarts.

![Rollback PR](../screenshots/e2e-20-rollback-pr.png)

![Original application restored](../screenshots/e2e-21-rollback-application.png)

![Rollback release identity](../screenshots/e2e-22-rollback-version.png)

## Restoration

Create `fix/restore-latest-application-release` from main. Restore the Release 2.0 digest in the same Kustomization, commit and submit a protected PR. After merge, compare remote Git revision with Argo CD and the running digest. A diagnostic investigation initially found Git still at the rollback revision because the restoration PR had not been merged; the controller was correctly synchronized and periodic reconciliation was active. No cache invalidation or server configuration change was needed. After the merge, the observed Application transitioned OutOfSync → Synced/Progressing → Synced/Healthy.

![Restoration PR](../screenshots/e2e-23-release-restoration-pr.png)

![Restored release](../screenshots/e2e-24-restored-latest-release.png)

![Final platform state](../screenshots/e2e-25-final-platform-state.png)

Final acceptance requires Release 2.0 homepage, source SHA `cec0903…`, desired and runtime digest `d0575e95…`, matching observed Git revision, healthy/ready HTTP responses and Argo CD Synced/Healthy. The final watch screenshot proves reconciliation and health, but does not by itself identify the restored artifact; use the final terminal/browser evidence to establish that identity.
