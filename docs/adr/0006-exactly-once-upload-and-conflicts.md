# 0006 – Exactly-once upload with a Firestore transaction (conflict strategy)

- **Status:** Accepted
- **Part:** 4 · PR #4 (uploader, week id), PR #5 (`lastMatchId`)
- **Requirement:** #3 – "explain your conflict strategy"; #2 – global and weekly leaderboards

## Context

Uploads happen over unreliable networks, from several devices. Three conflicts can happen:

1. **A retried upload.** The score reached Firestore, but the connection dropped before the "OK"
   came back. The row is still queued, so the next sync sends it **again**. It must not be added
   twice.
2. **Best weekly score.** A player plays several games in a week; the weekly board shows the
   **best** one. A lower score uploaded later must not replace a higher one, and a Sunday-night
   game synced on Monday belongs to **Sunday's** week.
3. **The same challenge attempted twice** – Part 5's (first completed attempt counts); mentioned
   here for completeness.

## Decision

### Firestore data

```
scores/{matchId}                             { uid, score, mode, weekId, createdAt }   ← "already counted" marker
leaderboards/global/entries/{uid}            { nickname, totalScore, gamesPlayed, lastMatchId, updatedAt }
leaderboards/weekly_{yyyy-Www}/entries/{uid} { nickname, bestScore, lastMatchId, updatedAt }
```

### `lib/features/sync/score_uploader.dart`

- `ScoreUploader` – interface: `Future<UploadOutcome> upload(PendingScore)`; throws on failure.
- `UploadOutcome` – `counted` (added now) or `alreadyCounted` (it was a retry; nothing changed).
- `FirestoreScoreUploader.upload(score)` runs **one transaction**:
  1. **Reads** (a transaction must read before it writes): the marker `scores/{matchId}`,
     the global entry, the weekly entry.
  2. If the marker **exists** → return `alreadyCounted`. Nothing is written.
  3. Otherwise **write all three together**:
     - the marker (`uid, score, mode, weekId, createdAt`);
     - global: `totalScore = old + score`, `gamesPlayed = old + 1`, `nickname`, `lastMatchId`,
       `updatedAt = serverTimestamp` (merge);
     - weekly (`weekly_{weekId}` – the week the match was **played**):
       `bestScore = max(old, score)`, `nickname`, `lastMatchId`, `updatedAt` (merge).

**Why this is exactly-once:** the marker and the totals are committed **atomically** – either
all three writes happen or none. So "points added" ⇔ "marker exists". Any later attempt sees the
marker and adds nothing. The sync service then deletes the local row in both cases (ADR 0005).

**Two devices at the same time:** Firestore transactions are optimistic. If another transaction
changes a document we read before we commit, Firestore **re-runs** ours with fresh data. The
re-run sees the new marker/totals, so totals are never lost or double-counted.

**What if the app crashes mid-upload?** Either the transaction committed (the next sync gets
`alreadyCounted` and deletes the row) or it didn't (the row is still queued and is uploaded
normally). There is no state in between.

**Totals are computed from the read values, not with `FieldValue.increment`.** Inside a
transaction we already read the entry, and the transaction guarantees nobody changed it, so
`old + score` is just as safe. It also lets the rules check the exact new value (ADR 0007) and
works with `fake_cloud_firestore` in tests.

**`lastMatchId`** on both entries tells the security rules which marker this write belongs to
(ADR 0007).

### `lib/features/sync/week_id.dart` – `isoWeekId(date)`

ISO-8601 weeks: start on Monday; week 1 is the week with the year's first **Thursday**.

```dart
final day = DateTime.utc(date.year, date.month, date.day);           // calendar day only
final thursday = day.add(Duration(days: DateTime.thursday - day.weekday));
final week = thursday.difference(DateTime.utc(thursday.year)).inDays ~/ 7 + 1;
return '${thursday.year}-W${week.toString().padLeft(2, '0')}';
```

- The **Thursday** of the week decides the year, which handles the edge cases:
  31 Dec 2026 → `2026-W53`, 1 Jan 2027 → `2026-W53`, 30 Dec 2024 → `2025-W01`,
  3 Jan 2021 → `2020-W53`.
- UTC is used only for the arithmetic, so daylight-saving changes can't shift a day.
- It is computed from the **local** time the match **finished** and saved in the queue, so the
  upload time never changes the week.

### Source of truth

- The **phone** is the source of truth for **its own matches** (SQLite).
- **Firestore** is the source of truth for the **leaderboards**.
- Data only flows phone → cloud, so the cloud never overwrites local data and there are no
  two-way merge conflicts.

## Alternatives considered

- **Last write wins** (just `set` the totals). A retry adds points twice, and two devices
  overwrite each other's totals.
- **Check the marker, then write, without a transaction.** Two retries can both see "no marker"
  and both add points.
- **Recompute totals on the server (Cloud Functions).** Robust, but needs the paid Blaze plan
  and server code; the transaction + rules give the same guarantee on the free plan.
- **Week from the upload time.** A game synced after midnight on Sunday would count for the
  wrong week.

## Consequences

- A score is counted **exactly once**, no matter how many times it is sent or how the app dies.
- The weekly best only goes up, per week of play.
- Each upload is 3 reads + 3 writes (free-plan friendly for a class project).
- Tests: `score_uploader_test.dart`, `week_id_test.dart`, and the end-to-end retry test in
  `sync_service_test.dart` (ADR 0011).
