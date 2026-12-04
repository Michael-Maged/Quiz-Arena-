# 0007 – Firestore rules that only accept totals backed by a new score marker

- **Status:** Accepted (deployed to `quiz-arena-fdd83`)
- **Part:** 4 · PR #5
- **Requirement:** #2 – online leaderboards must be protected; security

## Context

The Firebase config is public (ADR 0004), so **anyone** could call Firestore with our project
id. Without rules, a player could write `totalScore: 999999` to their entry, or change other
players' entries. The client code in ADR 0006 is correct, but the server can't trust a client.

## Decision

`firestore.rules` (deployed with `firebase deploy --only firestore:rules`, path set in
`firebase.json`). Everything not allowed explicitly is **denied**.

### Helpers

| Function | Meaning |
|----------|---------|
| `signedIn()` | `request.auth != null` |
| `isMember()` | signed in **and not anonymous** (`sign_in_provider != 'anonymous'`). Guests can play but not write to leaderboards. |
| `isSelf(uid)` | a member writing their **own** document |
| `createsMarkerNow()` | the write carries a `lastMatchId`, the marker `scores/{lastMatchId}` did **not** exist before (`!exists`) and **does** exist after this transaction (`existsAfter`) |
| `newMarker()` | the marker's data after the transaction (`getAfter`) |
| `before(field, fallback)` | the old value of a field, or `fallback` if the document is new |
| `validNickname()` | a string of 1–30 characters |

### `scores/{matchId}` – markers

- **read**: only your own (`isSelf(resource.data.uid)`).
- **create**: only for yourself, only the fields `uid, score, mode, weekId, createdAt`, and:
  - `score` is an int between **0 and 30 000** (50 questions × (200 base + 100 time bonus) × 2
    streak);
  - `mode` is `solo` or `daily`;
  - `weekId` matches `[0-9]{4}-W[0-9]{2}`; `createdAt` is a timestamp.
- **update / delete: never.** A marker can't be removed, so a match can never be counted again.

### `leaderboards/global/entries/{uid}`

- **read**: any signed-in user (guests can look).
- **create / update**: only `isSelf(uid)`, only the fields
  `nickname, totalScore, gamesPlayed, lastMatchId, updatedAt`, a valid nickname, and:
  - `createsMarkerNow()` and `newMarker().uid == uid` – the change belongs to a **new** match of
    **this** player, created in the same transaction;
  - `totalScore == before('totalScore', 0) + newMarker().score`;
  - `gamesPlayed == before('gamesPlayed', 0) + 1`;
  - `updatedAt == request.time` (server timestamp).
- **delete: never.**

### `leaderboards/{board}/entries/{uid}` – weekly boards

Same idea, for every board that is not `global`:

- only `nickname, bestScore, lastMatchId, updatedAt`;
- `board == 'weekly_' + newMarker().weekId` – the entry is in the week the match was played;
- `bestScore == max(before('bestScore', -1), newMarker().score)` (written as a `? :`);
- `updatedAt == request.time`.

### Other parts

A comment at the bottom reserves space for Part 1 (players), Part 2 (daily challenge) and
Part 5 (challenges, packs). Each part adds its rules through a pull request that Part 4 reviews.

## Why this works

The client can't invent points: every leaderboard change must point at a marker that is
**created in the same transaction** and has never existed before, and the new totals must equal
the old totals plus **that** marker's score. The marker itself is limited to a realistic score.
Combined with ADR 0006, the server enforces "each match counts exactly once".

## Alternatives considered

- **Simple rules (`request.auth.uid == uid`).** Stops writing to other players, but a player could
  still give themselves any total.
- **Cloud Functions compute the totals.** Strongest, but needs the paid plan.
- **App Check.** Proves the request comes from our app; a good extra layer later, but it doesn't
  check the numbers.

## Consequences

- Wrong or replayed writes are rejected by the server, even from a modified app.
- A player can still submit a **fake but realistic** score (≤ 30 000) for a new match id; fully
  preventing that needs server-side game logic, which is out of scope.
- `FirestoreScoreUploader` must keep writing exactly these fields (adding a field needs a rules
  change).
- The rules compiled with `firebase deploy --dry-run` and are deployed. There are no emulator
  rule tests yet (the emulator needs Java); they would be a good addition.
