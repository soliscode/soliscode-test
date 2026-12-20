# Release process

## Versioning

From 1.0.0, versions follow semantic versioning, `MAJOR.MINOR.PATCH`. `main` is `1.0-SNAPSHOT`: the POM's version is `${revision}`, and a release sets it with `-Drevision`. A release is one past the highest `vMAJOR.MINOR.*` tag of the series in `revision` (`1.0.0`, then `1.0.1`), and is tagged `vMAJOR.MINOR.PATCH`. A change to public API that breaks callers is the maintainer's decision, and moves the series to the next major (`revision` `2.0-SNAPSHOT`); new public API moves it to the next minor (`1.1-SNAPSHOT`). The task that makes such a change moves `revision` where the series in it has a release already, or is too small a step, and says so under `## Unreleased` ([maven-central.md](../../design/reference/maven-central.md), section 1, decision 5). [RELEASES.md](../../../RELEASES.md) holds the version scheme and says what each release changed; [maven-central.md](../../design/reference/maven-central.md), section 4, has the detail.

The `0.1.N` releases, 0.1.1 to 0.1.8, came before: they were tagged, never deployed. The old `org.soliscode:soliscode-test` releases, `1.0.0` to `1.0.14`, are not part of this scheme either: their tags were renamed `old-v1.0.0` to `old-v1.0.14`, so that `v1.0.0` is this library's, and are not counted. Their artifacts on Maven Central, under `org.soliscode`, are untouched.

Each release is deployed to Maven Central, as `com.soliscode:soliscode-test:<version>`, by hand, from the maintainer's Mac. The deploy stops at the Central Portal's validation, and the maintainer publishes it there. A release on Central can never be changed or deleted.

## When to release

