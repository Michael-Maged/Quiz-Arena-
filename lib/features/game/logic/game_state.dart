/// The states of one match. Owner: Part 3.
///
/// ```
///   setup ──start()──▶ playing ──last question answered──▶ finished
///                        │  ▲
///          (pass-and-play)│  │ready()
///                        ▼  │
///                     passingPhone
/// ```
enum GameState {
  /// The questions are loading. `start()` only works here.
  setup,

  /// One question at a time. Answering in any other state does nothing.
  playing,

  /// Pass-and-play only, between two players. The question is hidden.
  passingPhone,

  /// The match is over; nothing can change any more.
  finished;

  static const _allowed = <GameState, Set<GameState>>{
    setup: {playing},
    playing: {passingPhone, finished},
    passingPhone: {playing},
    finished: {},
  };

  /// Whether the state machine allows going from this state to [next].
  bool canGoTo(GameState next) => _allowed[this]!.contains(next);
}

/// Inside [GameState.playing], each question goes
/// **showing → answered (correct/wrong shown for 1.5 s) → next question**.
enum QuestionPhase {
  /// Waiting for an answer; the timer is running.
  showing,

  /// The answer is shown as correct or wrong; no more taps count.
  answered,
}
