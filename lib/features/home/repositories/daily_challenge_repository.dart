import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/contracts/contracts.dart';

/// The daily challenge: the same [questionCount] questions for every player on the
/// same day, and one attempt per day. Owner: Part 1.
///
/// Firestore: `daily/{yyyy-MM-dd} { questions: [...], createdAt }`.
/// The first player of the day creates the document; everyone else reads it.
class DailyChallengeRepository {
  DailyChallengeRepository({
    required this._trivia,
    this._firestore,
    this._preferences,
  });

  static const questionCount = 10;

  /// `shared_preferences` key: the day key of the last daily challenge started.
  static const playedKey = 'daily_played_day';

  final TriviaRepository _trivia;

  /// `null` when Firebase isn't configured: the questions are then this device's own.
  final FirebaseFirestore? _firestore;
  final SharedPreferences? _preferences;

  /// Questions already loaded, by day key, so Home doesn't read them twice.
  final _loaded = <String, List<Question>>{};

  /// The document ID for [day], for example `2026-12-05` (the local date).
  static String dayKey(DateTime day) => DateFormat('yyyy-MM-dd').format(day);

  /// The questions of [day]'s challenge.
  Future<List<Question>> questionsFor(DateTime day) async {
    final key = dayKey(day);
    final loaded = _loaded[key];
    if (loaded != null) return loaded;

    final questions = await _loadOrCreate(key);
    _loaded[key] = questions;
    return questions;
  }

  Future<List<Question>> _loadOrCreate(String key) async {
    final firestore = _firestore;
    if (firestore == null) return _trivia.getQuestions(count: questionCount);

    final doc = firestore.collection('daily').doc(key);
    final existing = await doc.get();
    if (existing.exists) return _parse(existing.data()!);

    // Nobody has created today's challenge yet: fetch questions, then create it in
    // a transaction. If another player created it in the meantime, the transaction
    // sees their document and we use their questions instead, so everyone gets the
    // same set.
    final fresh = await _trivia.getQuestions(count: questionCount);
    return firestore.runTransaction((tx) async {
      final current = await tx.get(doc);
      if (current.exists) return _parse(current.data()!);
      tx.set(doc, {
        'questions': [for (final q in fresh) q.toMap()],
        'createdAt': FieldValue.serverTimestamp(),
      });
      return fresh;
    });
  }

  static List<Question> _parse(Map<String, dynamic> data) => [
        for (final q in data['questions'] as List)
          Question.fromMap(Map<String, Object?>.from(q as Map)),
      ];

  /// Whether the player already started [day]'s challenge on this device.
  bool hasPlayed(DateTime day) => _preferences?.getString(playedKey) == dayKey(day);

  /// Records the attempt. Called when the challenge starts, so quitting halfway
  /// and starting again isn't possible.
  Future<void> markPlayed(DateTime day) async {
    await _preferences?.setString(playedKey, dayKey(day));
  }
}
