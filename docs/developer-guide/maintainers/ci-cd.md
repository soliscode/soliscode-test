# CI and the Javadoc site

SolisCode Test has **one** workflow, and it builds nothing. The gates and the tests run on the developer's machine, with `scripts/verify.sh`, whose green record a release needs. No pull request or push starts a workflow. The project was on GitLab until #83; its `.gitlab-ci.yml`, the Pages pipeline of #77, was removed then, and the workflow below took its place.

## What takes CI's place

| Check | Where it runs | What it guards |
|---|---|---|
| The pre-commit hook | Your machine, on each commit that changes `src/`, `pom.xml`, `.mvn/` or `.errorprone` | The gates before the tests: the enforcer, the licence check, Checkstyle, ErrorProne and NullAway |
| The pre-push hook | Your machine, on a push to `main` | Refuses a commit whose tree the pre-commit hook did not build (one made with `--no-verify`) |
| `scripts/verify.sh` | Your machine, before a branch is reviewed and before a release | Every gate and every test, from clean, recorded for the tree |
| `release.sh` | The maintainer's machine | Refuses to release a tree without a green record |
| `scripts/release/deploy.sh` | The maintainer's machine | Refuses to deploy a tag without a green record for its tree, and runs the full suite again before the upload ([Release process](release-process.md#deploy-to-maven-central)) |

