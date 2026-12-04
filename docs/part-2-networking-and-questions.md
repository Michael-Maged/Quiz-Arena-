# Part 2 – Networking and Question Supply

## In one sentence

You build **everything that talks to the Open Trivia Database**: one configured Dio client,
its interceptors, the question models, the offline question cache, and the **Game Setup** screen.

---

## 1. What you own

**Screen**
| Screen | What is on it |
|--------|---------------|
| Game Setup | Category list (from the API, or the cache when offline), difficulty (any / easy / medium / hard), number of questions (5–50), and for pass-and-play 2–4 player name fields. "Start" button. Mic button for voice commands. |

**Folders**
```
lib/core/config/        app_config.dart (dev / prod)
lib/core/network/       dio_client.dart, api_exception.dart
lib/core/network/interceptors/
                        logging_interceptor.dart, token_interceptor.dart,
                        retry_interceptor.dart, error_mapping_interceptor.dart
lib/features/setup/     views/, view_models/, repositories/trivia_repository_impl.dart,
                        data_sources/opentdb_api.dart, data_sources/question_cache.dart,
                        models/ (API DTOs + decoding)
lib/features/setup/setup_providers.dart
```

---

## 2. What you give and what you use

**You give**: `TriviaRepository` (`getCategories()`, `getQuestions(...)`). Parts 1, 3 and 5 use it.
In the shared setup you write the interface and `FakeTriviaRepository`.

**You use**: `AppDatabase` (Part 4), to register your two tables. Until the real one exists, test your cache with an in-memory database (`sqflite_common_ffi`).

---

## 3. The Open Trivia DB API in 1 minute

Base URL: `https://opentdb.com`

| What | Request | Response (short) |
|------|---------|------------------|
| Categories | `GET /api_category.php` | `{ "trivia_categories": [ {"id": 9, "name": "General Knowledge"}, ... ] }` |
| New session token | `GET /api_token.php?command=request` | `{ "response_code": 0, "token": "abc..." }` |
| Reset a used-up token | `GET /api_token.php?command=reset&token=abc` | `{ "response_code": 0, "token": "abc..." }` |
| Questions | `GET /api.php?amount=10&category=9&difficulty=easy&type=multiple&encode=base64&token=abc` | `{ "response_code": 0, "results": [ {...}, ... ] }` |

**`response_code` values** (returned with the JSON, even when the HTTP status is 200):

| Code | Meaning | What we do |
|------|---------|-----------|
| 0 | Success | use the results |
| 1 | No results: not enough questions for this query | message: "Not enough questions here. Try fewer questions or another difficulty." |
| 2 | Invalid parameter | message: "Something went wrong with the request." (this is our bug) |
| 3 | Token not found (expired after 6 h of inactivity, or invalid) | **request a new token and retry** |
| 4 | Token empty: all questions for this query were already given | **reset the token and retry** |
| 5 | Rate limit: more than 1 request every 5 seconds per IP | wait and retry |

**Encoding**: with `encode=base64`, every text field (`question`, `correct_answer`,
`incorrect_answers`, `category`, `difficulty`, `type`) comes base64-encoded. You decode it in the
model layer (`utf8.decode(base64.decode(s))`). Without encoding the API returns HTML entities like
`&quot;` and `&#039;`, which is why the spec asks for an encoded format.

---

## 4. Step-by-step plan

### Shared setup (with the team)
- [ ] Write `TriviaRepository` + `FakeTriviaRepository` (10 hard-coded questions, 5 categories).

### Screens and layouts (Requirement #1)
- [ ] Game Setup screen with fake categories:
  - phone: one scrolling column;
  - tablet/landscape: categories grid on the left, options on the right.
