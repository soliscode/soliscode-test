# Issue triage

## Issue lifecycle

```mermaid
stateDiagram-v2
    [*] --> Planned
    Planned --> InProgress: work starts on a branch
    InProgress --> Blocked: waits for another task
    Blocked --> InProgress: the other task is done
    Planned --> Closed: duplicate or will not do
    InProgress --> Closed: the squash commit reaches main
    Closed --> [*]
```

## Labels

Each open issue has one `workflow::` label, which says its state:

| Label | Meaning |
|---|---|
| `workflow::planned` | Filed, and not started |
| `workflow::in-progress` | Being worked on, on its branch |
| `workflow::blocked` | Waiting for another task, which the issue names (`**Blocked by:** #M`) |

A closed issue is done. The project's other labels are listed in its project file, `.claude/soliscode-project.md`, under "Labels":

| Label | Meaning |
|---|---|
| `area::build` | The build and its gates |
| `area::ai-dev` | The agent instructions, skills and reviewers |
| `bug` | A fault in the library |
| `fix` | A bug |
| `quality` | Quality work that is not a fault in the library, such as missing tests |

The project has no modules or features of its own, so it uses no `module::` or feature labels. On GitHub each label is the repository's own; there are no group labels. Don't put any other label on an issue here: not GitHub's defaults besides `bug` (`enhancement`, `question` and the others), nor `gitlab-placeholder`, which kept the migrated issues' numbers in line with GitLab's. Don't create, rename or delete a label without the maintainer's ask.

## Triage steps

1. Reproduce the problem, or check that it is a clear request.
2. Look for a duplicate. Close the new issue with a link to the old one if there is one.
3. Add `workflow::planned` and the labels that fit from the project file. Title it `T-NNNN: <title>`, the issue number padded to four digits, with its acceptance boxes in the description.
4. A question: answer it in the issue, and close it when it is answered.
5. A security problem filed in public: ask the reporter to report it privately, delete the issue at once, and follow [Security response](security.md).

## See also

- [Contribution workflow](../contributing/workflow.md)
- [Security response](security.md)
