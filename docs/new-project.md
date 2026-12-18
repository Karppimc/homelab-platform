# New project

From nothing to a service running on the platform, a release, a rollback and finally its removal. Every step below was run once on the real platform with a throwaway service, [Karppimc/onboarding-test](https://github.com/Karppimc/onboarding-test) (December 2026); the timings are from that run.

## 1. Create the service from the template

```bash
gh repo create <owner>/<name> --template Karppimc/service-template --public
```

The template brings a small Go service, a Dockerfile, CI (tests, image build with a Trivy scan, a check of the values against the platform) and `deploy/values.yaml`.

!!! warning "Protect the new repository"
    A repository created from a template has no branch protection and merges with merge commits. Onboard it to the golden path first: `/golden-path:init-repo-claude` (CODEOWNERS, the plugin, labels and the `main` ruleset with squash merges).

## 2. Name it

In `deploy/values.yaml`, set `name`, `image.repository` (`ghcr.io/<owner>/<name>`, lowercase) and `env.SERVICE_NAME`. Write your routes in `main.go`, and keep `/healthz`, `/readyz` and `/metrics`: the platform's probes and Prometheus use them.

If the template has changed since your repository was created, take its fixes yourself in a pull request: a repository made from a template does not follow it. The onboarding test had to take the template's Go update this way.

## 3. Build the first image

Merge to `main` through a pull request. CI pushes `ghcr.io/<owner>/<name>:<commit SHA>` and never overwrites a tag.

Then make the package public, once: the repository's **Packages** → the package → **Package settings** → **Change visibility** → **Public**. The cluster pulls images without a secret. This step has no API; do it in the web UI.

Check that it worked: an anonymous pull of the manifest must return 200.

```bash
T=$(curl -s "https://ghcr.io/token?scope=repository:<owner>/<name>:pull" | jq -r .token)
curl -s -o /dev/null -w "%{http_code}\n" -H "Authorization: Bearer $T" \
  -H "Accept: application/vnd.oci.image.index.v1+json" \
  https://ghcr.io/v2/<owner>/<name>/manifests/<commit SHA>
```

## 4. Release

In a pull request, set `image.tag` in `deploy/values.yaml` to the full commit SHA of an image CI has pushed. **Merge this before the platform registers the workload** (step 5); otherwise the pods start with the template's placeholder tag and wait in `ImagePullBackOff` until it is merged.

## 5. Register the workload on the platform

One pull request in homelab-platform with two files:

```yaml
# platform/workloads/<name>.yaml
name: <name>
owner: <team>
quota: small                 # small, medium or large (Platform services)
sourceRepos:
  - https://github.com/karppimc/homelab-platform.git   # the service chart
  - https://github.com/<owner>/<name>.git             # deploy/values.yaml
```

```yaml
# platform/apps/<name>.yaml (abridged)
spec:
  project: <name>
  sources:
    - repoURL: https://github.com/karppimc/homelab-platform.git
      targetRevision: main
      path: platform/service-chart
      helm:
        releaseName: <name>
        valueFiles:
          - $values/deploy/values.yaml
    - repoURL: https://github.com/<owner>/<name>.git
      targetRevision: main
      ref: values
  destination:
    namespace: <name>
```

Before the pull request, check the values with the platform's own script: `scripts/check-service-chart.sh <path to deploy/values.yaml>`.

After the merge, Argo CD creates the namespace with its quota, limit range, network policies and Argo CD project, then the Deployment, Service and ServiceMonitor. In the test this took about **5 minutes**, most of it Argo CD's 3-minute poll of GitHub (Refresh in the Argo CD UI skips the wait).

## 6. Check that it runs

```bash
kubectl -n <name> get pods                                   # Running, one per worker
kubectl -n <name> port-forward deploy/<name> 18080:8080      # then: curl localhost:18080/
```

The network policies allow only Traefik and Prometheus into the namespace; `port-forward` goes through the kubelet and works for a quick check. In Grafana, the metrics (`up{namespace="<name>"}`) and the logs (`{namespace="<name>"}` in Loki) appear within a minute.

## 7. Release again and roll back

- **Release:** a pull request that changes `image.tag` to the next image's SHA. In the test, the pods ran the new version **31 seconds** after the merge (Argo CD had just polled).
- **Rollback:** revert that pull request (`git revert`; with merge commits `git revert -m 1 <merge>`). The previous image is still in the registry, because CI never deletes tags. In the test the pods were back on the old version about **2.5 minutes** after the merge.

## 8. Remove the service

1. In homelab-platform, a pull request that deletes `platform/apps/<name>.yaml` and `platform/workloads/<name>.yaml`. Argo CD removes the Deployment, Service and ServiceMonitor.
2. The namespace stays on purpose: a renamed or mistyped workload file must never delete a workload and its data ([ADR 0031](adr/0031-a-namespace-baseline-is-the-landing-zone-of-a-workload.md)). Delete it, and the Argo CD project, by hand once you are sure:

    ```bash
    kubectl delete namespace <name>
    kubectl -n argocd delete appproject <name>
    ```

3. Archive the service's repository (`gh repo archive <owner>/<name>`); its pull requests stay readable. Delete its package in GHCR if the images are no longer needed.

## What the test found

The first CI run of the throwaway service failed twice, on problems every new team would have hit: the platform's chart check only accepted a service named `example` ([#148](https://github.com/Karppimc/homelab-platform/issues/148)), and the template's Go version had six HIGH vulnerabilities, so the image scan refused the image ([service-template#3](https://github.com/Karppimc/service-template/issues/3)). Both were fixed before the service went on.
