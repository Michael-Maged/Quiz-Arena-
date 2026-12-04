# 0001 – Record decisions as ADRs

- **Status:** Accepted
- **Part:** 4 (applies to the whole team)

## Context

Part 4 makes decisions that every other part depends on: how the database works, how scores
are uploaded, what the security rules allow. Code shows **what** we did, but not **why**, and
not which options we rejected. In the report and on demo day we have to explain and defend
these decisions ("Why your own queue instead of Firestore's offline cache?", "Why a
transaction?").

## Decision

We write one **Architecture Decision Record** per important decision in `docs/adr/`.

- File name: a 4-digit number + a short title, e.g. `0005-offline-score-queue.md`.
  The number shows the order; it is never reused.
- Each ADR has the same sections:
  - **Context** – the problem and the requirement it comes from;
  - **Decision** – what we chose, with the details and **every file** involved;
  - **Alternatives considered** – what we didn't choose and why;
  - **Consequences** – what this gives us and what it costs.
- `docs/adr/README.md` is the index, plus a table of every Part 4 file and its ADR.
- When a decision changes, we add a **new** ADR and mark the old one `Superseded by 00xx`.
  We don't rewrite history.

## Alternatives considered

- **Only code comments.** They explain a line, not a design choice across many files.
- **One big design document.** Hard to review in a pull request, and it gets out of date as a whole.

## Consequences

- The report sections Part 4 owns (database design, conflict strategy, encryption) can be
  written straight from ADRs 0002, 0003, 0005, 0006 and 0007.
- New team members (and graders) can read why something is the way it is before changing it.
- Writing an ADR is a small extra step for every big change.
