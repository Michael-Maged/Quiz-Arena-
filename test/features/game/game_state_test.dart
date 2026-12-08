import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/features/game/logic/game_state.dart';

void main() {
  test('the allowed moves', () {
    expect(GameState.setup.canGoTo(GameState.playing), isTrue);
    expect(GameState.playing.canGoTo(GameState.finished), isTrue);
    expect(GameState.playing.canGoTo(GameState.passingPhone), isTrue);
    expect(GameState.passingPhone.canGoTo(GameState.playing), isTrue);
  });

  test('every other move is refused', () {
    const allowed = {
      (GameState.setup, GameState.playing),
      (GameState.playing, GameState.finished),
      (GameState.playing, GameState.passingPhone),
      (GameState.passingPhone, GameState.playing),
    };
    for (final from in GameState.values) {
      for (final to in GameState.values) {
        expect(
          from.canGoTo(to),
          allowed.contains((from, to)),
          reason: '$from → $to',
        );
      }
    }
  });

  test('nothing leaves finished', () {
    for (final to in GameState.values) {
      expect(GameState.finished.canGoTo(to), isFalse, reason: 'finished → $to');
    }
  });
}
