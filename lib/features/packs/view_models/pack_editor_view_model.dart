import 'package:flutter/foundation.dart';

import '../../../core/contracts/models/question.dart';
import '../../../core/contracts/models/question_pack.dart';
import '../repositories/question_pack_repository.dart';

class PackEditorViewModel extends ChangeNotifier {
  PackEditorViewModel(this._repository, {required this.packId});

  static const newPackId = 'new';

  final QuestionPackRepository _repository;
  final String packId;

  QuestionPack? _pack;
  List<Question> _questions = const [];
  bool _loading = true;
  bool _saving = false;
  String? _error;

  bool get isNew => packId == newPackId;
  QuestionPack? get pack => _pack;
  List<Question> get questions => List.unmodifiable(_questions);
  bool get loading => _loading;
  bool get saving => _saving;
  String? get error => _error;

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      if (isNew) {
        _pack = null;
        _questions = const [];
      } else {
        final pack = await _repository.getPack(packId);
        if (pack == null) {
          throw StateError('Question pack $packId does not exist.');
        }
        _pack = pack;
        _questions = List.of(pack.questions);
      }
    } catch (error) {
      _error = error.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void addQuestion(Question question) {
    if (_questions.length >= 50) {
      throw StateError('A pack can have no more than 50 questions.');
    }
    _questions = [..._questions, question];
    notifyListeners();
  }

  void updateQuestion(int index, Question question) {
    if (index < 0 || index >= _questions.length) {
      throw RangeError.index(index, _questions);
    }
    _questions = [
      for (var i = 0; i < _questions.length; i++)
        if (i == index) question else _questions[i],
    ];
    notifyListeners();
  }

  void removeQuestion(int index) {
    if (index < 0 || index >= _questions.length) {
      throw RangeError.index(index, _questions);
    }
    _questions = [
      for (var i = 0; i < _questions.length; i++)
        if (i != index) _questions[i],
    ];
    notifyListeners();
  }

  void moveQuestion(int from, int to) {
    if (from < 0 || from >= _questions.length) {
      throw RangeError.index(from, _questions);
    }
    if (to < 0 || to >= _questions.length) {
      throw RangeError.index(to, _questions);
    }
    if (from == to) return;
    final reordered = List<Question>.of(_questions);
    final question = reordered.removeAt(from);
    reordered.insert(to, question);
    _questions = reordered;
    notifyListeners();
  }

  Future<QuestionPack> save({
    required String title,
    String? description,
  }) async {
    _saving = true;
    _error = null;
    notifyListeners();
    try {
      final current = _pack;
      if (!isNew && current == null) {
        throw StateError('Question pack $packId is not available.');
      }
      final saved = isNew
          ? await _repository.createPack(
              title: title,
              description: description,
              questions: _questions,
            )
          : await _repository.updatePack(
              QuestionPack(
                id: current!.id,
                ownerUid: current.ownerUid,
                title: title,
                description: description,
                shareCode: current.shareCode,
                isImported: current.isImported,
                questions: _questions,
                createdAt: current.createdAt,
                updatedAt: current.updatedAt,
              ),
            );
      _pack = saved;
      return saved;
    } catch (error) {
      _error = error.toString();
      rethrow;
    } finally {
      _saving = false;
      notifyListeners();
    }
  }
}