- [ ] Number of questions: a slider (5–50) + the number shown.
- [ ] Pass-and-play: "Add player" up to 4, "Remove" down to 2.
- [ ] **Rotation keeps everything**: selected category, difficulty, count and player names live in the view-model, not in the widget.
- [ ] Only theme colours and text styles (Part 1's rule).
- [ ] Screenshots in both themes, phone + tablet.

### The Dio client (Requirement #2)
- [ ] **Environment config** (`app_config.dart`):
  ```dart
  const _env = String.fromEnvironment('ENV', defaultValue: 'dev');
  class AppConfig {
    final String baseUrl; final Duration connectTimeout, receiveTimeout;
    final Map<String, String> defaultHeaders; final bool enableLogging;
    static AppConfig get current => _env == 'prod' ? prod : dev;
  }
  ```
  Run with `flutter run --dart-define=ENV=prod`. No URL or timeout anywhere in screens or view-models.
- [ ] **One** `DioClient` built from `AppConfig.current`, with the interceptors **in this order**:
  1. `TokenInterceptor`
  2. `RetryInterceptor` (rate limit + backoff)
  3. `ErrorMappingInterceptor`
  4. `LoggingInterceptor` (added **only** when `enableLogging` is true, i.e. dev)
- [ ] Each interceptor explained in section 6.
- [ ] Models: `CategoryDto`, `QuestionDto.fromJson` (decodes base64) → converted to the shared `Question` model. Give each question a stable `id` (for example a hash of the decoded text).
- [ ] App exceptions: `NoInternetException`, `TimeoutException`, `RateLimitException`, `NotEnoughQuestionsException`, `ServerException`, each with a `userMessage`.

### The question cache (Requirement #3)
- [ ] Your two tables (section 5), registered with `AppDatabase`.
- [ ] `TriviaRepositoryImpl`:
  - **online**: get from the API → save in the cache → return;
  - **offline** (or the API fails): take questions from the cache with the **no-repeat rule** (section 6);
  - categories: API → save → return; offline → from the cache.
- [ ] Swap `FakeTriviaRepository` → `TriviaRepositoryImpl` in your provider file.

### Offline setup, voice and finishing
- [ ] Setup screen offline: show only categories that have cached questions, with "(32 offline)" next to them.
- [ ] Validation messages (section 6).
- [ ] Voice commands on Setup ("ten questions", "hard", "start") using Part 1's `VoiceService`.
- [ ] Tests (section 7) and report sections (section 8).

---

## 5. Data – your SQLite tables

```sql
CREATE TABLE categories (
  id         INTEGER PRIMARY KEY,   -- OpenTDB category id
  name       TEXT NOT NULL,
  fetched_at INTEGER NOT NULL
);

CREATE TABLE cached_questions (
  id                TEXT PRIMARY KEY,       -- stable hash of the question text
  category_id       INTEGER NOT NULL REFERENCES categories(id),
  difficulty        TEXT NOT NULL,          -- easy / medium / hard
  text              TEXT NOT NULL,
  correct_answer    TEXT NOT NULL,
  incorrect_answers TEXT NOT NULL,          -- JSON array of 3 strings
  used              INTEGER NOT NULL DEFAULT 0,  -- 1 = already played in this cycle
  fetched_at        INTEGER NOT NULL
);
CREATE INDEX idx_cached_q_cat_used ON cached_questions(category_id, difficulty, used);
```
The index makes "give me unused questions of category X" fast. That is the main query of offline play.

---

## 6. The tricky logic explained

### Token interceptor (the "header interceptor")
- `onRequest`: if the request goes to `/api.php` and there is no token yet → first request one
  (`/api_token.php?command=request`) and keep it in memory (and in `shared_preferences`). Then add `token=...` to the query.
- `onResponse`: look at `response_code`:
  - **3** (token not found) → request a **new** token, put it in the same request, send it again with `dio.fetch(options)`.
  - **4** (token empty) → **reset** the token, send the request again.
- Retry only **once**, so a broken token can't cause an endless loop (mark the request with `options.extra['tokenRetried'] = true`).
- The token request itself must skip this interceptor (mark it with `options.extra['skipToken'] = true`).

### Retry interceptor (rate limit + backoff)
- **Spacing**: remember the time of the last request. Before a new one, if less than 5 seconds have passed, wait for the rest (`await Future.delayed(...)`). The rate limit is then never hit in normal use.
- **Backoff**: on a timeout, a 5xx status or `response_code` 5 → wait 1 s, then 2 s, then 4 s (max 3 tries), then give up and let the error-mapping interceptor handle it.
- Never retry 4xx errors (except 429); retrying won't fix them.

### Error-mapping interceptor
Turns every failure into **our** exception with a message a player understands:

| From | To | Message |
|------|----|---------|
| `DioExceptionType.connectionError` | `NoInternetException` | "No internet. Playing with saved questions." |
| `connectionTimeout` / `receiveTimeout` | `TimeoutException` | "The server is slow. Try again." |
| HTTP 429 or `response_code` 5 | `RateLimitException` | "Too many requests. Wait a few seconds." |
| `response_code` 1 | `NotEnoughQuestionsException` | "Not enough questions here..." |
| `response_code` 2, HTTP 5xx | `ServerException` | "Something went wrong. Try again later." |

### Logging interceptor
Prints method, URL, status and time taken. Added **only in dev**: check `AppConfig.current.enableLogging` when building the client.

### No-repeat rule (offline)
> "Offline play must not repeat cached questions until all cached questions of that category have been used."

Example: category "Science" has 30 cached questions and the player wants 10.
1. Take 10 where `used = 0` → mark them `used = 1`.
2. After 3 games all 30 are used. Next game: there are 0 unused → set `used = 0` for the whole
   category (a new cycle starts), then take 10.
3. Edge case: 4 unused are left and the player wants 10 → take the 4, reset the category, take 6
   more **that are not those 4**.

Do the marking inside a **transaction** so a crash can't leave half-marked rows.

### Validation (Game Setup)
- Number of questions: **5–50** (the slider enforces it, and the view-model checks it again).
- Pass-and-play names: 2–4 players, none empty, **all different** (compare trimmed and lowercase: "Sara" and "sara " are the same).
- Show the error under the field, and disable "Start" until everything is valid.

---

## 7. Tests you write (API mocked, no internet)

Use `http_mock_adapter` (or a fake `HttpClientAdapter`) so no test touches the real API.

| Type | Test |
|------|------|
| Unit | `QuestionDto.fromJson` decodes base64 text, answers and difficulty correctly. |
| Unit | Categories JSON → `List<Category>`. |
| Unit | **Token interceptor**: adds the token to `/api.php` requests. |
| Unit | **Token interceptor**: on `response_code` 3 → gets a new token and the retried request succeeds. |
| Unit | **Token interceptor**: on `response_code` 4 → resets the token and retries once only. |
| Unit | Retry interceptor: timeout twice then success → 3 calls; 4 timeouts → gives up. |
| Unit | Retry interceptor: two requests in a row are at least 5 s apart (use a fake clock). |
| Unit | Error mapping: each row of the table above → the right exception and message. |
| Unit | Logging interceptor is not added when `ENV=prod`. |
| Unit | Repository offline: no-repeat rule, including the "4 left, want 10" case. |
| Unit | Setup view-model: count limits, unique player names, start disabled when invalid. |
| Widget | Setup screen shows categories, and shows the error for duplicate names. |

---

## 8. Report sections you write

- **Literature review**: client–server communication in mobile games: REST APIs, token-based sessions, rate limiting, leaderboard design. **At least 15 references** (papers, RFCs, official docs), cited properly. Write it yourself.
- **REST/HTTP analysis of the Open Trivia DB**: the endpoints, methods (all `GET`, safe and idempotent), query parameters, the JSON format, HTTP status vs `response_code`, how session tokens work, the rate limit, and why we use base64 encoding. Include real request/response examples from your logging interceptor.
- Your own **code description** for this part.

---

## 9. Demo day

**Show**: categories loading; logs in the console (dev build); start a game; turn on airplane mode
→ setup shows cached categories and a game still starts with new questions; duplicate
player names → error; run a prod build → no logs.

**Be ready to answer**
- Why one Dio client and not `Dio()` in every class?
- In what order do the interceptors run, and why does that order matter?
- How does the token interceptor avoid an endless retry loop?
- What happens if two requests are sent within 5 seconds?
- What is the difference between the HTTP status code and the API's `response_code`?
- How do you guarantee no repeats offline? What does the index on `cached_questions` do?
- How does `--dart-define` work, and is it read at build time or run time?

---

## 10. Done when

- [ ] One Dio client, config from `--dart-define`, nothing hard-coded in screens or view-models.
- [ ] 4 interceptors working; logging only in dev.
- [ ] Token is requested, added, renewed on code 3 and reset on code 4 automatically.
- [ ] Questions are decoded in the model layer.
- [ ] Offline play works from the cache with no repeats until the category is used up.
- [ ] Game Setup validates 5–50 and unique names, survives rotation, has phone + tablet layouts.
- [ ] All your tests pass without internet; report sections written.
