# 0052. Ansible collections are installed from GitHub pinned by commit, not from Galaxy

- Status: Accepted
- Date: 2026-12-29

## Context

The playbooks need two collections, `kubernetes.core` and `community.crypto`, and `ansible/requirements.yml` installed them from Ansible Galaxy. Galaxy was breached on 2026-12-07 through its import worker, and it has been offline since 2026-12-26 (StepSecurity and Lava Security, reported by The Hacker News on 2026-12-29). The investigators advise not to fetch from Galaxy again until any affected versions are published, and to check installed collections against their git tags. The outage also failed every `ansible` CI job on PR #160 with HTTP 503 (#161).

A Galaxy version can be replaced under the same number: the reports list sixteen same-version replacements in December, nine of them not recovered. On 2026-12-29 both collections on the workstation matched their release tags file for file, apart from build-time files. The playbooks use the copies bundled in the pipx `ansible` package from PyPI; only `make lint-ansible` and CI install from `requirements.yml`.

## Options considered

- **Stay on Galaxy and cache the collections in CI** (#161). This keeps version pins and the shortest `requirements.yml`, but it trusts a registry that was just breached. A version pin cannot detect a same-version replacement, and a cache miss still needs Galaxy. Not chosen.
- **Install from each collection's GitHub repository, pinned by the commit of the release tag** (`type: git`). The pin is content-addressed, so nothing can replace it unnoticed. GitHub already holds the repo, CI and the pinned actions, so Galaxy drops out of the trust chain without adding anything new. Chosen.
- **Vendor the collections into this repository.** This needs no network at install time, but it adds about a thousand third-party files to a public repo, every bump is a hand copy that is hard to review, and the code still has to come from somewhere trusted first. Not chosen.

## Decision

`ansible/requirements.yml` installs every collection with `type: git` from `https://github.com/ansible-collections/<name>.git`, with `version` set to the full commit of the release tag and the tag in a comment. Nothing in the repo contacts Galaxy.

## Consequences

- A Galaxy outage or compromise no longer touches CI or the workstation. #160 can pass without Galaxy, and the cache in #161 becomes an optional speed-up.
- A bump takes one extra step: `git ls-remote --tags` for the tag, then its commit (the `^{}` line for an annotated tag).
- The trust moves to the maintainers' GitHub repositories. A commit pin protects against a replaced tag but not against a malicious release. Release notes still need reading before a bump.
- A git install builds the collection from its source tree, so `MANIFEST.json` and `FILES.json` differ from a Galaxy tarball. A checksum comparison against a Galaxy copy shows those two files and nothing else.
- Playbooks still use the copies in the pipx `ansible` package from PyPI. A bump in `requirements.yml` alone changes only lint, so the pipx package must carry the same version, or the playbooks must get the collection from this file too.
- Revisit when Galaxy publishes the investigation's results and signed collections (`ansible-galaxy collection verify` with signatures) are something we would use, or if a collection we need is not on GitHub.

## Sources

- Issue [#162](https://github.com/Karppimc/homelab-platform/issues/162); parent issue [#161](https://github.com/Karppimc/homelab-platform/issues/161)
- The Hacker News, "Hackers Breached Ansible Galaxy and Planted Code Targeting Users' GitHub OAuth Tokens", 2026-12-29: <https://thehackernews.com/2026/12/hackers-breached-ansible-galaxy-and.html>
- The failing CI runs on [#160](https://github.com/Karppimc/homelab-platform/pull/160) (Galaxy HTTP 503)
