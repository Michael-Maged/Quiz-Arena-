import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/features/setup/view_models/setup_view_model.dart';
import 'package:quiz_arena/features/setup/view_models/setup_voice_command.dart';

SetupVoiceCommand parse(String spoken) => SetupVoiceCommand.parse(spoken);

void main() {
  group('numbers', () {
    test('words and digits', () {
      expect(parse('ten questions').count, 10);
      expect(parse('20 questions').count, 20);
      expect(parse('Fifteen questions please').count, 15);
      expect(parse('fifty').count, 50);
    });

    test('"twenty five" and "twenty-five" are 25', () {
      expect(parse('twenty five questions').count, 25);
      expect(parse('Twenty-five questions').count, 25);
      expect(parse('thirty questions').count, 30, reason: 'no unit after it');
    });

    test('no number → null', () {
      expect(parse('hard').count, isNull);
    });
  });

  group('difficulty', () {
    test('easy, medium, hard and any', () {
      expect(parse('easy').difficulty, DifficultyOption.easy);
      expect(parse('Medium please').difficulty, DifficultyOption.medium);
      expect(parse('make it HARD').difficulty, DifficultyOption.hard);
      expect(parse('any difficulty').difficulty, DifficultyOption.any);
    });

    test('whole words only: "hardware" is not "hard"', () {
      expect(parse('hardware').difficulty, isNull);
    });
  });

  test('mode', () {
    expect(parse('pass and play').mode, GameMode.passAndPlay);
    expect(parse('pass & play').mode, GameMode.passAndPlay);
    expect(parse('solo').mode, GameMode.solo);
  });

  test('start', () {
    expect(parse('start').start, isTrue);
    expect(parse("let's go").start, isTrue);
    expect(parse('starting soon').start, isFalse, reason: 'whole word only');
  });

  test('several parts in one sentence', () {
    final command = parse('Twenty hard questions and start');

    expect(command.count, 20);
    expect(command.difficulty, DifficultyOption.hard);
    expect(command.start, isTrue);
  });

  test('nothing understood → isEmpty', () {
    expect(parse('open the leaderboard').isEmpty, isTrue);
    expect(parse('').isEmpty, isTrue);
  });
}
