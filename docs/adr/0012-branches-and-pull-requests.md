# 0012 – One branch and one pull request per feature

- **Status:** Accepted
- **Part:** 4 (the workflow the team can copy)

## Context

Five students push to one repository. Work must be reviewable in small pieces, `main` must
always build, and the history must show who did what and when.

## Decision

- **Shared setup** (packages, Android config, shared models, contracts, fakes, routes, theme,
  `AppDatabase` base) went to `main` first, because every part depends on it.
- Each part has **one part branch**; Part 4's is `p4/database-sync-leaderboards`.
- Each feature gets its **own branch from the part branch** and a **pull request back into it**.
  Nothing is merged locally; the PRs are merged on GitHub after review.
- When the part is complete, **one PR** merges the part branch into `main`.
- To bring `main` into a feature branch we **merge** `main` (we don't rebase), because the part
  branch already contains merged PR commits that must not be rewritten.
- If a feature needs another feature that isn't merged yet, its branch is **stacked** on that
  branch and the PR says "merge #N first".
- Commit messages: a short imperative title ("Encrypt the database and close it in the
  background") and a body that says why.

## Part 4's history

| PR | Branch → base | What |
|----|---------------|------|
| #1 | `p4/database-core` → part branch | `AppDatabase` tests, `tableExists` (ADR 0002) |
| #2 | `p4/encryption` → part branch (stacked on #1) | Encryption (ADR 0003) |
| #3 | `setup/firebase` → `main` | Firebase project (ADR 0004) |
| #4 | `p4/offline-sync` → part branch | Queue, sync, exactly-once upload (ADRs 0005, 0006) |
| #5 | `p4/leaderboard` → part branch | Leaderboards, `firestore.rules` (ADRs 0007, 0008) |
| #6 | `p4/history-stats` → part branch | History & stats, `.firebaserc` (ADR 0009) |
| #7 | `p4/arena-shell` → part branch (stacked on #6) | Arena screen (ADR 0010) |
| #8 | `p4/database-sync-leaderboards` → `main` | All of Part 4 |
| –  | `docs/p4-adr` → `main` | These ADRs |

Every PR was checked with `flutter analyze` (no issues) and `flutter test` (all passing) before
it was opened.

## Alternatives considered

- **Everyone commits to `main`.** Broken builds block all five students.
- **One big PR per part.** Too large to review; one bug blocks everything.
- **Rebase onto `main`.** Cleaner history, but rewrites commits that are already merged and
  confuses open PRs.

## Consequences

- Small PRs, each with a description of what changed and how to test it.
- `main` only receives tested work.
- Stacked PRs must be merged in order.
