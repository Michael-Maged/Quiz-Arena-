import 'package:flutter/foundation.dart';

import '../../../core/contracts/models/question_pack.dart';
import '../repositories/question_pack_repository.dart';
import '../repositories/shared_pack_repository.dart';

class QuestionPacksViewModel extends ChangeNotifier {
  QuestionPacksViewModel(this._repository, this._sharedPacks);

  final QuestionPackRepository _repository;
  final SharedPackRepository _sharedPacks;

  List<QuestionPack> _packs = const [];
  bool _loading = false;
  String? _error;

  List<QuestionPack> get packs => _packs;
  bool get loading => _loading;
  String? get error => _error;

  List<QuestionPack> get myPacks =>
      _packs.where((pack) => !pack.isImported).toList(growable: false);

  List<QuestionPack> get importedPacks =>
      _packs.where((pack) => pack.isImported).toList(growable: false);

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _packs = await _repository.getPacks();
    } catch (error) {
      _error = error.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> deletePack(String id) async {
    _error = null;
    try {
      await _repository.deletePack(id);
      _packs = [
        for (final pack in _packs)
          if (pack.id != id) pack,
      ];
      notifyListeners();
    } catch (error) {
      _error = error.toString();
      notifyListeners();
    }
  }

  Future<String> sharePack({
    required String packId,
    required String ownerUid,
    required String ownerNickname,
  }) async {
    final code = await _sharedPacks.sharePack(
      packId: packId,
      ownerUid: ownerUid,
      ownerNickname: ownerNickname,
    );
    await load();
    return code;
  }

  Future<QuestionPack> importPack(String shareCode) async {
    final pack = await _sharedPacks.importPack(shareCode);
    await load();
    return pack;
  }
}
