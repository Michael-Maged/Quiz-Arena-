import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:quiz_arena/core/contracts/auth_repository.dart';
import 'package:quiz_arena/core/contracts/models/question.dart';
import 'package:quiz_arena/core/contracts/models/question_pack.dart';
import 'package:quiz_arena/core/fakes/fake_auth_repository.dart';
import 'package:quiz_arena/features/packs/repositories/shared_pack_repository.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/features/packs/repositories/question_pack_repository.dart';
import 'package:quiz_arena/features/packs/view_models/question_packs_view_model.dart';

class PackWidgetTestSupport {
  final repository = _MemoryQuestionPackRepository();
  late final sharedPacks = _MemorySharedPackRepository(repository);
  final auth = FakeAuthRepository();

  Finder scrollable(String key) => find
      .descendant(
        of: find.byKey(ValueKey<String>(key)),
        matching: find.byType(Scrollable),
      )
      .first;

  List<SingleChildWidget> get providers => [
    Provider<AuthRepository>.value(value: auth),
    Provider<QuestionPackRepository>.value(value: repository),
    Provider<SharedPackRepository>.value(value: sharedPacks),
    ChangeNotifierProvider<QuestionPacksViewModel>(
      create: (_) => QuestionPacksViewModel(repository, sharedPacks)..load(),
    ),
  ];

  Future<QuestionPack> addPack({
    required String title,
    required String idPrefix,
    int questionCount = 5,
    bool imported = false,
  }) => repository.createPack(
    title: title,
    imported: imported,
    questions: [
      for (var index = 0; index < questionCount; index++)
        Question(
          id: '${idPrefix}_$index',
          text: 'Question $index?',
          correctAnswer: 'Correct $index',
          incorrectAnswers: [
            'Wrong $index A',
            'Wrong $index B',
            'Wrong $index C',
          ],
        ),
    ],
  );

  Future<void> pumpApp(
    WidgetTester tester,
    GoRouter router, {
    ThemeData? theme,
  }) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: MaterialApp.router(
          theme: theme ?? AppTheme.light,
          darkTheme: AppTheme.dark,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> dispose(WidgetTester tester, GoRouter router) async {
    router.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
  }
}

class _MemorySharedPackRepository implements SharedPackRepository {
  _MemorySharedPackRepository(this._localPacks);

  final QuestionPackRepository _localPacks;
  final Map<String, QuestionPack> _remotePacks = {};

  void addRemotePack(String code, QuestionPack pack) {
    _remotePacks[code] = pack;
  }

  @override
  Future<QuestionPack> importPack(String shareCode) async {
    final code = shareCode.trim().toUpperCase();
    final existing = (await _localPacks.getPacks(imported: true))
        .where((pack) => pack.shareCode == code);
    if (existing.isNotEmpty) {
      return existing.first;
    }
    final remote = _remotePacks[code];
    if (remote == null) {
      throw StateError('No shared pack was found for that code.');
    }
    return _localPacks.createPack(
      title: remote.title,
      ownerUid: remote.ownerUid,
      description: remote.description,
      questions: remote.questions,
      imported: true,
      shareCode: code,
    );
  }

  @override
  Future<String> sharePack({
    required String packId,
    required String ownerUid,
    required String ownerNickname,
  }) async => 'ABC234';
}

class _MemoryQuestionPackRepository implements QuestionPackRepository {
  final Map<String, QuestionPack> _packs = {};
  int _nextId = 0;

  @override
  Future<QuestionPack> createPack({
    required String title,
    String? ownerUid,
    String? description,
    List<Question> questions = const [],
    bool imported = false,
    String? shareCode,
  }) async {
    final now = DateTime.utc(2026, 12, 16, 0, 0, _nextId);
    final pack = QuestionPack(
      id: 'test-pack-${_nextId++}',
      ownerUid: ownerUid,
      title: title.trim(),
      description: description,
      shareCode: shareCode,
      isImported: imported,
      questions: List.unmodifiable(questions),
      createdAt: now,
      updatedAt: now,
    );
    _packs[pack.id] = pack;
    return pack;
  }

  @override
  Future<void> deletePack(String id) async {
    _packs.remove(id);
  }

  @override
  Future<QuestionPack?> getPack(String id) async => _packs[id];

  @override
  Future<List<QuestionPack>> getPacks({bool? imported}) async => [
    for (final pack in _packs.values)
      if (imported == null || pack.isImported == imported) pack,
  ];

  @override
  Future<QuestionPack> updatePack(QuestionPack pack) async {
    if (!_packs.containsKey(pack.id)) {
      throw StateError('Question pack ${pack.id} does not exist.');
    }
    _packs[pack.id] = pack;
    return pack;
  }
}