[build-and-test.md](../../design/reference/build-and-test.md#git-hooks), "Git hooks" and "The record of a green build", has the detail.

## The workflow

| Workflow | Started by | Definition | What it does |
|---|---|---|---|
| Pages | `scripts/publish-javadoc.sh`, through `gh` | `.github/workflows/pages.yml` | Puts the newest stored versions of the Javadoc into the Pages site, and refuses a site too large for it |

```mermaid
flowchart LR
    S[publish-javadoc.sh] --> B[Build the Javadoc from the tag, no tests]
    B --> U[Store javadoc-version.zip on the tag's GitHub release]
    U --> P[Start the workflow with the versions]
    P --> J[pages job: unpack each version]
    J --> W[Site: one folder for each version, and latest]
```

- The script builds the release's site on your Mac, from its tag, with `mvn -B -Drevision=1.0.N -DskipTests -Dmaven.test.skip.exec=true package site`. It runs no test: not the unit tests, and not the tests the site's Surefire report would run again. The release ran them all, and a flaky test must not fail a publish.
- The workflow runs on the repository's default branch, the one GitHub names in its settings (here `main`), and reads `.github/workflows/pages.yml` from there. `scripts/publish-javadoc.sh --check` prints it.
- The workflow has only `on: workflow_dispatch`: it runs only when started (`gh workflow run`). A push, a pull request or a schedule starts none.
- Its input `versions` lists the newest stored versions, separated by spaces: three, unless the root `pom.xml` sets `soliscode.javadoc.site.versions` in its own `<properties>` to another number (this project does not). Older versions stay on their releases; raising the number brings them back at the next publish.
- The `pages` job runs on GitHub's hosted runner, free for a public repository. It downloads each version's `javadoc-<version>.zip` from its release, and runs `scripts/pages-site.sh`, which comes from the SolisCode templates with the workflow: commit the two together. The script unzips each version into `public/<version>/`, writes `public/index.html`, which lists the versions, and fills `latest/` with small pages that send the reader on to the newest version's same page, without copying it.
- Then the job measures the site. GitHub refuses a Pages site over 1 GB; the job refuses one over 10^9 bytes first, so nothing is deployed and the previous site stays. It warns above 80%. `scripts/publish-javadoc.sh` prints the job's lines, the site's size among them, and when the job refuses, what to change: a smaller `soliscode.javadoc.site.versions`, or more left out of the Javadoc, which shrinks the site from the next release on, since a stored version is never rebuilt.
- The workflow's concurrency group, `pages`, keeps two deployments from running at once. The script refuses to start one while another run is queued or in progress.
- A deployment replaces the whole site, so each one holds every version it lists.
- The script builds the release in a worktree of its tag, so the working copy is not touched. Run no other build, and make no commit, until it ends: the git hooks start Maven.
- Publish from one place at a time. Two publishers at once could deploy an older list of versions after a newer one. The script's last check finds that and fails; run it again, and it redeploys the newest stored versions.

## The site

| Address | What |
|---|---|
| `https://soliscode.github.io/soliscode-test/` | The list of versions |
| `https://soliscode.github.io/soliscode-test/<version>/` | One release's Javadoc, from 1.0.0 on, for each of the newest releases the site keeps. The versions published to GitLab Pages, 0.1.6 to 0.1.8, were not carried over |
| `https://soliscode.github.io/soliscode-test/latest/` | The newest release's Javadoc: `latest/` itself, and every page under it, such as `latest/allclasses-index.html`, sends you on to the newest release's same page. Links into the Javadoc from the docs go through it, so they don't go stale. Bookmark `latest/`, not the address it sends you to |

What the site leaves out, such as generated packages and test-support or benchmark modules, is set in the root `pom.xml` with the parent's `soliscode.javadoc.site.excludePackageNames` and `soliscode.javadoc.site.skippedModules` (from soliscode-parent 0.1.17). This project sets neither: it has one module and no generated packages. The Javadoc gate still checks every package.

Each release's Javadoc is stored once, as the asset `javadoc-<version>.zip` of the GitHub release of its tag. To replace a stored version, delete that asset first, then run the script again.

## Set up once

A maintainer does this once, a settings change the project's owner approves:

- **Pages, with GitHub Actions as its source**: in the repository's Settings > Pages, Source: GitHub Actions, or `gh api -X PUT repos/soliscode/soliscode-test/pages -f build_type=workflow` (`-X POST` where Pages is not set up yet). The site's address is then `https://soliscode.github.io/soliscode-test`. Until #83, Pages served the old 1.0.x Maven site from the `gh-pages` branch; the script refuses Pages built from a branch, and a repository that is not public. SolisCode Test is public, so that everyone can read the Javadoc (the owner's decision on #77).

Nothing else: no runner, no token. `scripts/publish-javadoc.sh --check <version>` prints the repository's settings, and what they let it publish, and changes nothing.

## Secrets

The workflow needs none: its job reads the releases with its own `GITHUB_TOKEN`, and `publish-javadoc.sh` uses your own `gh` login. No secret is stored in the repository.

The deploy to Maven Central uses two secrets of the maintainer's, both on their own Mac, outside the repository: the Central Portal user token, in a `<server>` with the id `central` in the Maven settings file, and the GPG signing key, named by the property `env.GPG_KEY_ID` ([Release process](release-process.md#set-up-once)). Never print, commit or share either; no script reads the Maven settings file.

## Changing the workflow

`.github/workflows/pages.yml`, `scripts/pages-site.sh` and `scripts/publish-javadoc.sh` come from the SolisCode templates, unchanged, at the revision in `docs/.doc-templates-version`. Each action in the workflow is pinned by its commit, and the runner image by its name; both change in the parent with the parent's versions. A broken file fails every run the script starts, so a change is tried with a publish.

## Dependency updates

No bot opens update requests. Versions of plugins and managed libraries come from the SolisCode parent, and change when `<parent>` moves to a new release ([Moving to a new release](https://github.com/soliscode/soliscode-parent/blob/v1.1.0/docs/guide/05-new-release.md); in this project the parent's release is in five places, which [`CLAUDE.md`](../../../CLAUDE.md), "Moving the pin", lists). The vulnerability check runs on request: `mvn -B -P dependency-check -DskipTests verify`, with an NVD API key in `NVD_API_KEY` ([the parent's dependency check](https://github.com/soliscode/soliscode-parent/blob/v1.1.0/docs/guide/03-gates/dependency-check.md)). It has not been run here yet.

## See also

- [Release process](release-process.md)
- [Running tests](../getting-started/running-tests.md)
- [build-and-test.md](../../design/reference/build-and-test.md#the-published-javadoc), "The published Javadoc"
