import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/fakes/fake_auth_repository.dart';
import 'package:quiz_arena/core/fakes/fake_trivia_repository.dart';
import 'package:quiz_arena/features/setup/view_models/setup_view_model.dart';

import 'fake_offline_trivia.dart';

/// A trivia repository whose categories can't be loaded.
class _OfflineTrivia extends FakeTriviaRepository {
  @override
  Future<List<Category>> getCategories() async => throw Exception('offline');
}

SetupViewModel _vm({TriviaRepository? trivia}) => SetupViewModel(
      trivia: trivia ?? FakeTriviaRepository(),
      auth: FakeAuthRepository(),
    );

void main() {
  group('categories', () {
    test('loads the categories, "Any category" picked by default', () async {
      final vm = _vm();
      await vm.loadCategories();

      expect(vm.categories, FakeTriviaRepository.categories);
      expect(vm.categoryId, isNull);
      expect(vm.loadingCategories, isFalse);
      expect(vm.categoriesError, isNull);
    });

    test('shows an error when they cannot load', () async {
      final vm = _vm(trivia: _OfflineTrivia());
      await vm.loadCategories();

      expect(vm.categories, isEmpty);
      expect(vm.categoriesError, isNotNull);
    });

    test('selectCategory notifies and keeps the choice', () async {
      final vm = _vm();
      await vm.loadCategories();
      var notified = 0;
      vm.addListener(() => notified++);

      vm.selectCategory(17);
      vm.selectCategory(17); // same again: no extra notification

      expect(vm.categoryId, 17);
      expect(notified, 1);
    });
  });

  group('options', () {
    test('defaults: any difficulty, 10 questions, solo', () {
      final vm = _vm();
      expect(vm.difficulty, DifficultyOption.any);
      expect(vm.questionCount, SetupViewModel.defaultQuestions);
      expect(vm.mode, GameMode.solo);
    });

    test('the question count stays between 5 and 50', () {
      final vm = _vm();
      vm.setQuestionCount(2);
      expect(vm.questionCount, 5);
      vm.setQuestionCount(80);
      expect(vm.questionCount, 50);
      vm.setQuestionCount(25);
      expect(vm.questionCount, 25);
      expect(vm.questionCountError, isNull);
    });

    test('open only allows solo or pass-and-play', () {
      final vm = _vm();
      vm.open(GameMode.passAndPlay);
      expect(vm.isPassAndPlay, isTrue);
      vm.open(GameMode.daily);
      expect(vm.mode, GameMode.solo);
    });
  });

  group('players', () {
    test('start with two named players', () {
      final vm = _vm();
      expect(vm.players.map((p) => p.name), ['Player 1', 'Player 2']);
      expect(vm.canRemovePlayer, isFalse);
      expect(vm.canAddPlayer, isTrue);
    });

    test('between 2 and 4 players', () {
      final vm = _vm();
      vm.addPlayer();
      vm.addPlayer();
      vm.addPlayer(); // fifth: ignored
      expect(vm.players, hasLength(4));
      expect(vm.canAddPlayer, isFalse);

      vm.removePlayer(vm.players.first.id);
      vm.removePlayer(vm.players.first.id);
      vm.removePlayer(vm.players.first.id); // would leave 1: ignored
      expect(vm.players, hasLength(2));
    });

    test('a new player never gets a name that is already taken', () {
      final vm = _vm();
      vm.addPlayer(); // Player 3
      vm.removePlayer(vm.players[1].id); // remove Player 2
      vm.addPlayer();

      expect(vm.players.map((p) => p.name), ['Player 1', 'Player 3', 'Player 2']);
    });

    test('empty and repeated names are errors on the right field', () {
      final vm = _vm()..open(GameMode.passAndPlay);
      final [first, second] = vm.players;

      vm.setPlayerName(second.id, '   ');
      expect(vm.playerNameError(second.id), 'Enter a name');
      expect(vm.canStart, isFalse);

      vm.setPlayerName(first.id, 'Sara');
      vm.setPlayerName(second.id, ' sara ');
      expect(vm.playerNameError(first.id), isNull);
      expect(vm.playerNameError(second.id), 'Each player needs a different name');
      expect(vm.canStart, isFalse);
      expect(vm.buildConfig(), isNull);

      vm.setPlayerName(second.id, 'Omar');
      expect(vm.canStart, isTrue);
    });

    test('player names do not block a solo game', () {
      final vm = _vm();
      vm.setPlayerName(vm.players.first.id, '');
      expect(vm.canStart, isTrue);
    });
  });

  group('buildConfig', () {
    test('solo: the signed-in player and every choice', () async {
      final vm = _vm();
      await vm.loadCategories();
      vm
        ..selectCategory(22)
        ..setDifficulty(DifficultyOption.hard)
        ..setQuestionCount(20);

      final config = vm.buildConfig()!;
      expect(config.mode, GameMode.solo);
      expect(config.categoryId, 22);
      expect(config.difficulty, Difficulty.hard);
      expect(config.questionCount, 20);
      expect(config.playerNames, [FakeAuthRepository.defaultPlayer.nickname]);
    });

    test('pass-and-play: the trimmed names in order, any difficulty is null', () {
      final vm = _vm()..open(GameMode.passAndPlay);
      vm.setPlayerName(vm.players.first.id, '  Maya ');
      vm.addPlayer();

      final config = vm.buildConfig()!;
      expect(config.mode, GameMode.passAndPlay);
      expect(config.difficulty, isNull);
      expect(config.categoryId, isNull);
      expect(config.playerNames, ['Maya', 'Player 2', 'Player 1']);
    });
  });

  group('offline categories', () {
    test('online: plain names, not offline', () async {
      final vm = _vm();
      await vm.loadCategories();

      expect(vm.offline, isFalse);
      expect(vm.categoryLabel(FakeTriviaRepository.categories.first), 'General Knowledge');
      expect(vm.anyCategoryLabel, 'Any category');
    });

    test('offline: "(32 offline)" next to each name, and the total on Any', () async {
      final vm = _vm(trivia: FakeOfflineTrivia());
      await vm.loadCategories();

      expect(vm.offline, isTrue);
      expect(vm.categories, [FakeOfflineTrivia.science, FakeOfflineTrivia.history]);
      expect(vm.categoryLabel(FakeOfflineTrivia.science), 'Science & Nature (32 offline)');
      expect(vm.categoryLabel(FakeOfflineTrivia.history), 'History (10 offline)');
      expect(vm.anyCategoryLabel, 'Any category (42 offline)');
    });

    test('internet back: loading again (as Setup does when it opens) shows everything',
        () async {
      final trivia = FakeOfflineTrivia();
      final vm = _vm(trivia: trivia);
      await vm.loadCategories();

      trivia.offlineQuestionCounts = null; // the internet is back
      await vm.loadCategories(force: true);

      expect(vm.offline, isFalse);
      expect(vm.categories, FakeTriviaRepository.categories);
    });

    test('internet lost: loading again shows only the saved categories', () async {
      final trivia = FakeOfflineTrivia()..offlineQuestionCounts = null;
      final vm = _vm(trivia: trivia);
      await vm.loadCategories();

      trivia.offlineQuestionCounts = {17: 32, 23: 10}; // airplane mode
      await vm.loadCategories(force: true);

      expect(vm.offline, isTrue);
      expect(vm.categories, [FakeOfflineTrivia.science, FakeOfflineTrivia.history]);
    });

    test('a picked category that is not saved offline goes back to Any', () async {
      final trivia = FakeOfflineTrivia()..offlineQuestionCounts = null;
      final vm = _vm(trivia: trivia);
      await vm.loadCategories();
      vm.selectCategory(21); // Sports: nothing saved

      trivia.offlineQuestionCounts = {17: 32, 23: 10}; // internet lost
      await vm.loadCategories(force: true);

      expect(vm.categoryId, isNull);
    });
  });

  group('voice commands', () {
    test('"ten questions" sets the count', () {
      final vm = _vm()..setQuestionCount(30);

      final reply = vm.applyVoiceCommand('ten questions')!;

      expect(vm.questionCount, 10);
      expect(reply, (message: '10 questions', start: false));
    });

    test('"hard" sets the difficulty', () {
      final vm = _vm();

      final reply = vm.applyVoiceCommand('hard')!;

      expect(vm.difficulty, DifficultyOption.hard);
      expect(reply.message, 'Hard');
    });

    test('"start" starts when everything is valid', () {
      final vm = _vm();

      expect(vm.applyVoiceCommand('start'), (message: 'Starting', start: true));
    });

    test('"start" with a repeated player name does not start', () {
      final vm = _vm()..open(GameMode.passAndPlay);
      vm.setPlayerName(vm.players.last.id, 'Player 1');

      final reply = vm.applyVoiceCommand('start')!;

      expect(reply.start, isFalse);
      expect(reply.message, contains("Can't start yet"));
    });

    test('several at once: "twenty hard questions, start"', () {
      final vm = _vm();

      final reply = vm.applyVoiceCommand('twenty hard questions, start')!;

      expect(vm.questionCount, 20);
      expect(vm.difficulty, DifficultyOption.hard);
      expect(reply, (message: 'Hard, 20 questions, Starting', start: true));
    });

    test('a number out of 5–50 changes nothing and says the limits', () {
      final vm = _vm();

      final reply = vm.applyVoiceCommand('three hard questions')!;

      expect(vm.questionCount, SetupViewModel.defaultQuestions);
      expect(vm.difficulty, DifficultyOption.any, reason: 'nothing applied');
      expect(reply.message, 'Say a number from 5 to 50');
    });

    test('"pass and play" switches the mode', () {
      final vm = _vm();

      vm.applyVoiceCommand('pass and play');

      expect(vm.mode, GameMode.passAndPlay);
    });

    test('not a Setup command → null', () {
      expect(_vm().applyVoiceCommand('open the leaderboard'), isNull);
    });
  });
}
