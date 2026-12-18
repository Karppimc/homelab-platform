# 0050. The documentation is a MkDocs site on GitHub Pages

- Status: Accepted
- Date: 2026-12-18

## Context

The platform's documentation was spread over four repositories, a long CLAUDE.md and the README. A new engineer, a new team or a reader of the portfolio needs one entry point. The documentation should stay as Markdown in Git, reviewed in pull requests like the code, and its sources should later feed a developer portal (Backstage TechDocs, roadmap phase 7), which is built on MkDocs.

While planning (2026-12-18) it turned out that Material for MkDocs is in maintenance mode and reaches end of life on 2027-05-05, that its authors call MkDocs 1.x unmaintained, and that their successor, Zensical (beta, 0.1.x), reads the same `mkdocs.yml`.

## Options considered

- **A wiki** (GitHub wiki or similar): quick to write, but outside pull requests and checks, and it drifts from the code.
- **A site served from the cluster**: shows the platform hosting its own docs, but the cluster is not reachable from the internet, so readers outside the home network could not see it, and it costs memory.
- **Material for MkDocs on GitHub Pages**, limited to features Zensical also reads: a stable release today, built with `--strict` in CI and published from `main`; moving to Zensical later is a change of the build command. Chosen by the owner.
- **Zensical right away**: no later migration, but beta software on a public site.

## Decision

The documentation is a MkDocs site (`mkdocs.yml`, `docs/`) built with Material for MkDocs 9.8.3 and published to GitHub Pages from `main`; it uses only plain Markdown and features that Zensical also supports.

## Consequences

- One public entry point, reviewed and built in every pull request (`docs` job in `validate`); broken links fail the build.
- The same sources can later feed Backstage TechDocs.
- A migration is due: switch to Zensical (or a maintained MkDocs) before Material's end of life on 2027-05-05; **revisit by April 2027**.
- `requirements.txt` pins the direct dependencies only; their own dependencies follow pip's resolution.

## Sources

- [#134](https://github.com/Karppimc/homelab-platform/issues/134)
- Material for MkDocs release notes (9.8.x: end of life 2027-05-05) and the Zensical migration guide ("Zensical reads the existing `mkdocs.yml`"), checked 2026-12-18
- The owner's choice on 2026-12-18: Material now, Zensical later