A release is made only when the maintainer asks for one, with `/release` in Claude Code (the project's `release` skill, `.claude/skills/release/SKILL.md`), or when a task's acceptance list asks for one. Never just because a task merged. A release covers every task merged since the previous tag; with none, there is nothing to release.

## Release flow

```mermaid
flowchart LR
    A[Clean main] --> B[scripts/verify.sh]
    B --> C[release.sh]
    C --> D[Release commit and tag v1.0.N]
    D --> E[Push main and the tag]
    E --> G[deploy.sh]
    G --> H[Publish in the Central Portal]
    H --> F[publish-javadoc.sh]
```

## Set up once

A maintainer who deploys needs, on their Mac:

- **A Central Portal user token**, for the namespace `com.soliscode`, in a `<server>` with the id `central` in your Maven settings file. The Portal makes the token (your account, then "Generate User Token"); never commit it, print it, or paste it anywhere else.
- **The signing key** in GnuPG, with its public half on a key server, and its key ID in the property `env.GPG_KEY_ID`, set by an active profile in your Maven settings file. The parent's profile `soliscode-publish` signs with `--pinentry-mode loopback`, so `gpg` must sign without a prompt, and a deploy run in the background cannot answer one: before a deploy, sign a test message with the key once, in a terminal, so that the agent holds the passphrase.
- `gh`, logged in, for the Javadoc ([CI and the Javadoc site](ci-cd.md)).

Nothing in this repository, and no script, reads, prints or changes the Maven settings file.

## Checklist

### Prepare

- [ ] You are on `main`, with a clean working copy (`git status --porcelain` prints nothing), and no other build running. Save files an editor changed (`.settings/`, `.classpath`, `.project`, `.factorypath`) as a patch, restore them, and reapply the patch after the release.
- [ ] The git hooks are installed (`git config core.hooksPath` prints `scripts/git-hooks`): the release commit runs the pre-commit hook.
- [ ] `scripts/verify.sh` is green for this tree. `release.sh` refuses a tree without a green record. Check for one with `ls "$(git rev-parse --git-common-dir)/soliscode/verified/$(git rev-parse 'HEAD^{tree}')"`. A task branch's record counts when the squash merge's tree is the branch's; otherwise run `scripts/verify.sh` once on `main`.
- [ ] The release's changes are written as Markdown bullets, without a heading, in a file **outside** the repository. Start from the bullets under `## Unreleased` in `RELEASES.md`, grouped by task, and write "None." if nothing changes for a user.
- [ ] [Upgrading](../../user-guide/upgrading.md) says what a user must do for each breaking change.

### Release

- [ ] Run:

  ```sh
  scripts/release/release.sh --changes <file> --trailer "Co-Authored-By: …"
  ```

  `--trailer` is optional, and may be given more than once. The script takes the series from `revision`, picks the version, builds and installs it from clean, writes its entry in `RELEASES.md` (moving the `## Unreleased` bullets into it), commits `Release 1.0.N`, and makes the annotated tag `v1.0.N`. It counts the tags `origin` has as well as the local ones, and refuses, before it builds anything, when `origin` has a release tag this clone lacks (run `git fetch --tags` then), or this clone has one `origin` lacks (push it if it is a release, or delete it with `git tag -d`). The tag is not signed; the artifacts the deploy uploads are. It pushes nothing. [build-and-test.md](../../design/reference/build-and-test.md#releasesh), "`release.sh`", says what it does at each step, and what it does when a step fails.
- [ ] Push `main` and the tag: `git push origin main` and `git push origin v1.0.N`. The deploy and the Javadoc both need the tag on GitHub. If the push of `main` is refused, `origin` has moved on and the release was made on a stale `main`: stop, and don't deploy or publish until `main` is reconciled and pushed.

### Deploy to Maven Central

- [ ] With the maintainer's go-ahead, and once `gpg` signs without a prompt (["Set up once"](#set-up-once)), run, in the background:

  ```sh
  scripts/release/deploy.sh 1.0.N
  ```

  It refuses unless the tag `v1.0.N` is here and on `origin` at the same commit, and a green record of `scripts/verify.sh` exists for the tree the release was made from. It builds the tag's commit in a temporary worktree, with `-Drevision=1.0.N` and the parent's profile `soliscode-publish`, running the full suite and every gate again, signs the artifacts, and uploads them to the Central Portal. It then checks the bundle it uploaded: the POM, the jar, the sources jar and the Javadoc jar, each with its signature, and nothing else. It stops at the Portal's validation; it publishes nothing. Run no other build, and make no commit, until it ends.
- [ ] Open https://central.sonatype.com/publishing/deployments, and check the deployment `com.soliscode 1.0.N`: the four files, their signatures, and the POM's metadata. Then **Publish** it, or **Drop** it if anything is wrong. Once published, it reaches Maven Central after a while, and can never be changed or deleted.

A failed deploy does not undo the release: the tag stands. If the cause is outside the tagged tree (the network, the Portal, the key, the token), fix it and run the deploy again. If it is in the tree (the POM's metadata, the bundle), the tag cannot change: Drop any deployment, fix it on `main`, and release the next patch; the unpublished version's entry in `RELEASES.md` gets a line saying it was never on Central, and why. The version the user pages name (`README.md`, the user guide's `README.md`, `installation.md` and `upgrading.md`) moves to the new release with it. `scripts/release/deploy.sh --dry-run <next version>`, from a clean branch whose tree has a green record, uploads `HEAD` as the next version for the Portal's validation alone: Drop that deployment, never Publish it. [maven-central.md](../../design/reference/maven-central.md), section 5, has the detail.

### Publish the Javadoc

- [ ] Run, in the background:

  ```sh
  scripts/publish-javadoc.sh 1.0.N
  ```

  It builds the release's Javadoc in a worktree of its tag (`mvn -B -Drevision=1.0.N -DskipTests -Dmaven.test.skip.exec=true package site`), running none of the tests, which the release ran already, stores it on the tag's GitHub release, and starts the Pages workflow, whose one job runs on GitHub's runner and puts the newest stored versions into the site (three, or the root POM's `soliscode.javadoc.site.versions`), refusing a site too large for GitHub Pages. Then it checks the site. Run no other build, and make no commit, until it ends: the git hooks start Maven. It needs `gh`, logged in, `zip`, `curl` and `python3` ([CI and the Javadoc site](ci-cd.md)). The workflow runs on the repository's default branch as GitHub has it, `main`, and reads `.github/workflows/pages.yml` from there, so push `main` first.
- [ ] Open `https://soliscode.github.io/soliscode-test/1.0.N/` and `https://soliscode.github.io/soliscode-test/latest/`. The script prints the site's address.

A failed publish does not undo the release: the tag and the deployed artifacts stand. Run the script again; it skips a version already stored. `scripts/publish-javadoc.sh --check 1.0.N` prints what the project's settings let it publish, and changes nothing. [CI and the Javadoc site](ci-cd.md) has the detail.

### After the release

- [ ] Check that `## Unreleased` in `RELEASES.md` is empty again, and the new entry is right.
- [ ] Check that `https://repo1.maven.org/maven2/com/soliscode/soliscode-test/1.0.N/` lists the release, once Central has it.
- [ ] Once Central lists it, deploy the website, whose landing page names the newest release in `RELEASES.md`: in `site/`, `npm ci && npm run deploy`, then open <https://soliscode.com/test/> and check the version it shows. Not before Central has it, or the site advertises a version Maven cannot download. [`site/README.md`](../../../site/README.md), "When to deploy", has the detail.
- [ ] Tell the libraries that test with SolisCode Test, soliscode-common and soliscode-quant, that the release is out.

## No release branches, and no rollback

There are no release branches and no back-ported fixes. A fault in a release is fixed on `main`, and ships in the next release. A release is never withdrawn: its tag stays, and Maven Central keeps what was published. The artifacts are signed with the maintainer's GPG key; there is no SBOM or provenance step.

## See also

- [CI and the Javadoc site](ci-cd.md)
- [RELEASES.md](../../../RELEASES.md)
- [maven-central.md](../../design/reference/maven-central.md), the design of the deploy
- [Moving to a new release](https://github.com/soliscode/soliscode-parent/blob/v1.1.0/docs/guide/05-new-release.md), in the parent's guide, for moving `<parent>`
