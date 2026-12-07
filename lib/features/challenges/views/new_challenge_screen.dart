import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/contracts/models/challenge.dart';
import '../../../core/theme/spacing.dart';
import 'challenge_detail_screen.dart';

class NewChallengeScreen extends StatefulWidget {
  const NewChallengeScreen({super.key});

  @override
  State<NewChallengeScreen> createState() => _NewChallengeScreenState();
}

class _NewChallengeScreenState extends State<NewChallengeScreen> {
  static const _friends = ['Maya', 'Omar', 'Lina'];
  static const _categories = [
    'General Knowledge',
    'Science',
    'History',
    'Geography',
    'Sports',
  ];

  String _query = '';
  String? _selectedFriend;
  String _category = _categories.first;
  _ChallengeDifficulty _difficulty = _ChallengeDifficulty.medium;
  int _questionCount = 10;

  List<String> get _matchingFriends => _friends
      .where((friend) => friend.toLowerCase().contains(_query.toLowerCase()))
      .toList();

  void _sendChallenge() {
    final friend = _selectedFriend;
    if (friend == null) return;

    context.push(
      '${Routes.challenge}/preview',
      extra: ChallengePreview(
        friendNickname: friend,
        category: _category,
        difficulty: _difficulty.label,
        questionCount: _questionCount,
        status: ChallengeStatus.waitingForSender,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('New challenge')),
      body: ListView(
        padding: EdgeInsets.all(spacing.md),
        children: [
          Text('Choose a friend', style: text.titleLarge),
          SizedBox(height: spacing.sm),
          TextField(
            key: const ValueKey('challenge-friend-search'),
            decoration: const InputDecoration(
              labelText: 'Search by nickname',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (value) => setState(() {
              _query = value;
              if (_selectedFriend != null &&
                  !_matchingFriends.contains(_selectedFriend)) {
                _selectedFriend = null;
              }
            }),
          ),
          SizedBox(height: spacing.sm),
          if (_matchingFriends.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: spacing.md),
              child: Text('No friends match that nickname.'),
            )
          else
            for (final friend in _matchingFriends)
              Padding(
                padding: EdgeInsets.only(bottom: spacing.xs),
                child: Card(
                  color: friend == _selectedFriend
                      ? Theme.of(context).colorScheme.secondaryContainer
                      : null,
                  child: ListTile(
                    key: ValueKey('challenge-friend-$friend'),
                    onTap: () => setState(() => _selectedFriend = friend),
                    leading: CircleAvatar(
                      backgroundColor: Theme.of(context)
                          .colorScheme
                          .tertiaryContainer,
                      foregroundColor: Theme.of(context)
                          .colorScheme
                          .onTertiaryContainer,
                      child: Text(friend.characters.first),
                    ),
                    title: Text(friend),
                    trailing: friend == _selectedFriend
                        ? const Icon(Icons.check_circle)
                        : const Icon(Icons.chevron_right),
                  ),
                ),
              ),
          SizedBox(height: spacing.md),
          DropdownButtonFormField<String>(
            key: const ValueKey('challenge-category'),
            initialValue: _category,
            decoration: const InputDecoration(labelText: 'Category'),
            items: [
              for (final category in _categories)
                DropdownMenuItem(value: category, child: Text(category)),
            ],
            onChanged: (category) {
              if (category != null) setState(() => _category = category);
            },
          ),
          SizedBox(height: spacing.lg),
          Text('Difficulty', style: text.titleMedium),
          SizedBox(height: spacing.sm),
          SegmentedButton<_ChallengeDifficulty>(
            segments: [
              for (final difficulty in _ChallengeDifficulty.values)
                ButtonSegment(value: difficulty, label: Text(difficulty.label)),
            ],
            selected: {_difficulty},
            onSelectionChanged: (selection) =>
                setState(() => _difficulty = selection.first),
          ),
          SizedBox(height: spacing.lg),
          Text('Number of questions', style: text.titleMedium),
          SizedBox(height: spacing.sm),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 5, label: Text('5')),
              ButtonSegment(value: 10, label: Text('10')),
              ButtonSegment(value: 15, label: Text('15')),
            ],
            selected: {_questionCount},
            onSelectionChanged: (selection) =>
                setState(() => _questionCount = selection.first),
          ),
          SizedBox(height: spacing.lg),
          FilledButton.icon(
            key: const ValueKey('send-challenge'),
            onPressed: _selectedFriend == null ? null : _sendChallenge,
            icon: const Icon(Icons.send),
            label: const Text('Send challenge'),
          ),
        ],
      ),
    );
  }
}

enum _ChallengeDifficulty {
  easy('Easy'),
  medium('Medium'),
  hard('Hard');

  const _ChallengeDifficulty(this.label);

  final String label;
}
