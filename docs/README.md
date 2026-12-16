# Quiz Arena – Plans

This folder has one plan per part of the project. Read the **shared setup** first, then the plan for the part you take.

| File | What it is |
|------|-----------|
| [shared-setup.md](shared-setup.md) | What the **whole team** does together before splitting up. |
| [milestone-1.md](milestone-1.md) | Steps left to finish Milestone 1, per part, plus the work that belongs to no part. |
| [report/Quiz-Arena-MS1-Report.docx](report/Quiz-Arena-MS1-Report.docx) | Milestone 1 report (Word): screenshots of every screen, components per layout, Dart layout code. |
| [report/Quiz-Arena-MS1-Report.pdf](report/Quiz-Arena-MS1-Report.pdf) | The same report as PDF, for LMS. |
| [report/Quiz-Arena-MS2-Report.docx](report/Quiz-Arena-MS2-Report.docx) | Milestone 2 report (Word): navigation, Dio client and interceptors, Firebase, SQLite tables and conflict strategy, screenshots, test case scenarios, Dart code. |
| [report/Quiz-Arena-MS2-Report.pdf](report/Quiz-Arena-MS2-Report.pdf) | The same report as PDF, for LMS. |
| [part-4-ms1-report.md](part-4-ms1-report.md) | Part 4's Milestone 1 report section: Arena layouts, components used, screenshots. |
| [part-1-auth-profile-theme-voice.md](part-1-auth-profile-theme-voice.md) | Part 1 – Splash, login, Home, profile, light/dark themes, voice. |
| [part-2-networking-and-questions.md](part-2-networking-and-questions.md) | Part 2 – Dio client, interceptors, Open Trivia DB, question cache, Game Setup. |
| [part-3-game-engine.md](part-3-game-engine.md) | Part 3 – Question screen, timer, scoring, lifelines, pass-and-play, results. |
| [part-4-database-sync-leaderboards.md](part-4-database-sync-leaderboards.md) | Part 4 – SQLite database + encryption, offline queue and sync, leaderboards, history. |
| [adr/0004-part-4-database-sync-leaderboards.md](adr/0004-part-4-database-sync-leaderboards.md) | Part 4 decision record: every decision and every file explained, one section each. |
| [part-5-challenges-packs-notifications.md](part-5-challenges-packs-notifications.md) | Part 5 – Friend challenges, question packs, notifications, auto-test script. |

## How each plan is organised

Every part plan has the same sections, so they are easy to compare:

1. **In one sentence**: what your part is.
2. **What you own**: your screens, folders and files. Only you edit them.
3. **What you give and what you use**: the interfaces (contracts) other parts call, and the ones you call. Until the real version exists, you use the **fake**.
4. **Step-by-step plan**: grouped by topic, with a checkbox for every task.
5. **Data**: your SQLite tables and Firestore documents.
6. **The tricky logic explained**: the rules from the spec, explained with examples.
7. **Tests you write**.
8. **Report sections you write**.
9. **Demo day**: what to show and the questions you will probably be asked.
10. **Done when**: a final checklist.

## Golden rules

- **Only edit your own folders.** Shared files change through a pull request everyone sees.
- **Build against fakes**, never wait for someone else's code.
- **No hard-coded colours, text styles or spacing in widgets**: always use `Theme.of(context)`.
- **Commit small and often**, from the first week. The instructor checks the commit dates.
- **Write your own code and report text.** The spec gives 0 marks for AI-generated code or report content.
- **Understand every line you commit.** On demo day you are asked technical questions about your own part (2.5 of your 5 individual marks).
