# Security response

## Reporting a security problem

Don't describe a security problem in a public issue. Report it privately instead: [Report a vulnerability](https://github.com/soliscode/soliscode-test/security/advisories/new), on the repository's Security tab. Only you and the project's maintainers can see the report.

Say which version you use, what the problem is, and how to reproduce it. If you described it in a public issue by mistake, a maintainer deletes the issue and asks you to report it privately.

The rest of this page is for maintainers.

## Process

```mermaid
flowchart LR
    R[Private report] --> A[Answer the reporter]
    A --> V[Confirm it and judge its severity]
    V --> F[Fix it on a task branch]
    F --> P[Release]
    P --> D[Publish the advisory]
```

1. **Answer** the reporter in the report. Don't discuss the details anywhere public.
2. **Confirm** the problem, and judge its severity, for example with CVSS.
3. **Fix** it as any task, on a branch `T-NNNN-<slug>`. Keep the details out of the commit message and `RELEASES.md` until the release is out.
4. **Release** the fix in the next release ([Release process](release-process.md)). Only the newest release gets fixes.
5. **Disclose:** once the release is out, publish the advisory if the reporter agrees, and credit them if they wish.

A vulnerability in a dependency is found with the parent's [dependency check](https://github.com/soliscode/soliscode-parent/blob/v1.1.0/docs/guide/03-gates/dependency-check.md). A fix to a managed dependency's version is made in the SolisCode parent, and reaches SolisCode Test when `<parent>` moves.

## Who responds

The maintainer, Evan Bergstrom (`evanbergstrom` on GitHub), watches the private reports. Private vulnerability reporting must be on in the repository's Settings > Advanced Security. The project sets no response times.

## See also

- [Issue triage](triage.md)
- [Upgrading](../../user-guide/upgrading.md#version-support)
