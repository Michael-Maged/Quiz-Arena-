import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/voice/voice_answer_parser.dart';

const _capitals = ['London', 'Berlin', 'Paris', 'Madrid'];

int? _parse(String spoken, [List<String> options = _capitals]) =>
    VoiceAnswerParser.parse(spoken, options);

void main() {
  group('the table from the Part 1 plan', () {
    test('"A", "option A", "answer a", "letter A" → 0', () {
      for (final spoken in ['A', 'option A', 'answer a', 'letter A']) {
        expect(_parse(spoken), 0, reason: spoken);
      }
    });

    test('"B", "be", "bee" → 1', () {
      for (final spoken in ['B', 'be', 'bee']) {
        expect(_parse(spoken), 1, reason: spoken);
      }
    });

    test('"C", "see", "sea" → 2', () {
      for (final spoken in ['C', 'see', 'sea']) {
        expect(_parse(spoken), 2, reason: spoken);
      }
    });

    test('"D", "dee" → 3', () {
      for (final spoken in ['D', 'dee']) {
        expect(_parse(spoken), 3, reason: spoken);
      }
    });

    test('the answer text → its index', () {
      expect(_parse('Paris'), 2);
    });

    test('"um I don\'t know" → null', () {
      expect(_parse("um I don't know"), isNull);
    });
  });

  group('more ways of saying it', () {
    test('case, punctuation and filler words are ignored', () {
      expect(_parse('Option B, please.'), 1);
      expect(_parse('I pick D!'), 3);
      expect(_parse('  PARIS  '), 2);
    });

    test('the answer text inside a sentence', () {
      expect(_parse("I think it's Paris"), 2);
      expect(_parse('the answer is Madrid'), 3);
    });

    test('part of a long option', () {
      final authors = ['William Shakespeare', 'Charles Dickens', 'Jane Austen', 'Mark Twain'];
      expect(_parse('Shakespeare', authors), 0);
      expect(_parse('dickens', authors), 1);
    });

    test('an option whose text sounds like a letter is chosen by its text', () {
      final seas = ['Red Sea', 'Dead Sea', 'Sea', 'Black Sea'];
      expect(_parse('sea', seas), 2);
    });

    test('a word that fits several options is a guess, so null', () {
      final seas = ['Red Sea', 'Dead Sea', 'North Sea', 'Black Sea'];
      expect(_parse('the sea one', seas), isNull);
    });

    test('numbers in the answers work', () {
      expect(_parse('1945', ['1918', '1939', '1945', '1989']), 2);
    });

    test('whole words only: "an" does not match "Andorra"', () {
      expect(_parse('an', ['Andorra', 'Monaco', 'Malta', 'Cyprus']), isNull);
    });
  });

  group('nothing usable', () {
    test('empty or noise', () {
      expect(_parse(''), isNull);
      expect(_parse('...'), isNull);
      expect(_parse('banana'), isNull);
    });

    test('a letter past the last option (only two left after 50/50)', () {
      expect(_parse('D', ['True', 'False']), isNull);
      expect(_parse('B', ['True', 'False']), 1);
    });
  });
}
